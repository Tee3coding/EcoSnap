import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { toJpeg } from '../utils/imageProcessor.js';
import { COMMUNITY_FOLDER } from '../config/constants.js';
import { getSettings } from './settings.service.js';
import { uploadPublicImage, publicUrl, deleteImage } from './storage.service.js';
import { notifyUser, notifyMany } from './notification.service.js';
import { notBlockedSql, blockedIds, isBlockedBetween, likedSet } from './social.service.js';

const clamp = (n, min, max) => Math.min(max, Math.max(min, n));

const snippet = (text, n = 80) => {
  const t = String(text).replace(/\s+/g, ' ').trim();
  return t.length > n ? `${t.slice(0, n - 3)}...` : t;
};

const logFailure = (what) => (err) => console.error(`${what}:`, err.message);

// ---------------------------------------------------------------- posts
const POST_SQL = `
  SELECT p.post_id, p.user_id, p.content, p.image_path, p.status, p.created_at, p.edited_at, u.name, u.avatar_path,
         (SELECT COUNT(*) FROM comments c
            LEFT JOIN comments tp ON tp.comment_id = c.parent_id
          WHERE c.post_id = p.post_id AND c.status = 'visible'
            AND (c.parent_id IS NULL OR tp.status = 'visible')) AS comment_count,
         (SELECT COUNT(*) FROM post_likes pl WHERE pl.post_id = p.post_id) AS like_count
  FROM posts p JOIN users u ON u.user_id = p.user_id`;

const postDto = (r, viewerId) => ({
  id: r.post_id,
  content: r.content,
  imageUrl: publicUrl(r.image_path, 900),
  createdAt: r.created_at,
  editedAt: r.edited_at ?? null,
  commentCount: Number(r.comment_count ?? 0),
  likeCount: Number(r.like_count ?? 0),
  likedByMe: false, // filled in by withLikes
  isOwn: r.user_id === viewerId,
  author: { id: r.user_id, name: r.name, avatarUrl: publicUrl(r.avatar_path, 96) },
});

// Marks which of these posts the viewer has liked
async function withLikes(viewerId, posts) {
  const liked = await likedSet('post_likes', 'post_id', viewerId, posts.map((p) => p.id));
  for (const p of posts) p.likedByMe = liked.has(p.id);
  return posts;
}

async function page(viewerId, { where, params, before, limit }) {
  const l = clamp(Number.parseInt(limit, 10) || 15, 1, 30);
  const b = Number.parseInt(before, 10);
  const clauses = ["p.status = 'visible'", 'u.is_active = 1', notBlockedSql('p.user_id'), ...where];
  const values = [viewerId, viewerId, ...params];
  if (b > 0) {
    clauses.push('p.post_id < ?');
    values.push(b);
  }
  const [rows] = await pool.query(
    `${POST_SQL} WHERE ${clauses.join(' AND ')} ORDER BY p.post_id DESC LIMIT ?`,
    [...values, l + 1]
  );
  const items = await withLikes(viewerId, rows.slice(0, l).map((r) => postDto(r, viewerId)));
  return { items, hasMore: rows.length > l, nextBefore: items.length ? items[items.length - 1].id : null };
}

// search: words or a #hashtag to look for in the post text
export function listFeed(viewerId, { filter = 'all', before, limit, search }) {
  if (!['all', 'following'].includes(filter)) throw new AppError('filter must be all or following', 400);
  const where = [];
  const params = [];
  if (filter === 'following') {
    where.push('p.user_id IN (SELECT following_id FROM follows WHERE follower_id = ?)'); // only people you follow, not your own posts
    params.push(viewerId);
  }
  const term = String(search ?? '').trim().slice(0, 60);
  if (term) {
    where.push('p.content LIKE ?');
    params.push(`%${term.replace(/[\\%_]/g, '\\$&')}%`); // escape LIKE wildcards in what the user typed
  }
  return page(viewerId, { where, params, before, limit });
}

