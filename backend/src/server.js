import app from './app.js';
import { env } from './config/env.js';
import { runMigrations } from './config/migrate.js';
import { startReminders } from './jobs/reminders.job.js';
import { startScheduleJob } from './jobs/schedule.job.js';

await runMigrations();

app.listen(env.port, () => {
  console.log(`API running on http://localhost:${env.port}`);
  startReminders();
  startScheduleJob();
});
