import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { notifyUser } from './notification.service.js';

const USER_SQL = `
  SELECT u.user_id, u.name, u.email, u.role, u.points_balance, u.is_active, u.created_at, u.last_login_at,
         (SELECT COUNT(*) FROM submissions s WHERE s.user_id = u.user_id) AS submissions,
         (SELECT COUNT(*) FROM submissions s WHERE s.user_id = u.user_id AND s.status = 'approved') AS approved
  FROM users u`;

const toUser = (r) => ({
  id: r.user_id,
  name: r.name,
  email: r.email,
  role: r.role,
  pointsBalance: Number(r.points_balance),
  isActive: Boolean(r.is_active),
  createdAt: r.created_at,
  lastLoginAt: r.last_login_at,
  submissions: Number(r.submissions ?? 0),
  approved: Number(r.approved ?? 0),
});

const audit = (conn, actorId, action, targetId, details) =>
  conn.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, ?, 'user', ?, ?)`,
    [actorId, action, targetId, JSON.stringify(details)]
  );

export async function listUsers({ search = '', role = 'user', page = 1, limit = 20 }) {
  if (!['user', 'admin', 'all'].includes(role)) throw new AppError('Invalid role filter', 400);
  const p = Math.max(1, Number.parseInt(page, 10) || 1);
  const l = Math.min(100, Math.max(1, Number.parseInt(limit, 10) || 20));

  const where = [];
  const params = [];
  if (role !== 'all') { where.push('u.role = ?'); params.push(role); }
  const q = String(search).trim();
  if (q) { where.push('(u.name LIKE ? OR u.email LIKE ?)'); params.push(`%${q}%`, `%${q}%`); }
  const clause = where.length ? `WHERE ${where.join(' AND ')}` : '';

  const [rows] = await pool.query(
    `${USER_SQL} ${clause} ORDER BY u.created_at DESC, u.user_id DESC LIMIT ? OFFSET ?`,
    [...params, l, (p - 1) * l]
  );
  const [count] = await pool.query(`SELECT COUNT(*) AS n FROM users u ${clause}`, params);
  return { items: rows.map(toUser), page: p, limit: l, total: Number(count[0].n) };
}

export async function getUser(id) {
  const [rows] = await pool.query(`${USER_SQL} WHERE u.user_id = ?`, [id]);
  if (!rows.length) throw new AppError('User not found', 404);
  const [tx] = await pool.query(
    `SELECT transaction_id AS id, type, amount, balance_after, note, created_at
     FROM point_transactions WHERE user_id = ? ORDER BY transaction_id DESC LIMIT 20`,
    [id]
  );
  return {
    user: toUser(rows[0]),
    transactions: tx.map((t) => ({
      id: t.id, type: t.type, amount: t.amount, balanceAfter: t.balance_after,
      note: t.note, createdAt: t.created_at,
    })),
  };
}

// Manual correction: a positive or negative amount, always with a reason
export async function adjustPoints(adminId, userId, amount, reason) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const [rows] = await conn.query('SELECT * FROM users WHERE user_id = ? FOR UPDATE', [userId]);
    const user = rows[0];
    if (!user) throw new AppError('User not found', 404);
    if (user.role !== 'user') throw new AppError('Points can only be adjusted for residents', 400);

    const balance = Number(user.points_balance);
    const newBalance = balance + amount;
    if (newBalance < 0) {
      throw new AppError(`The balance cannot go below 0. This resident has ${balance} points.`, 400);
    }

    await conn.query('UPDATE users SET points_balance = ? WHERE user_id = ?', [newBalance, userId]);
    await conn.query(
      `INSERT INTO point_transactions (user_id, type, amount, balance_after, note, created_by)
       VALUES (?, 'adjustment', ?, ?, ?, ?)`,
      [userId, amount, newBalance, reason, adminId]
    );
    await audit(conn, adminId, 'adjust_points', userId, { amount, reason, newBalance });

    await conn.commit();

    void notifyUser(userId, {
      type: 'system',
      title: 'Points adjusted',
      body: `An administrator ${amount > 0 ? 'added' : 'removed'} ${Math.abs(amount)} points: ${reason}`,
      data: { screen: 'history' },
    });

    return { userId, amount, newBalance };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
}

export async function setActive(adminId, userId, isActive) {
  if (adminId === userId) throw new AppError('You cannot change your own account status', 400);
  const [rows] = await pool.query('SELECT role FROM users WHERE user_id = ?', [userId]);
  if (!rows.length) throw new AppError('User not found', 404);
  if (rows[0].role !== 'user') throw new AppError('Only resident accounts can be suspended', 400);

  await pool.query('UPDATE users SET is_active = ? WHERE user_id = ?', [isActive ? 1 : 0, userId]);
  await audit(pool, adminId, isActive ? 'reactivate_user' : 'suspend_user', userId, { isActive });
  return { userId, isActive };
}