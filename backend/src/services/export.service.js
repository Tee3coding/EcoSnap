import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';

// Turns rows into CSV. Cells that start with = + - @ get a leading quote so a spreadsheet
// never treats user-written text as a formula.
function toCsv(columns, rows) {
  const cell = (v) => {
    if (v === null || v === undefined) return '';
    let s = v instanceof Date ? v.toISOString().replace('T', ' ').slice(0, 19) : String(v);
    if (/^[=+\-@\t\r]/.test(s)) s = `'${s}`;
    return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  return [columns.join(','), ...rows.map((r) => columns.map((c) => cell(r[c])).join(','))].join('\r\n') + '\r\n';
}

const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

// Each report: a query that takes (from, toExclusive) and the column order
const REPORTS = {
  submissions: {
    columns: ['id', 'submitted_at', 'resident', 'email', 'status', 'ai_category', 'final_category', 'quantity',
      'points_awarded', 'confidence', 'rejection_reason', 'reviewed_at'],
    sql: `SELECT s.submission_id AS id, s.submitted_at, u.name AS resident, u.email, s.status,
                 ac.category_name AS ai_category, fc.category_name AS final_category, s.quantity,
                 s.points_awarded, s.confidence_score AS confidence, s.rejection_reason, s.reviewed_at
          FROM submissions s JOIN users u ON u.user_id = s.user_id
          LEFT JOIN waste_categories ac ON ac.category_id = s.ai_category_id
          LEFT JOIN waste_categories fc ON fc.category_id = s.category_id
          WHERE s.submitted_at >= ? AND s.submitted_at < ? ORDER BY s.submission_id`,
  },
  redemptions: {
    columns: ['id', 'redeemed_at', 'resident', 'email', 'reward', 'points_spent', 'voucher_code', 'status', 'expires_at'],
    sql: `SELECT d.redemption_id AS id, d.redeemed_at, u.name AS resident, u.email, w.reward_name AS reward,
                 d.points_spent, d.voucher_code,
                 IF(d.status = 'issued' AND d.expires_at IS NOT NULL AND d.expires_at < NOW(), 'expired', d.status) AS status,
                 d.expires_at
          FROM redemptions d JOIN users u ON u.user_id = d.user_id JOIN rewards w ON w.reward_id = d.reward_id
          WHERE d.redeemed_at >= ? AND d.redeemed_at < ? ORDER BY d.redemption_id`,
  },
  points: {
    columns: ['id', 'created_at', 'resident', 'email', 'type', 'amount', 'balance_after', 'note'],
    sql: `SELECT t.transaction_id AS id, t.created_at, u.name AS resident, u.email, t.type, t.amount,
                 t.balance_after, t.note
          FROM point_transactions t JOIN users u ON u.user_id = t.user_id
          WHERE t.created_at >= ? AND t.created_at < ? ORDER BY t.transaction_id`,
  },
  users: {
    columns: ['id', 'name', 'email', 'role', 'points_balance', 'is_active', 'submissions', 'approved', 'joined_at',
      'last_login_at'],
    sql: `SELECT u.user_id AS id, u.name, u.email, u.role, u.points_balance, u.is_active,
                 (SELECT COUNT(*) FROM submissions s WHERE s.user_id = u.user_id) AS submissions,
                 (SELECT COUNT(*) FROM submissions s WHERE s.user_id = u.user_id AND s.status = 'approved') AS approved,
                 u.created_at AS joined_at, u.last_login_at
          FROM users u WHERE u.created_at >= ? AND u.created_at < ? ORDER BY u.user_id`,
  },
};

export const EXPORT_KINDS = Object.keys(REPORTS);

// from and to are YYYY-MM-DD (to is inclusive). Returns { filename, csv }.
export async function exportCsv(kind, { from, to } = {}) {
  const report = REPORTS[kind];
  if (!report) throw new AppError(`Unknown report. Choose one of: ${EXPORT_KINDS.join(', ')}`, 400);
  if ((from && !DATE_RE.test(from)) || (to && !DATE_RE.test(to))) {
    throw new AppError('Dates must look like 2026-11-30', 400);
  }

  const start = from || '2000-01-01';
  const end = to || '2100-01-01';
  // End of the "to" day: the day after, exclusive
  const endExclusive = new Date(`${end}T00:00:00Z`);
  endExclusive.setUTCDate(endExclusive.getUTCDate() + 1);

  const [rows] = await pool.query(report.sql, [start, endExclusive.toISOString().slice(0, 10)]);
  const suffix = from || to ? `_${from || 'start'}_to_${to || 'now'}` : '';
  return { filename: `ecosnap_${kind}${suffix}.csv`, csv: toCsv(report.columns, rows) };
}

export { toCsv };
