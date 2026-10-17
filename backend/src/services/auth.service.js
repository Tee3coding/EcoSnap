import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { pool } from '../config/db.js';
import { env } from '../config/env.js';
import { AppError } from '../utils/error.js';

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