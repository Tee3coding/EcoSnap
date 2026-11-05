import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { notifyUser } from './notification.service.js';
import { toUserRow } from './profile.service.js';
import { isBlockedBetween } from './social.service.js';

async function state(viewerId, targetId) {
  const [[followers]] = await pool.query('SELECT COUNT(*) AS n FROM follows WHERE following_id = ?', [targetId]);
  const [[mine]] = await pool.query(
    'SELECT COUNT(*) AS n FROM follows WHERE follower_id = ? AND following_id = ?', [viewerId, targetId]);
  return { isFollowing: Number(mine.n) > 0, followersCount: Number(followers.n) };
}

async function assertResident(userId) {
  const [rows] = await pool.query(
    "SELECT user_id FROM users WHERE user_id = ? AND role = 'user' AND is_active = 1", [userId]);
  if (!rows.length) throw new AppError('User not found', 404);
}

export async function follow(viewerId, targetId) {
  if (viewerId === targetId) throw new AppError('You cannot follow yourself', 400);
  await assertResident(targetId);
  if (await isBlockedBetween(viewerId, targetId)) throw new AppError('You cannot follow this person', 403);

  const [r] = await pool.query('INSERT IGNORE INTO follows (follower_id, following_id) VALUES (?, ?)', [viewerId, targetId]);

  // Only a brand-new follow notifies (a double tap does not)
  if (r.affectedRows === 1) {
    const [[me]] = await pool.query('SELECT name FROM users WHERE user_id = ?', [viewerId]);
    const [back] = await pool.query(
      'SELECT 1 FROM follows WHERE follower_id = ? AND following_id = ?', [targetId, viewerId]);
    const followBack = back.length > 0;
    void notifyUser(targetId, {
      type: 'new_follower',
      title: followBack ? 'Followed you back' : 'New follower',
      body: `${me.name} ${followBack ? 'followed you back' : 'started following you'}`,
      related: { type: 'user', id: viewerId },
      data: { screen: 'profile', userId: viewerId },
    });
  }
  return state(viewerId, targetId);
}

export async function unfollow(viewerId, targetId) {
  if (viewerId === targetId) throw new AppError('You cannot unfollow yourself', 400);
  await pool.query('DELETE FROM follows WHERE follower_id = ? AND following_id = ?', [viewerId, targetId]);
  return state(viewerId, targetId);
}

async function list(viewerId, userId, direction, { page = 1, limit = 30 }) {
  await assertResident(userId);
  const p = Math.max(1, Number.parseInt(page, 10) || 1);
  const l = Math.min(100, Math.max(1, Number.parseInt(limit, 10) || 30));
  // followers: people who follow userId; following: people userId follows
  const person = direction === 'followers' ? 'f.follower_id' : 'f.following_id';
  const owner = direction === 'followers' ? 'f.following_id' : 'f.follower_id';

  const [rows] = await pool.query(
    `SELECT u.user_id, u.name, u.avatar_path, u.bio,
            EXISTS(SELECT 1 FROM follows x WHERE x.follower_id = ? AND x.following_id = u.user_id) AS is_following,
            EXISTS(SELECT 1 FROM follows x WHERE x.follower_id = u.user_id AND x.following_id = ?) AS follows_you
     FROM follows f JOIN users u ON u.user_id = ${person}
     WHERE ${owner} = ? AND u.is_active = 1
     ORDER BY f.created_at DESC LIMIT ? OFFSET ?`,
    [viewerId, viewerId, userId, l, (p - 1) * l]
  );
  return { items: rows.map((r) => toUserRow(r, viewerId)), page: p, limit: l };
}

export const listFollowers = (viewerId, userId, query) => list(viewerId, userId, 'followers', query);
export const listFollowing = (viewerId, userId, query) => list(viewerId, userId, 'following', query);
