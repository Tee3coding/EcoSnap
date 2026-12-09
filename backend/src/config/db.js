import mysql from 'mysql2/promise';
import { env } from './env.js';

export const pool = mysql.createPool({
  host: env.db.host,
  port: env.db.port,
  user: env.db.user,
  password: env.db.password,
  database: env.db.name,
  waitForConnections: true,
  connectionLimit: 10,
  ...(env.db.timezone && { timezone: env.db.timezone }),
  ...(env.db.ssl && { ssl: { minVersion: 'TLSv1.2', rejectUnauthorized: true } }),
});

if (env.db.timezone) {
  pool.pool.on('connection', (conn) => {
    conn.query('SET time_zone = ?', [env.db.timezone]);
  });
}
