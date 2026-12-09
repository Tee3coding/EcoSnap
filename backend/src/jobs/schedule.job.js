import cron from 'node-cron';
import { runScheduleMaintenance } from '../services/schedule.service.js';
import { purgeOldFeedback } from '../services/chat.service.js';
import { recoverStuckSubmissions } from '../services/submission.service.js';

export function startScheduleJob() {
  if (process.env.SCHEDULE_JOB_ENABLED === 'false') {
    console.log('Booking maintenance is off (SCHEDULE_JOB_ENABLED=false).');
    return;
  }
  const run = () => {
    purgeOldFeedback().catch((err) => console.error('Chat feedback cleanup failed:', err.message));
    recoverStuckSubmissions()
      .then((r) => {
        if (r.failed || r.toReview) console.log(`Stuck photos: ${r.toReview} sent to review, ${r.failed} marked failed.`);
      })
      .catch((err) => console.error('Stuck photo check failed:', err.message));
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
