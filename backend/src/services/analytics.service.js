import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { publicUrl } from './storage.service.js';

const count = (result) => Number(result[0][0].n);

export async function getDashboardStats() {
  const results = await Promise.all([
    pool.query("SELECT COUNT(*) AS n FROM submissions WHERE status = 'pending_review'"),
    pool.query("SELECT COUNT(*) AS n FROM users WHERE role = 'user'"),
    pool.query('SELECT COUNT(*) AS n FROM submissions WHERE DATE(submitted_at) = CURDATE()'),
    pool.query('SELECT COUNT(*) AS n FROM submissions'),
    pool.query("SELECT COALESCE(SUM(amount), 0) AS n FROM point_transactions WHERE type = 'earn'"),
    pool.query(
      `SELECT c.category_name AS category, SUM(s.quantity) AS items
       FROM submissions s
       JOIN waste_categories c ON c.category_id = s.category_id
       WHERE s.status IN ('auto_approved', 'approved')
         AND s.submitted_at >= NOW() - INTERVAL 30 DAY
       GROUP BY c.category_name
       ORDER BY items DESC`
    ),
  ]);

  return {
    pendingReviews: count(results[0]),
    totalUsers: count(results[1]),
    submissionsToday: count(results[2]),
    totalSubmissions: count(results[3]),
    pointsIssued: count(results[4]),
    byCategory: results[5][0].map((r) => ({ category: r.category, items: Number(r.items) })),
  };
}

// ------------------------------------------------------------ calendar periods
const num = (v) => (v === null || v === undefined ? 0 : Number(v));
const rounded = (v, digits) => (v === null || v === undefined ? null : Number(Number(v).toFixed(digits)));
const ratio = (a, b) => (b > 0 ? Number((a / b).toFixed(3)) : null);

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
  'September', 'October', 'November', 'December'];
const SHORT = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

