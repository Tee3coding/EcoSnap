import app from './app.js';
import { env } from './config/env.js';
import { startReminders } from './jobs/reminders.job.js';

app.listen(env.port, () => {
  console.log(`API running on http://localhost:${env.port}`);
  startReminders();
});
