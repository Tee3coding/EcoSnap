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

function publicUser(u, branch = null) {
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
    // Branch managers only: the one drop-off location they manage
    ...(u.admin_role === 'branch_manager'
      ? { username: u.username, branch: branch ? { id: branch.location_id, name: branch.name } : null }
      : {}),
  };
}

async function branchOf(u) {
  if (u.admin_role !== 'branch_manager' || !u.branch_location_id) return null;
  const [rows] = await pool.query('SELECT location_id, name FROM drop_off_locations WHERE location_id = ?', [u.branch_location_id]);
  return rows[0] ?? null;
}

// ---------- Email verification ----------
const VERIFY_MINUTES = 15;
const MAX_ATTEMPTS = 5;
const hashCode = (code) => crypto.createHash('sha256').update(code).digest('hex');
export const NOT_VERIFIED = 'Please confirm your email first. We sent you a 6-digit code.';

// Emails a fresh 6-digit code (printed in the server console when no mail server is set up)
async function sendVerificationCode(user) {
  const code = String(crypto.randomInt(0, 1000000)).padStart(6, '0');
  await pool.query('UPDATE email_verifications SET used = 1 WHERE user_id = ? AND used = 0', [user.user_id]);
  await pool.query(
    'INSERT INTO email_verifications (user_id, code_hash, expires_at) VALUES (?, ?, DATE_ADD(NOW(), INTERVAL ? MINUTE))',
    [user.user_id, hashCode(code), VERIFY_MINUTES]
  );
  await sendMail({
    to: user.email,
    subject: 'Confirm your EcoSnap email',
    text: `Hi ${user.name},\n\nYour EcoSnap verification code is ${code}.\nIt expires in ${VERIFY_MINUTES} minutes. ` +
      `If you did not create an account, you can ignore this email.`,
  });
}

// The account is created but locked until the emailed code is entered.
export async function register({ name, email, password }) {
  const hash = await bcrypt.hash(password, 10);
  const [found] = await pool.query('SELECT user_id, email_verified FROM users WHERE email = ?', [email]);
  if (found.length && found[0].email_verified) throw new AppError('Email is already registered', 409);

  let userId;
  if (found.length) {
    // registered before but never confirmed: the new details replace the old ones and a new code is sent
    userId = found[0].user_id;
    await pool.query('UPDATE users SET name = ?, password_hash = ? WHERE user_id = ?', [name, hash, userId]);
  } else {
    try {
      // role is always 'user'; admins are created by the seed script only
      const [result] = await pool.query(
        'INSERT INTO users (name, email, password_hash, role, email_verified) VALUES (?, ?, ?, ?, 0)',
        [name, email, hash, 'user']
      );
      userId = result.insertId;
    } catch (err) {
      if (err.code === 'ER_DUP_ENTRY') throw new AppError('Email is already registered', 409);
      throw err;
    }
  }
  await sendVerificationCode({ user_id: userId, name, email });
  return { needsVerification: true, email };
}

// Used by "send a new code" and when an unconfirmed person tries to log in. Says nothing about unknown emails.
export async function resendVerification(email) {
  const [rows] = await pool.query('SELECT user_id, name, email FROM users WHERE email = ? AND email_verified = 0 AND is_active = 1', [email]);
  if (rows.length) await sendVerificationCode(rows[0]);
}

export async function verifyEmail({ email, code }) {
  const bad = () => new AppError('That code is not valid or has expired', 400);
  const [users] = await pool.query('SELECT * FROM users WHERE email = ? AND email_verified = 0', [email]);
  if (!users.length) throw bad();
  const user = users[0];

  const [list] = await pool.query(
    `SELECT verification_id, code_hash, attempts FROM email_verifications
     WHERE user_id = ? AND used = 0 AND expires_at > NOW() ORDER BY verification_id DESC LIMIT 1`, [user.user_id]);
  const row = list[0];
  if (!row) throw bad();
  if (row.attempts >= MAX_ATTEMPTS) throw new AppError('Too many wrong codes. Please ask for a new one.', 429);
  if (row.code_hash !== hashCode(String(code))) {
    await pool.query('UPDATE email_verifications SET attempts = attempts + 1 WHERE verification_id = ?', [row.verification_id]);
    throw bad();
  }

  await pool.query('UPDATE users SET email_verified = 1 WHERE user_id = ?', [user.user_id]);
  await pool.query('UPDATE email_verifications SET used = 1 WHERE user_id = ?', [user.user_id]);
  const verified = { ...user, email_verified: 1 };
  return { token: signToken(verified), user: publicUser(verified) };
}

// `email` may also be a branch manager's username. Administrators work on the website only: when the request
// says it comes from the phone app (X-Client: mobile) their login is refused here, not just hidden in the app.
export async function login({ email, password, client }) {
  const [rows] = await pool.query('SELECT * FROM users WHERE email = ? OR username = ?', [email, email]);
  const user = rows[0];
  const ok = user && (await bcrypt.compare(password, user.password_hash));
  if (!ok) throw new AppError('Invalid email or password', 401);
  if (!user.is_active) throw new AppError('This account is suspended', 403);
  if (user.role === 'admin' && client === 'mobile') {
    throw new AppError('Administrators log in on the website, not in the phone app', 403);
  }
  if (user.email_verified === 0) {
    await sendVerificationCode(user); // a fresh code, so the person can finish right away
    throw new AppError(NOT_VERIFIED, 403);
  }

  await pool.query('UPDATE users SET last_login_at = NOW() WHERE user_id = ?', [user.user_id]);
  return { token: signToken(user), user: publicUser(user, await branchOf(user)) };
}

export async function getMe(userId) {
  const [rows] = await pool.query('SELECT * FROM users WHERE user_id = ?', [userId]);
  const user = rows[0];
  if (!user || !user.is_active) throw new AppError('Account not available', 401);
  return publicUser(user, await branchOf(user));
}
// ---------- Forgot password ----------
const RESET_MINUTES = 15;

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