const iso = (d) => d.toISOString().slice(0, 10);
function addDays(isoDate, n) {
  const d = new Date(`${isoDate}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + n);
  return iso(d);
}

// week = Monday to Sunday; month = the whole calendar month. offset 0 = this one, 1 = the one before...
export function resolvePeriod(today, period, offset) {
  const base = new Date(`${today}T00:00:00Z`);
  if (period === 'week') {
    const sinceMonday = (base.getUTCDay() + 6) % 7;
    const start = addDays(today, -sinceMonday - 7 * offset);
    return { start, end: addDays(start, 6) };
  }
  const first = new Date(Date.UTC(base.getUTCFullYear(), base.getUTCMonth() - offset, 1));
  const last = new Date(Date.UTC(first.getUTCFullYear(), first.getUTCMonth() + 1, 0));
  return { start: iso(first), end: iso(last) };
}

function periodLabel(period, start, end) {
  if (period === 'month') return `${MONTHS[Number(start.slice(5, 7)) - 1]} ${start.slice(0, 4)}`;
  const day = (d) => `${Number(d.slice(8, 10))} ${SHORT[Number(d.slice(5, 7)) - 1]}`;
  return `${day(start)} - ${day(end)} ${end.slice(0, 4)}`;
}

export async function getAnalytics(query = {}) {
  const q = query && typeof query === 'object' ? query : {};
  const period = q.period === undefined ? 'week' : q.period;
  if (!['week', 'month'].includes(period)) throw new AppError('period must be week or month', 400);
  const offset = q.offset === undefined ? 0 : Number(q.offset);
  if (!Number.isInteger(offset) || offset < 0 || offset > 36) {
    throw new AppError('offset must be a whole number from 0 to 36', 400);
  }

  const [[t]] = await pool.query("SELECT DATE_FORMAT(CURDATE(), '%Y-%m-%d') AS today");
  const { start, end } = resolvePeriod(t.today, period, offset);
  const range = [start, addDays(end, 1)]; // start inclusive, day after the end exclusive
  const dayList = [];
  for (let d = start; d <= end; d = addDays(d, 1)) dayList.push(d);

  const [daily, summary, categories, agreement, residents, newResidents, redemptions, rewards, gemini] =
    await Promise.all([
      pool.query(
        `SELECT DATE_FORMAT(submitted_at, '%Y-%m-%d') AS day, COUNT(*) AS total,
                SUM(status = 'approved') AS approved, SUM(status = 'rejected') AS rejected,
                SUM(status = 'pending_review') AS waiting
         FROM submissions WHERE submitted_at >= ? AND submitted_at < ? GROUP BY day`, range),
      pool.query(
        `SELECT COUNT(*) AS total,
                COALESCE(SUM(status = 'approved'), 0) AS approved,
                COALESCE(SUM(status = 'rejected' AND reviewed_by IS NULL), 0) AS auto_rejected,
                COALESCE(SUM(status = 'rejected' AND reviewed_by IS NOT NULL), 0) AS admin_rejected,
                COALESCE(SUM(status = 'pending_review'), 0) AS waiting,
                COALESCE(SUM(CASE WHEN status = 'approved' THEN quantity ELSE 0 END), 0) AS items,
                COALESCE(SUM(points_awarded), 0) AS points_issued,
                COUNT(DISTINCT user_id) AS active_residents,
                AVG(CASE WHEN reviewed_by IS NOT NULL THEN TIMESTAMPDIFF(MINUTE, submitted_at, reviewed_at) END) AS avg_review_minutes
         FROM submissions WHERE submitted_at >= ? AND submitted_at < ?`, range),
      pool.query(
        `SELECT c.category_name AS category, SUM(s.quantity) AS items, COUNT(*) AS submissions
         FROM submissions s JOIN waste_categories c ON c.category_id = s.category_id
         WHERE s.status = 'approved' AND s.submitted_at >= ? AND s.submitted_at < ?
         GROUP BY c.category_name ORDER BY items DESC`, range),
      pool.query(
        `SELECT COUNT(*) AS approved,
                COALESCE(SUM(category_id = ai_category_id), 0) AS agreed,
                AVG(CASE WHEN category_id = ai_category_id THEN confidence_score END) AS conf_agreed,
                AVG(CASE WHEN category_id <> ai_category_id OR ai_category_id IS NULL THEN confidence_score END) AS conf_corrected
         FROM submissions WHERE status = 'approved' AND submitted_at >= ? AND submitted_at < ?`, range),
      pool.query(
        `SELECT u.user_id AS id, u.name, u.avatar_path, COUNT(*) AS submissions,
                COALESCE(SUM(s.status = 'approved'), 0) AS approved,
                COALESCE(SUM(s.points_awarded), 0) AS points
         FROM submissions s JOIN users u ON u.user_id = s.user_id
         WHERE s.submitted_at >= ? AND s.submitted_at < ?
         GROUP BY u.user_id, u.name, u.avatar_path ORDER BY points DESC, submissions DESC LIMIT 5`, range),
      pool.query("SELECT COUNT(*) AS n FROM users WHERE role = 'user' AND created_at >= ? AND created_at < ?", range),
      pool.query(
        'SELECT COUNT(*) AS n, COALESCE(SUM(points_spent), 0) AS points FROM redemptions WHERE redeemed_at >= ? AND redeemed_at < ?', range),
      pool.query(
        `SELECT w.reward_name AS name, COUNT(*) AS count, SUM(d.points_spent) AS points
         FROM redemptions d JOIN rewards w ON w.reward_id = d.reward_id
         WHERE d.redeemed_at >= ? AND d.redeemed_at < ? GROUP BY w.reward_id, w.reward_name ORDER BY count DESC LIMIT 5`, range),
      pool.query(
        `SELECT COUNT(*) AS attempts, COALESCE(SUM(success = 0), 0) AS failed,
                AVG(CASE WHEN success = 1 THEN latency_ms END) AS avg_ms
         FROM classification_logs WHERE created_at >= ? AND created_at < ?`, range),
    ]);

  const s = summary[0][0];
  const a = agreement[0][0];
  const g = gemini[0][0];
  const r = redemptions[0][0];

  const byDay = new Map(daily[0].map((row) => [row.day, row]));
  const dailyFilled = dayList.map((day) => {
    const row = byDay.get(day);
    return { day, total: num(row?.total), approved: num(row?.approved), rejected: num(row?.rejected), waiting: num(row?.waiting) };
  });

  const submissions = num(s.total);
  const approved = num(s.approved);
  const autoRejected = num(s.auto_rejected);
  const adminRejected = num(s.admin_rejected);

  return {
    period,
    offset,
    label: periodLabel(period, start, end),
    isCurrent: offset === 0,
    start,
    end,
    since: start, // kept for older clients
    to: end,
    days: dayList.length,
    summary: {
      submissions,
      approved,
      autoRejected,
      adminRejected,
      waiting: num(s.waiting),
      approvalRate: ratio(approved, approved + autoRejected + adminRejected),
      autoRejectRate: ratio(autoRejected, submissions),
      itemsRecycled: num(s.items),
      pointsIssued: num(s.points_issued),
      activeResidents: num(s.active_residents),
      newResidents: num(newResidents[0][0].n),
      avgReviewHours: s.avg_review_minutes === null ? null : rounded(Number(s.avg_review_minutes) / 60, 1),
    },
    daily: dailyFilled,
    byCategory: categories[0].map((c) => ({ category: c.category, items: num(c.items), submissions: num(c.submissions) })),
    aiAgreement: {
      approved: num(a.approved),
      agreed: num(a.agreed),
      rate: ratio(num(a.agreed), num(a.approved)),
      avgConfidenceAgreed: rounded(a.conf_agreed, 3),
      avgConfidenceCorrected: rounded(a.conf_corrected, 3),
    },
    topResidents: residents[0].map((u) => ({
      id: u.id, name: u.name, avatarUrl: publicUrl(u.avatar_path, 96), submissions: num(u.submissions), approved: num(u.approved), points: num(u.points),
    })),
    redemptions: {
      count: num(r.n),
      pointsSpent: num(r.points),
      topRewards: rewards[0].map((w) => ({ name: w.name, count: num(w.count), points: num(w.points) })),
    },
    gemini: {
      attempts: num(g.attempts),
      failedAttempts: num(g.failed),
      avgLatencyMs: g.avg_ms === null ? null : Math.round(Number(g.avg_ms)),
    },
  };
}
