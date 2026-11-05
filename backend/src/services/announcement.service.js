import { pool } from '../config/db.js';
import { notifyMany } from './notification.service.js';

// Sends one announcement to every active resident who has not switched announcements off.
// Returns how many residents were targeted (before their own preference is applied).
export async function sendAnnouncement(adminId, { title, body }) {
  const [users] = await pool.query("SELECT user_id FROM users WHERE role = 'user' AND is_active = 1");
  const ids = users.map((u) => u.user_id);

  await pool.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, 'send_announcement', 'announcement', NULL, ?)`,
    [adminId, JSON.stringify({ title, body, recipients: ids.length })]
  );
  await notifyMany(ids, { type: 'system', pref: 'announcements', title, body, data: { screen: 'home' } });
  return { recipients: ids.length };
}
