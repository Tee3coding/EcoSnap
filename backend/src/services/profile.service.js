import bcrypt from 'bcryptjs';
import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { toAvatar } from '../utils/imageProcessor.js';
import { AVATAR_FOLDER } from '../config/constants.js';
import { uploadPublicImage, publicUrl, deleteImage } from './storage.service.js';
import { notBlockedSql } from './social.service.js';

// One person in a list (followers, following, search results)
export const toUserRow = (r, viewerId) => ({
  id: r.user_id,
  name: r.name,
  avatarUrl: publicUrl(r.avatar_path, 128),
  bio: r.bio,
  isMe: r.user_id === viewerId,
  isFollowing: Boolean(r.is_following),
  followsYou: Boolean(r.follows_you),
});

export async function getProfile(viewerId, userId) {
  const [rows] = await pool.query(
    `SELECT u.user_id, u.name, u.email, u.avatar_path, u.bio, u.location, u.gender, u.age, u.created_at,
            (SELECT COUNT(*) FROM follows WHERE following_id = u.user_id) AS followers,
            (SELECT COUNT(*) FROM follows WHERE follower_id = u.user_id) AS following,
            (SELECT COUNT(*) FROM posts WHERE user_id = u.user_id AND status = 'visible') AS posts,
            EXISTS(SELECT 1 FROM follows WHERE follower_id = ? AND following_id = u.user_id) AS is_following,
            EXISTS(SELECT 1 FROM follows WHERE follower_id = u.user_id AND following_id = ?) AS follows_you
     FROM users u WHERE u.user_id = ? AND u.role = 'user' AND u.is_active = 1`,
    [viewerId, viewerId, userId]
  );
  if (!rows.length) throw new AppError('Profile not found', 404);
  const r = rows[0];
  const isMe = viewerId === userId;
  return {
    id: r.user_id,
    name: r.name,
    avatarUrl: publicUrl(r.avatar_path, 300),
    bio: r.bio,
    location: r.location,
    postsCount: Number(r.posts),
    followersCount: Number(r.followers),
    followingCount: Number(r.following),
    isMe,
    isFollowing: Boolean(r.is_following),
    followsYou: Boolean(r.follows_you),
    joinedAt: r.created_at,
    // Private details: only the owner sees email, gender and age
    ...(isMe ? { email: r.email, gender: r.gender, age: r.age } : {}),
  };
}

export async function updateProfile(userId, changes) {
  const { email, currentPassword, ...rest } = changes;
  const columns = { name: 'name', bio: 'bio', location: 'location', gender: 'gender', age: 'age' };
  const fields = [];
  const params = [];
  for (const [key, column] of Object.entries(columns)) {
    if (rest[key] !== undefined) {
      fields.push(`${column} = ?`);
      params.push(rest[key] === '' ? null : rest[key]);
    }
  }

  // Changing the email is a sensitive change, so the current password is required
  if (email !== undefined) {
    const [rows] = await pool.query('SELECT email, password_hash FROM users WHERE user_id = ?', [userId]);
    if (!rows.length) throw new AppError('Profile not found', 404);
    if (email.toLowerCase() !== rows[0].email.toLowerCase()) {
      if (!currentPassword) throw new AppError('Enter your current password to change your email', 400);
      const ok = await bcrypt.compare(currentPassword, rows[0].password_hash);
      if (!ok) throw new AppError('Your current password is not correct', 403);
      fields.push('email = ?');
      params.push(email.toLowerCase());
    }
  }

  if (!fields.length) return getProfile(userId, userId); // nothing actually changed

  try {
    await pool.query(`UPDATE users SET ${fields.join(', ')} WHERE user_id = ?`, [...params, userId]);
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') throw new AppError('This email is already used by another account', 409);
    throw err;
  }
  return getProfile(userId, userId);
}

export async function setAvatar(userId, file) {
  const jpeg = await toAvatar(file.buffer);
  const [rows] = await pool.query('SELECT avatar_file_id FROM users WHERE user_id = ?', [userId]);

  let up;
  try {
    up = await uploadPublicImage(jpeg, { folder: AVATAR_FOLDER, fileName: `avatar_${userId}.jpg` });
  } catch (err) {
    console.error('Avatar upload failed:', err.message);
    throw new AppError('Could not store the picture. Please try again.', 502);
  }

  await pool.query('UPDATE users SET avatar_path = ?, avatar_file_id = ? WHERE user_id = ?',
    [up.filePath, up.fileId, userId]);

  // Remove the previous picture from ImageKit (best effort)
  if (rows[0]?.avatar_file_id) {
    deleteImage(rows[0].avatar_file_id).catch((e) => console.error('Could not delete the old picture:', e.message));
  }
  return getProfile(userId, userId);
}

// Search residents by name. An empty search returns the newest residents as suggestions.
export async function searchUsers(viewerId, search) {
  const q = String(search ?? '').trim();
  const params = [viewerId, viewerId, viewerId, viewerId, viewerId];
  if (q) params.push(`%${q}%`);
  const [rows] = await pool.query(
    `SELECT u.user_id, u.name, u.avatar_path, u.bio,
            EXISTS(SELECT 1 FROM follows x WHERE x.follower_id = ? AND x.following_id = u.user_id) AS is_following,
            EXISTS(SELECT 1 FROM follows x WHERE x.follower_id = u.user_id AND x.following_id = ?) AS follows_you
     FROM users u
     WHERE u.role = 'user' AND u.is_active = 1 AND u.user_id <> ? AND ${notBlockedSql('u.user_id')} ${q ? 'AND u.name LIKE ?' : ''}
     ORDER BY ${q ? 'u.name ASC' : 'u.created_at DESC'} LIMIT 30`,
    params
  );
  return { items: rows.map((r) => toUserRow(r, viewerId)) };
}
