import cron from 'node-cron';
import { pool } from '../config/db.js';
import { notifyMany } from '../services/notification.service.js';
import { pick } from '../utils/motivation.js';
import { randomMessage } from '../services/motivation.service.js';

// Sends one motivational notification to every active resident who has not submitted a photo today.
// Returns how many residents were notified.
export async function sendDailyReminder() {
  const [users] = await pool.query(
    `SELECT u.user_id FROM users u
     WHERE u.role = 'user' AND u.is_active = 1
       AND NOT EXISTS (SELECT 1 FROM submissions s
                       WHERE s.user_id = u.user_id AND DATE(s.submitted_at) = CURDATE())`
  );
  if (!users.length) return 0;

  const [tips] = await pool.query('SELECT tip_text FROM tips WHERE is_active = 1');
  const body = tips.length && Math.random() < 0.5 ? `Tip: ${pick(tips).tip_text}` : await randomMessage('daily');

  await notifyMany(users.map((u) => u.user_id), {
    type: 'tip',
    title: 'Time to recycle!',
    body,
    data: { screen: 'home' },
  });
  return users.length;
}

// Days before a voucher expires when the resident gets a reminder
export const EXPIRY_WARNING_DAYS = 3;

// Tells residents about unused vouchers that expire within EXPIRY_WARNING_DAYS (once per voucher).
// Returns how many vouchers were reminded about.
export async function sendVoucherExpiryReminders() {
  const [rows] = await pool.query(
    `SELECT d.redemption_id, d.user_id, d.voucher_code, d.expires_at, w.reward_name
     FROM redemptions d JOIN rewards w ON w.reward_id = d.reward_id
     JOIN users u ON u.user_id = d.user_id
     WHERE d.status = 'issued' AND d.expiry_reminded = 0 AND u.is_active = 1
       AND d.expires_at IS NOT NULL
       AND d.expires_at > NOW() AND d.expires_at <= DATE_ADD(NOW(), INTERVAL ? DAY)`,
    [EXPIRY_WARNING_DAYS]
  );
  for (const v of rows) {
    const date = new Date(v.expires_at).toISOString().slice(0, 10);
    await notifyMany([v.user_id], {
      type: 'system',
      pref: 'reminders',
      title: 'Voucher expires soon',
      body: `Your ${v.reward_name} voucher (${v.voucher_code}) expires on ${date}. Use it before then!`,
      data: { screen: 'vouchers' },
    });
    await pool.query('UPDATE redemptions SET expiry_reminded = 1 WHERE redemption_id = ?', [v.redemption_id]);
  }
  return rows.length;
}

// Runs every day at 10:00 server time. Set REMINDERS_ENABLED=false to turn it off,
// or REMINDER_CRON to change the time (for example "0 18 * * *" for 18:00).
export function startReminders() {
  if (process.env.REMINDERS_ENABLED === 'false') {
    console.log('Daily reminders are off (REMINDERS_ENABLED=false).');
    return;
  }
  const schedule = process.env.REMINDER_CRON || '0 10 * * *';
  if (!cron.validate(schedule)) {
    console.error(`Daily reminders not started: "${schedule}" is not a valid cron expression.`);
    return;
  }
  cron.schedule(schedule, () => {
    sendDailyReminder()
      .then((n) => console.log(`Daily reminder sent to ${n} residents.`))
      .catch((err) => console.error('Daily reminder failed:', err.message));
    sendVoucherExpiryReminders()
      .then((n) => console.log(`Voucher expiry reminders sent for ${n} vouchers.`))
      .catch((err) => console.error('Voucher expiry reminders failed:', err.message));
  });
  console.log(`Daily reminders scheduled (${schedule}).`);
}
