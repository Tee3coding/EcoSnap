import bcrypt from 'bcryptjs';
import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { ADMIN_ROLES, permissionsFor } from '../utils/permissions.js';

const toDto = (r) => ({
  id: r.user_id,
  name: r.name,
  email: r.email,
  adminRole: r.admin_role ?? 'super',
  username: r.username ?? null,
  branch: r.branch_location_id ? { id: r.branch_location_id, name: r.branch_name ?? null } : null,
  permissions: permissionsFor(r.admin_role),
  isActive: Boolean(r.is_active),
  lastLoginAt: r.last_login_at,
  createdAt: r.created_at,
});

// Stored in the email column (it must be unique and not empty); never shown or used for sending
export const branchEmail = (username) => `${username}@branch.ecosnap.local`;

const audit = (actorId, action, targetId, details) =>
  pool.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, ?, 'user', ?, ?)`,
    [actorId, action, targetId, JSON.stringify(details)]
  );

const SELECT = `SELECT user_id, name, email, username, admin_role, branch_location_id, is_active, last_login_at, created_at,
  (SELECT name FROM drop_off_locations WHERE location_id = users.branch_location_id) AS branch_name FROM users`;

export async function listAdmins() {
  const [rows] = await pool.query(`${SELECT} WHERE role = 'admin' ORDER BY user_id`);
  return rows.map(toDto);
}

// A branch manager has no email: it signs in with a username and manages exactly one drop-off location.
// Only a super administrator creates one (there is no sign-up), and each branch has one manager.
export async function createAdmin(actorId, { name, email, password, adminRole, username, branchLocationId }) {
  if (!ADMIN_ROLES.includes(adminRole)) throw new AppError('Unknown administrator level', 400);
  const isBranch = adminRole === 'branch_manager';
  if (isBranch) {
    if (!username || !branchLocationId) throw new AppError('Choose a branch and a username', 400);
    const [places] = await pool.query('SELECT location_id FROM drop_off_locations WHERE location_id = ?', [branchLocationId]);
    if (!places.length) throw new AppError('Branch not found', 404);
    const [taken] = await pool.query(`SELECT 1 FROM users WHERE branch_location_id = ? AND role = 'admin'`, [branchLocationId]);
    if (taken.length) throw new AppError('This branch already has a manager', 409);
    email = branchEmail(username);
  } else if (!email) {
    throw new AppError('Enter an email', 400);
  }
  const hash = await bcrypt.hash(password, 10);
  try {
    const [r] = await pool.query(
      `INSERT INTO users (name, email, username, password_hash, role, admin_role, branch_location_id) VALUES (?, ?, ?, ?, 'admin', ?, ?)`,
      [name, email, isBranch ? username : null, hash, adminRole, isBranch ? branchLocationId : null]
    );
    await audit(actorId, 'create_admin', r.insertId, { email, adminRole, ...(isBranch ? { username, branchLocationId } : {}) });
    const [rows] = await pool.query(`${SELECT} WHERE user_id = ?`, [r.insertId]);
    return toDto(rows[0]);
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') throw new AppError(isBranch ? 'That username is already taken' : 'Email is already registered', 409);
    throw err;
  }
}

// A super administrator can change another administrator's level or switch them on and off.
// You cannot change yourself, and at least one active super administrator must always remain.
export async function updateAdmin(actorId, id, { adminRole, isActive, password }) {
  if (id === actorId) throw new AppError('You cannot change your own administrator account', 400);
  if (adminRole !== undefined && !ADMIN_ROLES.includes(adminRole)) {
    throw new AppError('Unknown administrator level', 400);
  }
  if (adminRole === 'branch_manager') throw new AppError('Create a new branch manager instead of changing the level', 400);

  const [rows] = await pool.query(`${SELECT} WHERE user_id = ? AND role = 'admin'`, [id]);
  if (!rows.length) throw new AppError('Administrator not found', 404);
  const current = rows[0];
  if (current.admin_role === 'branch_manager' && adminRole !== undefined) {
    throw new AppError('A branch manager keeps its level. Switch it off or create another account.', 400);
  }
  if (password !== undefined && current.admin_role !== 'branch_manager') {
    throw new AppError('Only a branch manager password can be set here', 400);
  }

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
  if (password !== undefined) { fields.push('password_hash = ?'); params.push(await bcrypt.hash(password, 10)); }
  if (!fields.length) throw new AppError('Nothing to update', 400);

  await pool.query(`UPDATE users SET ${fields.join(', ')} WHERE user_id = ?`, [...params, id]);
  await audit(actorId, 'update_admin', id, { adminRole, isActive, passwordChanged: password !== undefined });
  const [out] = await pool.query(`${SELECT} WHERE user_id = ?`, [id]);
  return toDto(out[0]);
}