export function listUserPosts(viewerId, userId, { before, limit }) {
  return page(viewerId, { where: ['p.user_id = ?'], params: [userId], before, limit });
}

export async function getPost(viewerId, postId) {
  const [rows] = await pool.query(
    `${POST_SQL} WHERE p.post_id = ? AND p.status = 'visible' AND u.is_active = 1`, [postId]);
  if (!rows.length) throw new AppError('This post is no longer available', 404);
  if (rows[0].user_id !== viewerId && (await isBlockedBetween(viewerId, rows[0].user_id))) {
    throw new AppError('This post is no longer available', 404);
  }
  return (await withLikes(viewerId, [postDto(rows[0], viewerId)]))[0];
}

export async function createPost(userId, file, rawContent) {
  const content = String(rawContent ?? '').trim();
  if (!content && !file) throw new AppError('Write something or add a photo', 400);
  if (content.length > 1000) throw new AppError('A post can be at most 1000 characters', 400);

  const settings = await getSettings();
  const [cap] = await pool.query(
    'SELECT COUNT(*) AS n FROM posts WHERE user_id = ? AND DATE(created_at) = CURDATE()', [userId]);
  if (Number(cap[0].n) >= settings.dailyPostCap) {
    throw new AppError(`You can post up to ${settings.dailyPostCap} times a day`, 429);
  }

  const jpeg = file ? await toJpeg(file.buffer) : null; // validate the image before saving anything

  const [ins] = await pool.query('INSERT INTO posts (user_id, content) VALUES (?, ?)', [userId, content || null]);
  const postId = ins.insertId;

  if (jpeg) {
    try {
      const up = await uploadPublicImage(jpeg, { folder: COMMUNITY_FOLDER, fileName: `post_${postId}.jpg` });
      await pool.query('UPDATE posts SET image_path = ?, image_file_id = ? WHERE post_id = ?',
        [up.filePath, up.fileId, postId]);
    } catch (err) {
      console.error('Post image upload failed:', err.message);
      await pool.query('DELETE FROM posts WHERE post_id = ?', [postId]);
      throw new AppError('Could not store the photo. Please try again.', 502);
    }
  }

  // Tell the people who follow the author (at most 500 per post)
  const [followers] = await pool.query('SELECT follower_id FROM follows WHERE following_id = ? LIMIT 500', [userId]);
  if (followers.length) {
    const [[me]] = await pool.query('SELECT name FROM users WHERE user_id = ?', [userId]);
    void notifyMany(followers.map((f) => f.follower_id), {
      type: 'new_post',
      title: 'New post',
      body: `${me.name} shared a new post${content ? `: ${snippet(content)}` : ''}`,
      related: { type: 'post', id: postId },
      data: { screen: 'post', postId },
    });
  }
  return getPost(userId, postId);
}

