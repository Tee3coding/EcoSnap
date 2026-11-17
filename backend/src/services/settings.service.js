import { pool } from '../config/db.js';
import { BOOKING } from '../config/constants.js';

// Reads the tunable rules from the app_settings table
export async function getSettings() {
  const [rows] = await pool.query('SELECT setting_key, setting_value FROM app_settings');
  const s = Object.fromEntries(rows.map((r) => [r.setting_key, r.setting_value]));
  return {
    confidenceThreshold: Number(s.confidence_threshold ?? 0.8),
    dailySubmissionCap: Number(s.daily_submission_cap ?? 10),
    // a clear photo at or above this confidence is approved without an administrator
    autoApproveConfidence: Number(s.auto_approve_threshold ?? BOOKING.AUTO_APPROVE_CONFIDENCE),
    maxQuantity: Number(s.max_quantity ?? 10),
    voucherExpiryDays: Number(s.voucher_expiry_days ?? 30),
    dailyPostCap: Number(s.daily_post_cap ?? 10),
    // typed questions to the chat assistant per resident per day (the quick options are not counted)
    dailyChatCap: Number(s.daily_chat_cap ?? 30),
  };
}
