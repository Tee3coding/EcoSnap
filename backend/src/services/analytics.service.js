import { AppError } from '../utils/error.js';
import { pool } from '../config/db.js';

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

const num = (v) => (v === null || v === undefined ? 0 : Number(v));
const rounded = (v, digits) => (v === null || v === undefined ? null : Number(Number(v).toFixed(digits)));
const ratio = (a, b) => (b > 0 ? Number((a / b).toFixed(3)) : null);

// ['2026-10-22', ..., '2026-10-28'] ending today
function lastDays(today, n) {
  const out = [];
  const base = new Date(`${today}T00:00:00Z`);
  for (let i = n - 1; i >= 0; i--) {
    const d = new Date(base);
    d.setUTCDate(d.getUTCDate() - i);
    out.push(d.toISOString().slice(0, 10));
  }
  return out;
}

export async function getAnalytics(daysParam) {
  const days = daysParam === undefined ? 30 : Number.parseInt(daysParam, 10);
  if (![7, 30, 90].includes(days)) throw new AppError('days must be 7, 30 or 90', 400);

  const [[t]] = await pool.query("SELECT DATE_FORMAT(CURDATE(), '%Y-%m-%d') AS today");
  const dayList = lastDays(t.today, days);
  const since = dayList[0];

  const [daily, summary, categories, agreement, residents, newResidents, redemptions, rewards, gemini] =
    await Promise.all([
      pool.query(
        `SELECT DATE_FORMAT(submitted_at, '%Y-%m-%d') AS day, COUNT(*) AS total,
                SUM(status = 'approved') AS approved, SUM(status = 'rejected') AS rejected,
                SUM(status = 'pending_review') AS waiting
         FROM submissions WHERE submitted_at >= ? GROUP BY day`, [since]),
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
         FROM submissions WHERE submitted_at >= ?`, [since]),
      pool.query(
        `SELECT c.category_name AS category, SUM(s.quantity) AS items, COUNT(*) AS submissions
         FROM submissions s JOIN waste_categories c ON c.category_id = s.category_id
         WHERE s.status = 'approved' AND s.submitted_at >= ?
         GROUP BY c.category_name ORDER BY items DESC`, [since]),
      pool.query(
        `SELECT COUNT(*) AS approved,
                COALESCE(SUM(category_id = ai_category_id), 0) AS agreed,
                AVG(CASE WHEN category_id = ai_category_id THEN confidence_score END) AS conf_agreed,
                AVG(CASE WHEN category_id <> ai_category_id OR ai_category_id IS NULL THEN confidence_score END) AS conf_corrected
         FROM submissions WHERE status = 'approved' AND submitted_at >= ?`, [since]),
      pool.query(
        `SELECT u.user_id AS id, u.name, COUNT(*) AS submissions,
                COALESCE(SUM(s.status = 'approved'), 0) AS approved,
                COALESCE(SUM(s.points_awarded), 0) AS points
         FROM submissions s JOIN users u ON u.user_id = s.user_id
         WHERE s.submitted_at >= ?
         GROUP BY u.user_id, u.name ORDER BY points DESC, submissions DESC LIMIT 5`, [since]),
      pool.query("SELECT COUNT(*) AS n FROM users WHERE role = 'user' AND created_at >= ?", [since]),
      pool.query(
        'SELECT COUNT(*) AS n, COALESCE(SUM(points_spent), 0) AS points FROM redemptions WHERE redeemed_at >= ?', [since]),
      pool.query(
        `SELECT w.reward_name AS name, COUNT(*) AS count, SUM(d.points_spent) AS points
         FROM redemptions d JOIN rewards w ON w.reward_id = d.reward_id
         WHERE d.redeemed_at >= ? GROUP BY w.reward_id, w.reward_name ORDER BY count DESC LIMIT 5`, [since]),
      pool.query(
        `SELECT COUNT(*) AS attempts, COALESCE(SUM(success = 0), 0) AS failed,
                AVG(CASE WHEN success = 1 THEN latency_ms END) AS avg_ms
         FROM classification_logs WHERE created_at >= ?`, [since]),
    ]);

  const s = summary[0][0];
  const a = agreement[0][0];
  const g = gemini[0][0];
  const r = redemptions[0][0];

  const byDay = new Map(daily[0].map((row) => [row.day, row]));
  const dailyFilled = dayList.map((day) => {
    const row = byDay.get(day);
    return {
      day,
      total: num(row?.total),
      approved: num(row?.approved),
      rejected: num(row?.rejected),
      waiting: num(row?.waiting),
    };
  });

  const submissions = num(s.total);
  const approved = num(s.approved);
  const autoRejected = num(s.auto_rejected);
  const adminRejected = num(s.admin_rejected);

  return {
    days,
    since,
    to: t.today,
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
    byCategory: categories[0].map((c) => ({
      category: c.category, items: num(c.items), submissions: num(c.submissions),
    })),
    aiAgreement: {
      approved: num(a.approved),
      agreed: num(a.agreed),
      rate: ratio(num(a.agreed), num(a.approved)),
      avgConfidenceAgreed: rounded(a.conf_agreed, 3),
      avgConfidenceCorrected: rounded(a.conf_corrected, 3),
    },
    topResidents: residents[0].map((u) => ({
      id: u.id, name: u.name, submissions: num(u.submissions), approved: num(u.approved), points: num(u.points),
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