// Only the author can edit, and only while the post is visible. The text can change; the photo stays.
// The text can change, and the photo can be replaced (`file`) or removed (`removeImage`).
// A replaced or removed photo is also deleted from ImageKit.
export async function editPost(userId, postId, { content: rawContent, file, removeImage } = {}) {
  const [rows] = await pool.query(
    'SELECT user_id, content, image_path, image_file_id, status FROM posts WHERE post_id = ?', [postId]);
  if (!rows.length || rows[0].status !== 'visible') throw new AppError('This post is no longer available', 404);
  const post = rows[0];
  if (post.user_id !== userId) throw new AppError('You can only edit your own posts', 403);

  const content = rawContent === undefined ? (post.content ?? '') : String(rawContent).trim();
  if (content.length > 1000) throw new AppError('A post can be at most 1000 characters', 400);

  const hasImageAfter = file ? true : removeImage ? false : Boolean(post.image_path);
  if (!content && !hasImageAfter) throw new AppError('A post needs some text or a photo', 400);

  const jpeg = file ? await toJpeg(file.buffer) : null; // validate before changing anything
  const textChanged = content !== (post.content ?? '');
  const imageChanged = Boolean(file) || (removeImage && Boolean(post.image_path));
  if (!textChanged && !imageChanged) return getPost(userId, postId);

  let up = null;
  if (jpeg) {
    try {
      up = await uploadPublicImage(jpeg, { folder: COMMUNITY_FOLDER, fileName: `post_${postId}.jpg` });
    } catch (err) {
      console.error('Post image upload failed:', err.message);
      throw new AppError('Could not store the photo. Please try again.', 502);
    }
  }

  const fields = ['content = ?', 'edited_at = NOW()'];
  const params = [content || null];
  if (up) {
    fields.push('image_path = ?', 'image_file_id = ?');
    params.push(up.filePath, up.fileId);
  } else if (removeImage) {
    fields.push('image_path = NULL', 'image_file_id = NULL');
  }
  try {
    await pool.query(`UPDATE posts SET ${fields.join(', ')} WHERE post_id = ?`, [...params, postId]);
  } catch (err) {
    if (up) deleteImage(up.fileId).catch(logFailure('Could not clean up the new post image'));
    throw err;
  }

  // The old file is no longer used, so remove it from ImageKit
  if (imageChanged && post.image_file_id) {
    deleteImage(post.image_file_id).catch(logFailure('Could not delete the old post image'));
  }
  return getPost(userId, postId);
}

export async function deletePost(userId, postId) {
  const [rows] = await pool.query('SELECT user_id, image_file_id FROM posts WHERE post_id = ?', [postId]);
  if (!rows.length) throw new AppError('Post not found', 404);
  if (rows[0].user_id !== userId) throw new AppError('You can only delete your own posts', 403);
  await pool.query('DELETE FROM posts WHERE post_id = ?', [postId]); // comments are removed with it
  if (rows[0].image_file_id) {
    deleteImage(rows[0].image_file_id).catch(logFailure('Could not delete the post image'));
  }
  return { id: postId };
}

// ------------------------------------------------------------- comments
const commentDto = (r, viewerId, postOwnerId) => ({
  id: r.comment_id,
  content: r.content,
  createdAt: r.created_at,
  editedAt: r.edited_at ?? null,
  likeCount: Number(r.like_count ?? 0),
  likedByMe: false,
  replyToName: r.reply_to_name ?? null,
  isOwn: r.user_id === viewerId,
  canDelete: r.user_id === viewerId || postOwnerId === viewerId,
  author: { id: r.user_id, name: r.name, avatarUrl: publicUrl(r.avatar_path, 96) },
});

const COMMENT_SQL = `
  SELECT c.comment_id, c.post_id, c.parent_id, c.user_id, c.content, c.created_at, c.edited_at,
         u.name, u.avatar_path, ru.name AS reply_to_name,
         (SELECT COUNT(*) FROM comment_likes cl WHERE cl.comment_id = c.comment_id) AS like_count
  FROM comments c
  JOIN users u ON u.user_id = c.user_id
  LEFT JOIN users ru ON ru.user_id = c.reply_to_user_id`;

export async function listComments(viewerId, postId) {
  const [posts] = await pool.query("SELECT user_id FROM posts WHERE post_id = ? AND status = 'visible'", [postId]);
  if (!posts.length) throw new AppError('This post is no longer available', 404);
  const ownerId = posts[0].user_id;

  let [top] = await pool.query(
    `${COMMENT_SQL} WHERE c.post_id = ? AND c.parent_id IS NULL AND c.status = 'visible' ORDER BY c.comment_id ASC LIMIT 200`, [postId]);
  let [replies] = await pool.query(
    `${COMMENT_SQL} WHERE c.post_id = ? AND c.parent_id IS NOT NULL AND c.status = 'visible' ORDER BY c.comment_id ASC`, [postId]);

  // Comments by people the viewer blocked (or who blocked the viewer) are left out
  const blocked = await blockedIds(viewerId);
  const likes = await likedSet('comment_likes', 'comment_id', viewerId, [...top, ...replies].map((r) => r.comment_id));
  const mark = (r) => ({ ...commentDto(r, viewerId, ownerId), likedByMe: likes.has(r.comment_id) });
  top = top.filter((r) => !blocked.has(r.user_id));
  replies = replies.filter((r) => !blocked.has(r.user_id));

  // Replies under a hidden comment are hidden with it, so they are neither shown nor counted
  const visibleTop = new Set(top.map((r) => r.comment_id));
  const byParent = new Map();
  let shownReplies = 0;
  for (const r of replies) {
    if (!visibleTop.has(r.parent_id)) continue;
    if (!byParent.has(r.parent_id)) byParent.set(r.parent_id, []);
    byParent.get(r.parent_id).push(mark(r));
    shownReplies += 1;
  }
  return {
    total: top.length + shownReplies,
    comments: top.map((r) => ({ ...mark(r), replies: byParent.get(r.comment_id) ?? [] })),
  };
}

