import { pool } from '../config/db.js';

const clamp = (n, min, max) => Math.min(max, Math.max(min, n));

// A page of admin actions, newest first. Optional filters: action (exact), search (action, actor or target).
export async function listAuditLogs({ page = 1, limit = 30, action, search } = {}) {
  const p = Math.max(1, Number.parseInt(page, 10) || 1);
  const l = clamp(Number.parseInt(limit, 10) || 30, 1, 100);
  const where = [];
  const params = [];
  if (action) { where.push('a.action = ?'); params.push(String(action)); }
  if (search) {
    where.push('(a.action LIKE ? OR u.name LIKE ? OR u.email LIKE ? OR a.target_type LIKE ?)');
    const q = `%${String(search).slice(0, 60)}%`;
    params.push(q, q, q, q);
  }
  const clause = where.length ? `WHERE ${where.join(' AND ')}` : '';

  const [rows] = await pool.query(
    `SELECT a.log_id, a.action, a.target_type, a.target_id, a.details, a.created_at,
            a.actor_id, u.name AS actor_name, u.email AS actor_email
     FROM audit_logs a LEFT JOIN users u ON u.user_id = a.actor_id
     ${clause} ORDER BY a.log_id DESC LIMIT ? OFFSET ?`,
    [...params, l, (p - 1) * l]
  );
  const [[{ n }]] = await pool.query(
    `SELECT COUNT(*) AS n FROM audit_logs a LEFT JOIN users u ON u.user_id = a.actor_id ${clause}`, params);
  const [actions] = await pool.query('SELECT DISTINCT action FROM audit_logs ORDER BY action');

  return {
    items: rows.map((r) => ({
      id: r.log_id,
      action: r.action,
      targetType: r.target_type,
      targetId: r.target_id,
      details: typeof r.details === 'string' ? safeParse(r.details) : r.details,
      createdAt: r.created_at,
      actor: r.actor_id ? { id: r.actor_id, name: r.actor_name, email: r.actor_email } : null, // null = the system
    })),
    actions: actions.map((a) => a.action),
    page: p, limit: l, total: Number(n),
  };
}

function safeParse(s) {
  try { return JSON.parse(s); } catch { return s; }
}
