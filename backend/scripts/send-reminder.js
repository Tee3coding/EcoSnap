import 'dotenv/config';
import { sendDailyReminder, sendVoucherExpiryReminders } from '../src/jobs/reminders.job.js';
import { pool } from '../src/config/db.js';

// Sends the daily motivational reminder and the voucher expiry reminders right now
// (useful for a demo or a test).
// Usage: node scripts/send-reminder.js
const count = await sendDailyReminder();
console.log(`Daily reminder sent to ${count} residents.`);
const vouchers = await sendVoucherExpiryReminders();
console.log(`Voucher expiry reminders sent for ${vouchers} vouchers.`);
await pool.end();