export async function addComment(userId, postId, { content, parentId }) {
  const [posts] = await pool.query("SELECT user_id FROM posts WHERE post_id = ? AND status = 'visible'", [postId]);
  if (!posts.length) throw new AppError('This post is no longer available', 404);
  const ownerId = posts[0].user_id;
  if (ownerId !== userId && (await isBlockedBetween(userId, ownerId))) {
    throw new AppError('You cannot comment on this post', 403);
  }

  // A reply always belongs to the top-level comment of its thread
  let threadId = null;
  let replyToUserId = null;
  if (parentId) {
    const [parents] = await pool.query(
      "SELECT comment_id, parent_id, user_id FROM comments WHERE comment_id = ? AND post_id = ? AND status = 'visible'", [parentId, postId]);
    if (!parents.length) throw new AppError('The comment you are replying to no longer exists', 404);
    threadId = parents[0].parent_id ?? parents[0].comment_id;
    replyToUserId = parents[0].user_id;
  }

  const [ins] = await pool.query(
    'INSERT INTO comments (post_id, user_id, parent_id, reply_to_user_id, content) VALUES (?, ?, ?, ?, ?)',
    [postId, userId, threadId, replyToUserId, content]
  );

  // Notify the person replied to, and the post owner (each at most once, never the author)
  const [[me]] = await pool.query('SELECT name FROM users WHERE user_id = ?', [userId]);
  const notified = new Set([userId]);
  const related = { type: 'post', id: postId };
  const data = { screen: 'post', postId };

  if (replyToUserId && !notified.has(replyToUserId)) {
    notified.add(replyToUserId);
    void notifyUser(replyToUserId, {
      type: 'comment_reply',
      title: 'New reply',
      body: `${me.name} replied to your comment: "${snippet(content)}"`,
      related, data,
    });
  }
  if (!notified.has(ownerId)) {
    notified.add(ownerId);
    void notifyUser(ownerId, {
      type: 'post_comment',
      title: 'New comment',
      body: `${me.name} commented on your post: "${snippet(content)}"`,
      related, data,
    });
  }

  const [rows] = await pool.query(`${COMMENT_SQL} WHERE c.comment_id = ?`, [ins.insertId]);
  return commentDto(rows[0], userId, ownerId);
}

// Only the author can edit a comment, and only while it is visible
export async function editComment(userId, commentId, content) {
  const [rows] = await pool.query(
    `SELECT c.user_id, c.content, c.status, p.user_id AS owner_id, p.status AS post_status
     FROM comments c JOIN posts p ON p.post_id = c.post_id WHERE c.comment_id = ?`, [commentId]);
  if (!rows.length || rows[0].status !== 'visible' || rows[0].post_status !== 'visible') {
    throw new AppError('Comment not found', 404);
  }
  if (rows[0].user_id !== userId) throw new AppError('You can only edit your own comments', 403);

  if (content !== rows[0].content) {
    await pool.query('UPDATE comments SET content = ?, edited_at = NOW() WHERE comment_id = ?', [content, commentId]);
  }
  const [out] = await pool.query(`${COMMENT_SQL} WHERE c.comment_id = ?`, [commentId]);
  return commentDto(out[0], userId, rows[0].owner_id);
}

