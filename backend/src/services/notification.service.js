import { pool } from '../config/db.js';
import { messaging } from '../config/firebase.js';
import { randomMessage } from './motivation.service.js';

const MOTIVATED_TYPES = new Set(['points_earned', 'review_result', 'redemption']);

// Optional notifications a resident can switch off. Everything else (points, rejections,
// redemptions, warnings) is always sent.
const PREF_BY_TYPE = {
  tip: 'reminders',
  new_follower: 'community',
  new_post: 'community',
  post_comment: 'community',
  comment_reply: 'community',
};
export const PREF_KEYS = ['reminders', 'community', 'announcements'];

export const prettyCategory = (c) =>
  !c ? 'item' : c === 'ewaste' ? 'E-waste' : c.charAt(0).toUpperCase() + c.slice(1);

const DEAD_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

async function sendToTokens(tokens, title, body, data) {
  if (!messaging || !tokens.length) return;
  for (let i = 0; i < tokens.length; i += 500) {
    const chunk = tokens.slice(i, i + 500);
    const res = await messaging.sendEachForMulticast({
      tokens: chunk,
      notification: { title, body },
      data, // FCM requires every value to be a string
      android: { priority: 'high' },
    });
    // Forget tokens that no longer work (app uninstalled, data cleared)
    const dead = [];
    res.responses.forEach((r, j) => {
      if (!r.success && DEAD_TOKEN_CODES.has(r.error?.code)) dead.push(chunk[j]);
    });
    if (dead.length) await pool.query('DELETE FROM device_tokens WHERE fcm_token IN (?)', [dead]);
  }
}

// Saves the notification for each user (the in-app list) and sends one push batch.
// `related` ({ type: 'post' | 'user', id }) says what to open when it is tapped.
// It never throws, so a notification problem can never break the real action.
export async function notifyMany(userIds, { type, title, body, related = null, data = {}, pref = null }) {
  let ids = [...new Set(userIds)].filter(Boolean);
  if (!ids.length) return;

  // Leave out the people who switched this kind of notification off
  const prefKey = pref ?? PREF_BY_TYPE[type];
  if (prefKey && PREF_KEYS.includes(prefKey)) {
    try {
      const [off] = await pool.query(
        `SELECT user_id FROM user_notification_prefs WHERE user_id IN (?) AND \`${prefKey}\` = 0`, [ids]);
      const skip = new Set(off.map((r) => r.user_id));
      ids = ids.filter((id) => !skip.has(id));
    } catch (err) {
      console.error('Could not read notification preferences:', err.message);
    }
    if (!ids.length) return;
  }

  // What the app opens when this is tapped: a post or user, or a screen name (history, vouchers, ...)
  const target = related ?? (data.screen && data.screen !== 'post' ? { type: data.screen, id: null } : null);

  // Approvals, rejections and redemptions end with a short encouraging line
  const motivation = MOTIVATED_TYPES.has(type) ? await randomMessage(type) : null;
  const sentence = /[.!?]$/.test(body.trim()) ? body.trim() : `${body.trim()}.`; // keep the two sentences apart
  const fullBody = motivation ? `${sentence} ${motivation}` : body;

  try {
    const rows = ids.map((id) => [
      id, type, title.slice(0, 120), fullBody.slice(0, 500),
      target ? target.type : null, target ? target.id : null,
    ]);
    await pool.query(
      'INSERT INTO notifications (user_id, type, title, body, related_type, related_id) VALUES ?',
      [rows]
    );
  } catch (err) {
    console.error('Could not save notification:', err.message);
  }

  try {
    if (!messaging) return;
    const [devices] = await pool.query('SELECT fcm_token FROM device_tokens WHERE user_id IN (?)', [ids]);
    const payload = {
      type,
      ...(target ? { relatedType: target.type, relatedId: target.id ?? '' } : {}),
      ...data,
    };
    const strings = Object.fromEntries(Object.entries(payload).map(([k, v]) => [k, String(v)]));
    await sendToTokens(devices.map((d) => d.fcm_token), title, fullBody.slice(0, 500), strings);
  } catch (err) {
    console.error('Push failed:', err.message);
  }
}

export const notifyUser = (userId, payload) => notifyMany([userId], payload);

export async function listNotifications(userId, { page = 1, limit = 20 }) {
  const p = Math.max(1, Number.parseInt(page, 10) || 1);
  const l = Math.min(50, Math.max(1, Number.parseInt(limit, 10) || 20));
  const [rows] = await pool.query(
    `SELECT notification_id AS id, type, title, body, related_type, related_id, is_read, created_at
     FROM notifications WHERE user_id = ? ORDER BY notification_id DESC LIMIT ? OFFSET ?`,
    [userId, l, (p - 1) * l]
  );
  const [count] = await pool.query(
    'SELECT COUNT(*) AS n FROM notifications WHERE user_id = ? AND is_read = 0', [userId]);
  return {
    items: rows.map((r) => ({
      id: r.id, type: r.type, title: r.title, body: r.body,
      relatedType: r.related_type, relatedId: r.related_id,
      isRead: Boolean(r.is_read), createdAt: r.created_at,
    })),
    unreadCount: Number(count[0].n),
    page: p,
    limit: l,
  };
}

export async function markRead(userId, id) {
  await pool.query('UPDATE notifications SET is_read = 1 WHERE notification_id = ? AND user_id = ?', [id, userId]);
}

export async function markAllRead(userId) {
  await pool.query('UPDATE notifications SET is_read = 1 WHERE user_id = ? AND is_read = 0', [userId]);
}

// A device token belongs to one user. If another account logs in on the same phone, it moves.
export async function registerDevice(userId, token, platform) {
  await pool.query(
    `INSERT INTO device_tokens (user_id, fcm_token, platform) VALUES (?, ?, ?)
     ON DUPLICATE KEY UPDATE user_id = VALUES(user_id), platform = VALUES(platform), updated_at = NOW()`,
    [userId, token, platform]
  );
}

export async function removeDevice(userId, token) {
  await pool.query('DELETE FROM device_tokens WHERE fcm_token = ? AND user_id = ?', [token, userId]);
}

// ---------- Preferences ----------
export async function getPreferences(userId) {
  const [rows] = await pool.query(
    'SELECT reminders, community, announcements FROM user_notification_prefs WHERE user_id = ?', [userId]);
  const r = rows[0];
  return {
    reminders: r ? Boolean(r.reminders) : true,
    community: r ? Boolean(r.community) : true,
    announcements: r ? Boolean(r.announcements) : true,
  };
}

export async function updatePreferences(userId, changes) {
  const next = await getPreferences(userId);
  for (const key of PREF_KEYS) if (typeof changes[key] === 'boolean') next[key] = changes[key];
  await pool.query(
    `INSERT INTO user_notification_prefs (user_id, reminders, community, announcements) VALUES (?, ?, ?, ?)
     ON DUPLICATE KEY UPDATE reminders = VALUES(reminders), community = VALUES(community),
                             announcements = VALUES(announcements)`,
    [userId, next.reminders ? 1 : 0, next.community ? 1 : 0, next.announcements ? 1 : 0]
  );
  return next;
}
