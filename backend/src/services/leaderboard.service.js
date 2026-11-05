import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { publicUrl } from './storage.service.js';

// Points earned from approved photos in the period (adjustments and redemptions do not count)
const PERIOD_START = {
  week: 'DATE_SUB(CURDATE(), INTERVAL WEEKDAY(CURDATE()) DAY)', // Monday
  month: "DATE_FORMAT(CURDATE(), '%Y-%m-01')",
  all: "'2000-01-01'",
};

export async function getLeaderboard(viewerId, { period = 'week' } = {}) {
  if (!PERIOD_START[period]) throw new AppError('period must be week, month or all', 400);
  const since = PERIOD_START[period];

  const [rows] = await pool.query(
    `SELECT u.user_id, u.name, u.avatar_path, SUM(t.amount) AS points
     FROM point_transactions t JOIN users u ON u.user_id = t.user_id
     WHERE t.type = 'earn' AND t.created_at >= ${since} AND u.role = 'user' AND u.is_active = 1
     GROUP BY u.user_id, u.name, u.avatar_path
     ORDER BY points DESC, u.user_id ASC LIMIT 20`
  );

  const [[mine]] = await pool.query(
    `SELECT COALESCE(SUM(amount), 0) AS points FROM point_transactions
     WHERE user_id = ? AND type = 'earn' AND created_at >= ${since}`, [viewerId]);
  const myPoints = Number(mine.points);
  let myRank = null;
  if (myPoints > 0) {
    const [[r]] = await pool.query(
      `SELECT COUNT(*) AS ahead FROM (
         SELECT t.user_id FROM point_transactions t JOIN users u ON u.user_id = t.user_id
         WHERE t.type = 'earn' AND t.created_at >= ${since} AND u.role = 'user' AND u.is_active = 1
         GROUP BY t.user_id HAVING SUM(t.amount) > ?
       ) x`, [myPoints]);
    myRank = Number(r.ahead) + 1;
  }

  return {
    period,
    items: rows.map((r, i) => ({
      rank: i + 1,
      id: r.user_id,
      name: r.name,
      avatarUrl: publicUrl(r.avatar_path, 96),
      points: Number(r.points),
      isMe: r.user_id === viewerId,
    })),
    me: { points: myPoints, rank: myRank },
  };
}