// The author of a comment, or the owner of the post, can delete it (replies go with it)
export async function deleteComment(userId, commentId) {
  const [rows] = await pool.query(
    `SELECT c.user_id, p.user_id AS owner_id
     FROM comments c JOIN posts p ON p.post_id = c.post_id WHERE c.comment_id = ?`, [commentId]);
  if (!rows.length) throw new AppError('Comment not found', 404);
  if (rows[0].user_id !== userId && rows[0].owner_id !== userId) {
    throw new AppError('You cannot delete this comment', 403);
  }
  await pool.query('DELETE FROM comments WHERE comment_id = ?', [commentId]);
  return { id: commentId };
}

// ----------------------------------------------------------- moderation
export async function adminListPosts({ status = 'all', page: pageParam = 1, limit = 20 }) {
  if (!['all', 'visible', 'hidden'].includes(status)) throw new AppError('Invalid status filter', 400);
  const p = Math.max(1, Number.parseInt(pageParam, 10) || 1);
  const l = clamp(Number.parseInt(limit, 10) || 20, 1, 50);
  const where = status === 'all' ? '' : 'WHERE p.status = ?';
  const params = status === 'all' ? [] : [status];

  const [rows] = await pool.query(
    `SELECT p.post_id, p.user_id, p.content, p.image_path, p.status, p.hidden_reason, p.created_at,
            u.name, u.email, u.avatar_path, (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.post_id) AS comment_count,
            (SELECT COUNT(*) FROM reports rp WHERE rp.target_type = 'post' AND rp.target_id = p.post_id) AS report_count
     FROM posts p JOIN users u ON u.user_id = p.user_id
     ${where} ORDER BY p.post_id DESC LIMIT ? OFFSET ?`,
    [...params, l, (p - 1) * l]
  );
  const [count] = await pool.query(`SELECT COUNT(*) AS n FROM posts p ${where}`, params);
  return {
    items: rows.map((r) => ({
      id: r.post_id,
      content: r.content,
      imageUrl: publicUrl(r.image_path, 600),
      status: r.status,
      hiddenReason: r.hidden_reason,
      createdAt: r.created_at,
      commentCount: Number(r.comment_count),
      reportCount: Number(r.report_count ?? 0),
      author: { id: r.user_id, name: r.name, email: r.email, avatarUrl: publicUrl(r.avatar_path, 96) },
    })),
    page: p, limit: l, total: Number(count[0].n),
  };
}

export async function adminSetPostHidden(adminId, postId, hidden, reason) {
  const [rows] = await pool.query('SELECT user_id, status FROM posts WHERE post_id = ?', [postId]);
  if (!rows.length) throw new AppError('Post not found', 404);
  const status = hidden ? 'hidden' : 'visible';
  if (rows[0].status === status) throw new AppError(`This post is already ${status}`, 409);

  await pool.query('UPDATE posts SET status = ?, hidden_reason = ? WHERE post_id = ?',
    [status, hidden ? reason : null, postId]);
  await pool.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, ?, 'post', ?, ?)`,
    [adminId, hidden ? 'hide_post' : 'unhide_post', postId, JSON.stringify({ reason: reason ?? null })]
  );
  if (hidden) {
    void notifyUser(rows[0].user_id, {
      type: 'system',
      title: 'Post hidden',
      body: `An administrator hid your post: ${reason}`,
      data: { screen: 'community' },
    });
  }
  return { id: postId, status };
}

// ------------------------------------------------- comment moderation (admin)
// Every comment on a post, hidden ones included, oldest first
export async function adminListComments(postId) {
  const [posts] = await pool.query(
    `SELECT p.post_id, p.content, p.status, u.user_id, u.name, u.email
     FROM posts p JOIN users u ON u.user_id = p.user_id WHERE p.post_id = ?`, [postId]);
  if (!posts.length) throw new AppError('Post not found', 404);

  const [rows] = await pool.query(
    `SELECT c.comment_id, c.parent_id, c.content, c.status, c.hidden_reason, c.created_at,
            u.user_id, u.name, u.email, u.avatar_path, u.is_active, ru.name AS reply_to_name
     FROM comments c
     JOIN users u ON u.user_id = c.user_id
     LEFT JOIN users ru ON ru.user_id = c.reply_to_user_id
     WHERE c.post_id = ? ORDER BY c.comment_id ASC`, [postId]);

  const p = posts[0];
  return {
    post: {
      id: p.post_id, content: p.content, status: p.status,
      author: { id: p.user_id, name: p.name, email: p.email },
    },
    comments: rows.map((r) => ({
      id: r.comment_id,
      parentId: r.parent_id,
      content: r.content,
      status: r.status,
      hiddenReason: r.hidden_reason,
      createdAt: r.created_at,
      replyToName: r.reply_to_name ?? null,
      author: {
        id: r.user_id, name: r.name, email: r.email,
        avatarUrl: publicUrl(r.avatar_path, 96), isActive: Boolean(r.is_active),
      },
    })),
  };
}

const auditComment = (adminId, action, commentId, details) =>
  pool.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, ?, 'comment', ?, ?)`,
    [adminId, action, commentId, JSON.stringify(details)]
  );

