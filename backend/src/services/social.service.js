import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { publicUrl } from './storage.service.js';

// SQL that hides content written by people the viewer blocked, or who blocked the viewer.
// `column` is the author column, e.g. "p.user_id". Needs the viewer id twice as parameters.
export const notBlockedSql = (column) =>
  `${column} NOT IN (SELECT blocked_id FROM user_blocks WHERE blocker_id = ?)
   AND ${column} NOT IN (SELECT blocker_id FROM user_blocks WHERE blocked_id = ?)`;

// ids the viewer should not see content from (either direction)
export async function blockedIds(viewerId) {
  const [rows] = await pool.query(
    `SELECT blocked_id AS id FROM user_blocks WHERE blocker_id = ?
     UNION SELECT blocker_id AS id FROM user_blocks WHERE blocked_id = ?`, [viewerId, viewerId]);
  return new Set(rows.map((r) => r.id));
}

export async function isBlockedBetween(a, b) {
  const [rows] = await pool.query(
    `SELECT 1 FROM user_blocks WHERE (blocker_id = ? AND blocked_id = ?) OR (blocker_id = ? AND blocked_id = ?) LIMIT 1`,
    [a, b, b, a]);
  return rows.length > 0;
}

// ---------------------------------------------------------------- likes
// Which of these posts / comments the viewer has liked
export async function likedSet(table, idColumn, viewerId, ids) {
  if (!ids.length) return new Set();
  const [rows] = await pool.query(
    `SELECT ${idColumn} AS id FROM ${table} WHERE user_id = ? AND ${idColumn} IN (?)`, [viewerId, ids]);
  return new Set(rows.map((r) => r.id));
}

async function setLike({ table, idColumn, targetTable, targetKey, userId, id, liked, visibleSql }) {
  const [targets] = await pool.query(`SELECT 1 FROM ${targetTable} WHERE ${targetKey} = ? AND ${visibleSql}`, [id]);
  if (!targets.length) throw new AppError('This is no longer available', 404);
  if (liked) await pool.query(`INSERT IGNORE INTO ${table} (${idColumn}, user_id) VALUES (?, ?)`, [id, userId]);
  else await pool.query(`DELETE FROM ${table} WHERE ${idColumn} = ? AND user_id = ?`, [id, userId]);
  const [[{ n }]] = await pool.query(`SELECT COUNT(*) AS n FROM ${table} WHERE ${idColumn} = ?`, [id]);
  return { id, liked, likeCount: Number(n) };
}

export const setPostLike = (userId, id, liked) => setLike({
  table: 'post_likes', idColumn: 'post_id', targetTable: 'posts', targetKey: 'post_id',
  userId, id, liked, visibleSql: "status = 'visible'",
});

export const setCommentLike = (userId, id, liked) => setLike({
  table: 'comment_likes', idColumn: 'comment_id', targetTable: 'comments', targetKey: 'comment_id',
  userId, id, liked, visibleSql: "status = 'visible'",
});

// ---------------------------------------------------------------- blocks
export async function block(userId, targetId) {
  if (userId === targetId) throw new AppError('You cannot block yourself', 400);
  const [rows] = await pool.query("SELECT role FROM users WHERE user_id = ?", [targetId]);
  if (!rows.length) throw new AppError('User not found', 404);
  if (rows[0].role !== 'user') throw new AppError('You cannot block an administrator', 400);

  await pool.query('INSERT IGNORE INTO user_blocks (blocker_id, blocked_id) VALUES (?, ?)', [userId, targetId]);
  // Blocking ends any follow between the two
  await pool.query(
    `DELETE FROM follows WHERE (follower_id = ? AND following_id = ?) OR (follower_id = ? AND following_id = ?)`,
    [userId, targetId, targetId, userId]);
  return { userId: targetId, blocked: true };
}

export async function unblock(userId, targetId) {
  await pool.query('DELETE FROM user_blocks WHERE blocker_id = ? AND blocked_id = ?', [userId, targetId]);
  return { userId: targetId, blocked: false };
}

export async function listBlocked(userId) {
  const [rows] = await pool.query(
    `SELECT u.user_id, u.name, u.avatar_path FROM user_blocks b JOIN users u ON u.user_id = b.blocked_id
     WHERE b.blocker_id = ? ORDER BY b.created_at DESC LIMIT 200`, [userId]);
  return rows.map((r) => ({ id: r.user_id, name: r.name, avatarUrl: publicUrl(r.avatar_path, 96) }));
}

// ---------------------------------------------------------------- reports
export async function createReport(reporterId, { targetType, targetId, reason }) {
  let ownerId;
  if (targetType === 'post') {
    const [r] = await pool.query("SELECT user_id FROM posts WHERE post_id = ? AND status = 'visible'", [targetId]);
    ownerId = r[0]?.user_id;
  } else if (targetType === 'comment') {
    const [r] = await pool.query("SELECT user_id FROM comments WHERE comment_id = ? AND status = 'visible'", [targetId]);
    ownerId = r[0]?.user_id;
  } else {
    const [r] = await pool.query("SELECT user_id FROM users WHERE user_id = ? AND role = 'user'", [targetId]);
    ownerId = r[0]?.user_id;
  }
  if (!ownerId) throw new AppError('This is no longer available', 404);
  if (ownerId === reporterId) throw new AppError('You cannot report your own content', 400);

  try {
    await pool.query(
      'INSERT INTO reports (reporter_id, target_type, target_id, reason) VALUES (?, ?, ?, ?)',
      [reporterId, targetType, targetId, reason]);
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') throw new AppError('You already reported this', 409);
    throw err;
  }
  return { reported: true };
}
