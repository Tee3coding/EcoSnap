import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { pool } from '../config/db.js';
import { permissionsFor } from '../utils/permissions.js';

// The only addresses a branch manager may call
const BRANCH_MANAGER_PATHS = /^\/api\/(admin\/(schedules|my-branch)|auth\/me)(\/|\?|$)/;
export const isBranchManagerPath = (url) => BRANCH_MANAGER_PATHS.test(String(url));

export async function requireAuth(req, res, next) {
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Missing token' });
  }

  let payload;
  try {
    payload = jwt.verify(header.slice(7), env.jwtSecret);
  } catch {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }

  try {
    // Check the account on every request, so a suspension or role change takes effect immediately
    const [rows] = await pool.query(
      'SELECT role, admin_role, branch_location_id, is_active FROM users WHERE user_id = ?', [Number(payload.sub)]);
    const user = rows[0];
    if (!user) return res.status(401).json({ error: 'Account not found' });
    if (!user.is_active) return res.status(401).json({ error: 'This account is suspended' });
    req.user = {
      id: Number(payload.sub),
      role: user.role,
      adminRole: user.role === 'admin' ? (user.admin_role ?? 'super') : null,
      permissions: user.role === 'admin' ? permissionsFor(user.admin_role) : [],
      branchLocationId: user.branch_location_id ?? null,
    };
    // A branch manager can reach only its own bookings and branch details (and its own account), nothing else
    if (req.user.adminRole === 'branch_manager' && !isBranchManagerPath(req.originalUrl)) {
      return res.status(403).json({ error: 'Branch managers can only use the schedules and their own branch' });
    }
    next();
  } catch (err) {
    next(err);
  }
}

// Use after requireAuth: allows the request only if the administrator's level includes the permission
export const requirePermission = (permission) => (req, res, next) => {
  if (!req.user?.permissions?.includes(permission)) {
    return res.status(403).json({ error: 'Your administrator level cannot do this' });
  }
  next();
};
