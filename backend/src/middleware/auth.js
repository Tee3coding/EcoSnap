import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { pool } from '../config/db.js';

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
    // Check the account on every request, so a suspension takes effect immediately
    const [rows] = await pool.query('SELECT role, is_active FROM users WHERE user_id = ?', [Number(payload.sub)]);
    const user = rows[0];
    if (!user) return res.status(401).json({ error: 'Account not found' });
    if (!user.is_active) return res.status(401).json({ error: 'This account is suspended' });
    req.user = { id: Number(payload.sub), role: user.role };
    next();
  } catch (err) {
    next(err);
  }
}