export async function adminSetCommentHidden(adminId, commentId, hidden, reason) {
  const [rows] = await pool.query('SELECT user_id, status FROM comments WHERE comment_id = ?', [commentId]);
  if (!rows.length) throw new AppError('Comment not found', 404);
  const status = hidden ? 'hidden' : 'visible';
  if (rows[0].status === status) throw new AppError(`This comment is already ${status}`, 409);

  await pool.query('UPDATE comments SET status = ?, hidden_reason = ? WHERE comment_id = ?',
    [status, hidden ? reason : null, commentId]);
  await auditComment(adminId, hidden ? 'hide_comment' : 'unhide_comment', commentId, { reason: reason ?? null });
  if (hidden) {
    void notifyUser(rows[0].user_id, {
      type: 'system',
      title: 'Comment hidden',
      body: `An administrator hid your comment: ${reason}`,
      data: { screen: 'community' },
    });
  }
  return { id: commentId, status };
}

// Deletes a comment for good (its replies go with it) and tells the author why
export async function adminDeleteComment(adminId, commentId, reason) {
  const [rows] = await pool.query('SELECT user_id, content FROM comments WHERE comment_id = ?', [commentId]);
  if (!rows.length) throw new AppError('Comment not found', 404);

  await pool.query('DELETE FROM comments WHERE comment_id = ?', [commentId]);
  await auditComment(adminId, 'delete_comment', commentId, { reason, content: snippet(rows[0].content, 200) });
  void notifyUser(rows[0].user_id, {
    type: 'system',
    title: 'Comment removed',
    body: `An administrator removed your comment: ${reason}`,
    data: { screen: 'community' },
  });
  return { id: commentId };
}

// ---------------------------------------------------------------- trending hashtags
// The most used #hashtags in visible posts from the last 30 days (counted from the post text)
export async function trendingHashtags(limit = 8) {
  const [rows] = await pool.query(
    `SELECT content FROM posts
     WHERE status = 'visible' AND content IS NOT NULL AND content LIKE '%#%'
       AND created_at > (NOW() - INTERVAL 30 DAY)
     ORDER BY post_id DESC LIMIT 500`);
  const counts = new Map();
  for (const r of rows) {
    // one count per post, even if the tag is repeated
    for (const tag of new Set(String(r.content).toLowerCase().match(/#[\p{L}\p{N}_]+/gu) ?? [])) {
      counts.set(tag, (counts.get(tag) ?? 0) + 1);
    }
  }
  return [...counts.entries()]
    .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))
    .slice(0, clamp(Number(limit) || 8, 1, 20))
    .map(([tag, posts]) => ({ tag, posts }));
}
