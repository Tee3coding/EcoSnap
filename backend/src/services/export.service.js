import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { WAITING_WHERE } from './review.service.js';
import { listForAdmin } from './schedule.service.js';

function toCsv(columns, rows) {
  const cell = (v) => {
    if (v === null || v === undefined) return '';
    let s = v instanceof Date ? v.toISOString().replace('T', ' ').slice(0, 19) : String(v);
    if (/^[=+\-@\t\r]/.test(s)) s = `'${s}`;
    return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  return [columns.join(','), ...rows.map((r) => columns.map((c) => cell(r[c])).join(','))].join('\r\n') + '\r\n';
}

const SUBMISSION_FILTERS = {
  pending_review: WAITING_WHERE,
  approved: `(s.status = 'approved' OR (s.status = 'auto_approved' AND s.reviewed_by IS NOT NULL))`,
  rejected: "s.status = 'rejected'",
  failed: "s.status = 'failed'",
  all: '1 = 1',
};

const like = (q) => `%${String(q ?? '').trim()}%`;
const stamp = () => new Date().toISOString().slice(0, 10);

const REPORTS = {
  async submissions({ status = 'all', search = '' }) {
    const filter = SUBMISSION_FILTERS[status];
    if (!filter) throw new AppError('Invalid status filter', 400);
    const params = [];
    let where = filter;
    if (String(search).trim()) {
      where += ' AND (u.name LIKE ? OR u.email LIKE ? OR ac.category_name LIKE ? OR s.item_description LIKE ?)';
      params.push(like(search), like(search), like(search), like(search));
    }
    const [rows] = await pool.query(
      `SELECT s.submission_id AS id, s.submitted_at, u.name AS resident, u.email, s.status,
              ac.category_name AS ai_category, fc.category_name AS final_category, s.quantity,
              s.confidence_score AS confidence, s.points_held, s.points_awarded, s.rejection_reason, s.reviewed_at
       FROM submissions s JOIN users u ON u.user_id = s.user_id
       LEFT JOIN waste_categories ac ON ac.category_id = s.ai_category_id
       LEFT JOIN waste_categories fc ON fc.category_id = s.category_id
       WHERE ${where} ORDER BY s.submitted_at DESC`, params);
    return {
      name: `submissions_${status}`,
      columns: ['id', 'submitted_at', 'resident', 'email', 'status', 'ai_category', 'final_category', 'quantity',
        'confidence', 'points_held', 'points_awarded', 'rejection_reason', 'reviewed_at'],
      rows,
    };
  },

  async users({ role = 'all', search = '' }) {
    if (!['user', 'admin', 'all'].includes(role)) throw new AppError('Invalid role filter', 400);
    const where = [];
    const params = [];
    if (role !== 'all') { where.push('u.role = ?'); params.push(role); }
    if (String(search).trim()) { where.push('(u.name LIKE ? OR u.email LIKE ?)'); params.push(like(search), like(search)); }
    const [rows] = await pool.query(
      `SELECT u.user_id AS id, u.name, u.email, u.role, u.points_balance, u.is_active,
              (SELECT COUNT(*) FROM submissions s WHERE s.user_id = u.user_id) AS submissions,
              (SELECT COUNT(*) FROM submissions s WHERE s.user_id = u.user_id AND s.status = 'approved') AS approved,
              u.created_at AS joined_at, u.last_login_at
       FROM users u ${where.length ? `WHERE ${where.join(' AND ')}` : ''} ORDER BY u.created_at DESC`, params);
    return {
      name: `users_${role === 'user' ? 'residents' : role === 'admin' ? 'admins' : 'all'}`,
      columns: ['id', 'name', 'email', 'role', 'points_balance', 'is_active', 'submissions', 'approved', 'joined_at', 'last_login_at'],
      rows,
    };
  },

  async points({ search = '' }) {
    const params = [];
    let where = '';
    if (String(search).trim()) { where = 'WHERE u.name LIKE ? OR u.email LIKE ?'; params.push(like(search), like(search)); }
    const [rows] = await pool.query(
      `SELECT t.transaction_id AS id, t.created_at, u.name AS resident, u.email, t.type, t.amount, t.balance_after, t.note
       FROM point_transactions t JOIN users u ON u.user_id = t.user_id ${where} ORDER BY t.transaction_id DESC`, params);
    return { name: 'points_history', columns: ['id', 'created_at', 'resident', 'email', 'type', 'amount', 'balance_after', 'note'], rows };
  },

  async redemptions() {
    const [rows] = await pool.query(
      `SELECT d.redemption_id AS id, d.redeemed_at, u.name AS resident, u.email, w.reward_name AS reward,
              d.points_spent, d.voucher_code,
              IF(d.status = 'issued' AND d.expires_at IS NOT NULL AND d.expires_at < NOW(), 'expired', d.status) AS status,
              d.expires_at
       FROM redemptions d JOIN users u ON u.user_id = d.user_id JOIN rewards w ON w.reward_id = d.reward_id
       ORDER BY d.redemption_id DESC`);
    return { name: 'redemptions', columns: ['id', 'redeemed_at', 'resident', 'email', 'reward', 'points_spent', 'voucher_code', 'status', 'expires_at'], rows };
  },

  async schedules(query, scope) {
    const { items } = await listForAdmin(scope, query, { max: 10000 });
    const q = String(query.search ?? '').trim().toLowerCase();
    const matched = q ? items.filter((b) => `${b.resident.name} ${b.resident.email}`.toLowerCase().includes(q)) : items;
    const rows = matched.map((b) => ({
      id: b.id, date: b.date, start: b.time, end: b.endTime, status: b.status,
      branch: b.location.name, resident: b.resident.name, email: b.resident.email,
      category: b.item.category, quantity: b.item.quantity, points: b.points, submission_id: b.submissionId,
    }));
    return {
      name: `schedules_${FILTER_NAMES.has(query.status) ? query.status : 'upcoming'}`,
      columns: ['id', 'date', 'start', 'end', 'status', 'branch', 'resident', 'email', 'category', 'quantity', 'points', 'submission_id'],
      rows,
    };
  },
};

const FILTER_NAMES = new Set(['upcoming', 'today', 'completed', 'missed', 'cancelled']);

export const EXPORT_KINDS = Object.keys(REPORTS);

export async function exportCsv(kind, query = {}, scope = { locationId: null }) {
  const report = REPORTS[kind];
  if (!report) throw new AppError(`Unknown report. Choose one of: ${EXPORT_KINDS.join(', ')}`, 400);
  const { name, columns, rows } = await report(query, scope);
  return { filename: `ecosnap_${name}_${stamp()}.csv`, csv: toCsv(columns, rows) };
}

export { toCsv };
