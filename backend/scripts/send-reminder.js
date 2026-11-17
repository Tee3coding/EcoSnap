import 'dotenv/config';
import { sendDailyReminder, sendVoucherExpiryReminders } from '../src/jobs/reminders.job.js';
import { pool } from '../src/config/db.js';

const count = await sendDailyReminder();
console.log(`Daily reminder sent to ${count} residents.`);
const vouchers = await sendVoucherExpiryReminders();
console.log(`Voucher expiry reminders sent for ${vouchers} vouchers.`);
await pool.end();
