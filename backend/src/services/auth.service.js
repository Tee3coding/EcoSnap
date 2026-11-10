import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { pool } from '../config/db.js';
import { env } from '../config/env.js';
import crypto from 'node:crypto';
import { AppError } from '../utils/error.js';
import { permissionsFor } from '../utils/permissions.js';
import { sendMail } from '../utils/mailer.js';

function signToken(user) {
  return jwt.sign({ sub: String(user.user_id), role: user.role }, env.jwtSecret, {
    expiresIn: env.jwtExpiresIn,
  });
}

function publicUser(u) {
  return {
    id: u.user_id,
    name: u.name,
    email: u.email,
    role: u.role,
    pointsBalance: u.points_balance,
    // Administrators only: their level and what it allows (the admin site hides the rest)
    ...(u.role === 'admin'
      ? { adminRole: u.admin_role ?? 'super', permissions: permissionsFor(u.admin_role) }
      : {}),
  };
}

export async function register({ name, email, password }) {
  const hash = await bcrypt.hash(password, 10);
  try {
    // role is always 'user'; admins are created by the seed script only
    const [result] = await pool.query(
      'INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, ?)',
      [name, email, hash, 'user']
    );
    const [rows] = await pool.query('SELECT * FROM users WHERE user_id = ?', [result.insertId]);
    return { token: signToken(rows[0]), user: publicUser(rows[0]) };
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') throw new AppError('Email is already registered', 409);
    throw err;
  }
}

export async function login({ email, password }) {
  const [rows] = await pool.query('SELECT * FROM users WHERE email = ?', [email]);
  const user = rows[0];
  const ok = user && (await bcrypt.compare(password, user.password_hash));
  if (!ok) throw new AppError('Invalid email or password', 401);
  if (!user.is_active) throw new AppError('This account is suspended', 403);

  await pool.query('UPDATE users SET last_login_at = NOW() WHERE user_id = ?', [user.user_id]);
  return { token: signToken(user), user: publicUser(user) };
}

export async function getMe(userId) {
  const [rows] = await pool.query('SELECT * FROM users WHERE user_id = ?', [userId]);
  const user = rows[0];
  if (!user || !user.is_active) throw new AppError('Account not available', 401);
  return publicUser(user);
}
// ---------- Forgot password ----------
const RESET_MINUTES = 15;
const MAX_ATTEMPTS = 5;
const hashCode = (code) => crypto.createHash('sha256').update(code).digest('hex');

// Always answers the same way, so nobody can use it to find out which emails are registered.
// The 6-digit code is emailed (or printed in the server console when no mail server is set up).
export async function requestPasswordReset(email) {
  const [rows] = await pool.query('SELECT user_id, name, is_active FROM users WHERE email = ?', [email]);
  const user = rows[0];
  if (!user || !user.is_active) return;

  const code = String(crypto.randomInt(0, 1000000)).padStart(6, '0');
  await pool.query('UPDATE password_resets SET used = 1 WHERE user_id = ? AND used = 0', [user.user_id]);
  await pool.query(
    'INSERT INTO password_resets (user_id, code_hash, expires_at) VALUES (?, ?, DATE_ADD(NOW(), INTERVAL ? MINUTE))',
    [user.user_id, hashCode(code), RESET_MINUTES]
  );
  await sendMail({
    to: email,
    subject: 'Your EcoSnap password reset code',
    text: `Hi ${user.name},\n\nYour EcoSnap password reset code is ${code}.\nIt expires in ${RESET_MINUTES} minutes. ` +
      `If you did not ask for this, you can ignore this email.`,
  });
}

// Finds the open code for an email and checks it. Wrong guesses are counted (5 at most);
// a right code is not used up, so it can be checked first and used again for the new password.
async function checkResetCode(email, code) {
  const [users] = await pool.query('SELECT user_id FROM users WHERE email = ?', [email]);
  const bad = () => new AppError('That code is not valid or has expired', 400);
  if (!users.length) throw bad();

  const userId = users[0].user_id;
  const [resets] = await pool.query(
    `SELECT reset_id, code_hash, attempts FROM password_resets
     WHERE user_id = ? AND used = 0 AND expires_at > NOW() ORDER BY reset_id DESC LIMIT 1`, [userId]);
  const reset = resets[0];
  if (!reset) throw bad();
  if (reset.attempts >= MAX_ATTEMPTS) throw new AppError('Too many wrong codes. Please ask for a new one.', 429);

  if (reset.code_hash !== hashCode(String(code))) {
    await pool.query('UPDATE password_resets SET attempts = attempts + 1 WHERE reset_id = ?', [reset.reset_id]);
    throw bad();
  }
  return userId;
}

// Step 2 of the reset: the app checks the code before it shows the new-password page
export async function verifyResetCode({ email, code }) {
  await checkResetCode(email, code);
  return { ok: true };
}

export async function resetPassword({ email, code, newPassword }) {
  const userId = await checkResetCode(email, code);
  const hash = await bcrypt.hash(newPassword, 10);
  await pool.query('UPDATE users SET password_hash = ? WHERE user_id = ?', [hash, userId]);
  await pool.query('UPDATE password_resets SET used = 1 WHERE user_id = ?', [userId]);
  return { ok: true };
}
