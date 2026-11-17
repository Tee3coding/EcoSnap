import cron from 'node-cron';
import { runScheduleMaintenance } from '../services/schedule.service.js';
import { purgeOldFeedback } from '../services/chat.service.js';

// Every 10 minutes: close bookings nobody came to, expire held points past their deadline, and remind
// residents about a booking that starts soon. Set SCHEDULE_JOB_ENABLED=false to turn it off.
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
