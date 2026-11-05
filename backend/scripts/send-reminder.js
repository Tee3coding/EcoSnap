import 'dotenv/config';
import { sendDailyReminder } from '../src/jobs/reminders.job.js';
import { pool } from '../src/config/db.js';

// Sends the daily motivational reminder right now (useful for a demo or a test).
// Usage: node scripts/send-reminder.js
const count = await sendDailyReminder();
console.log(`Reminder sent to ${count} residents.`);
await pool.end();
