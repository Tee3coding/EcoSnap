import bcrypt from 'bcryptjs';
import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { ADMIN_ROLES, permissionsFor } from '../utils/permissions.js';

const toDto = (r) => ({
  id: r.user_id,
  name: r.name,
  email: r.email,
  adminRole: r.admin_role ?? 'super',
  permissions: permissionsFor(r.admin_role),
  isActive: Boolean(r.is_active),
  lastLoginAt: r.last_login_at,
  createdAt: r.created_at,
});

const audit = (actorId, action, targetId, details) =>
  pool.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, ?, 'user', ?, ?)`,
    [actorId, action, targetId, JSON.stringify(details)]
  );

const SELECT = `SELECT user_id, name, email, admin_role, is_active, last_login_at, created_at FROM users`;

export async function listAdmins() {
  const [rows] = await pool.query(`${SELECT} WHERE role = 'admin' ORDER BY user_id`);
  return rows.map(toDto);
}

export async function createAdmin(actorId, { name, email, password, adminRole }) {
  if (!ADMIN_ROLES.includes(adminRole)) throw new AppError('Unknown administrator level', 400);
  const hash = await bcrypt.hash(password, 10);
  try {
    const [r] = await pool.query(
      `INSERT INTO users (name, email, password_hash, role, admin_role) VALUES (?, ?, ?, 'admin', ?)`,
      [name, email, hash, adminRole]
    );
    await audit(actorId, 'create_admin', r.insertId, { email, adminRole });
    const [rows] = await pool.query(`${SELECT} WHERE user_id = ?`, [r.insertId]);
    return toDto(rows[0]);
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') throw new AppError('Email is already registered', 409);
    throw err;
  }
}

// A super administrator can change another administrator's level or switch them on and off.
// You cannot change yourself, and at least one active super administrator must always remain.
export async function updateAdmin(actorId, id, { adminRole, isActive }) {
  if (id === actorId) throw new AppError('You cannot change your own administrator account', 400);
  if (adminRole !== undefined && !ADMIN_ROLES.includes(adminRole)) {
    throw new AppError('Unknown administrator level', 400);
  }

  const [rows] = await pool.query(`${SELECT} WHERE user_id = ? AND role = 'admin'`, [id]);
  if (!rows.length) throw new AppError('Administrator not found', 404);
  const current = rows[0];

  const losesSuper =
    (current.admin_role ?? 'super') === 'super' && current.is_active &&
    ((adminRole !== undefined && adminRole !== 'super') || isActive === false);
  if (losesSuper) {
    const [[{ n }]] = await pool.query(
      `SELECT COUNT(*) AS n FROM users
       WHERE role = 'admin' AND is_active = 1 AND COALESCE(admin_role, 'super') = 'super' AND user_id <> ?`, [id]);
    if (Number(n) === 0) throw new AppError('There must be at least one active super administrator', 409);
  }

  const fields = [];
  const params = [];
  if (adminRole !== undefined) { fields.push('admin_role = ?'); params.push(adminRole); }
  if (isActive !== undefined) { fields.push('is_active = ?'); params.push(isActive ? 1 : 0); }
  if (!fields.length) throw new AppError('Nothing to update', 400);

  await pool.query(`UPDATE users SET ${fields.join(', ')} WHERE user_id = ?`, [...params, id]);
  await audit(actorId, 'update_admin', id, { adminRole, isActive });
  const [out] = await pool.query(`${SELECT} WHERE user_id = ?`, [id]);
  return toDto(out[0]);
}
