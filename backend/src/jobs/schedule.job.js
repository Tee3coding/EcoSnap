import cron from 'node-cron';
import { runScheduleMaintenance } from '../services/schedule.service.js';
import { purgeOldFeedback } from '../services/chat.service.js';

export function startScheduleJob() {
  if (process.env.SCHEDULE_JOB_ENABLED === 'false') {
    console.log('Booking maintenance is off (SCHEDULE_JOB_ENABLED=false).');
    return;
  }
  const run = () => {
    purgeOldFeedback().catch((err) => console.error('Chat feedback cleanup failed:', err.message));
    return runScheduleMaintenance()
      .then((n) => {
        if (n.missed || n.expired || n.reminded) {
          console.log(`Bookings: ${n.missed} missed, ${n.expired} expired, ${n.reminded} reminders sent.`);
        }
      })
      .catch((err) => console.error('Booking maintenance failed:', err.message));
  };
  cron.schedule('*/10 * * * *', run);
  run();
  console.log('Booking maintenance scheduled (every 10 minutes).');
}
