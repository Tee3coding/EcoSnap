import 'dotenv/config';
import bcrypt from 'bcryptjs';
import { pool } from '../src/config/db.js';

const [email, password, name = 'Administrator'] = process.argv.slice(2);
if (!email || !password) {
  console.error('Usage: node scripts/seed-admin.js <email> <password> [name]');
  process.exit(1);
}

const hash = await bcrypt.hash(password, 10);
await pool.query(
  `INSERT INTO users (name, email, password_hash, role)
   VALUES (?, ?, ?, 'admin')
   ON DUPLICATE KEY UPDATE password_hash = VALUES(password_hash), role = 'admin'`,
  [name, email.toLowerCase(), hash]
);
console.log(`Admin ready: ${email}`);
await pool.end();