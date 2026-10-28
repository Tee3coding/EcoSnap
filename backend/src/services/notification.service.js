import { pool } from '../config/db.js';
import { messaging } from '../config/firebase.js';

export const prettyCategory = (c) =>
  !c ? 'item' : c === 'ewaste' ? 'E-waste' : c.charAt(0).toUpperCase() + c.slice(1);

const DEAD_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

async function sendPush(userId, title, body, data) {
  if (!messaging) return;
  const [rows] = await pool.query('SELECT fcm_token FROM device_tokens WHERE user_id = ?', [userId]);
  const tokens = rows.map((r) => r.fcm_token);
  if (!tokens.length) return;

  const res = await messaging.sendEachForMulticast({
    tokens,
    notification: { title, body },
    data, // FCM requires every value to be a string
    android: { priority: 'high' },
  });

  // Forget tokens that no longer work (app uninstalled, data cleared)
  const dead = [];
  res.responses.forEach((r, i) => {
    if (!r.success && DEAD_TOKEN_CODES.has(r.error?.code)) dead.push(tokens[i]);
  });
  if (dead.length) await pool.query('DELETE FROM device_tokens WHERE fcm_token IN (?)', [dead]);
}

// Saves the notification for the in-app list and sends a push.
// It never throws, so a notification problem can never break the real action.
export async function notifyUser(userId, { type, title, body, data = {} }) {
  try {
    await pool.query(
      'INSERT INTO notifications (user_id, type, title, body) VALUES (?, ?, ?, ?)',
      [userId, type, title.slice(0, 120), body.slice(0, 500)]
    );
  } catch (err) {
    console.error('Could not save notification:', err.message);
  }
  try {
    const strings = Object.fromEntries(Object.entries({ type, ...data }).map(([k, v]) => [k, String(v)]));
    await sendPush(userId, title, body, strings);
  } catch (err) {
    console.error('Push failed:', err.message);
  }
}

export async function listNotifications(userId, { page = 1, limit = 20 }) {
  const p = Math.max(1, Number.parseInt(page, 10) || 1);
  const l = Math.min(50, Math.max(1, Number.parseInt(limit, 10) || 20));
  const [rows] = await pool.query(
    `SELECT notification_id AS id, type, title, body, is_read, created_at
     FROM notifications WHERE user_id = ? ORDER BY notification_id DESC LIMIT ? OFFSET ?`,
    [userId, l, (p - 1) * l]
  );
  const [count] = await pool.query(
    'SELECT COUNT(*) AS n FROM notifications WHERE user_id = ? AND is_read = 0', [userId]);
  return {
    items: rows.map((r) => ({
      id: r.id, type: r.type, title: r.title, body: r.body,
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