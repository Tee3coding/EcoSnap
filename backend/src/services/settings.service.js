import { pool } from '../config/db.js';

// Reads the tunable rules from the app_settings table
export async function getSettings() {
  const [rows] = await pool.query('SELECT setting_key, setting_value FROM app_settings');
  const s = Object.fromEntries(rows.map((r) => [r.setting_key, r.setting_value]));
  return {
    confidenceThreshold: Number(s.confidence_threshold ?? 0.8),
    dailySubmissionCap: Number(s.daily_submission_cap ?? 10),
    maxQuantity: Number(s.max_quantity ?? 10),
    voucherExpiryDays: Number(s.voucher_expiry_days ?? 30),
    dailyPostCap: Number(s.daily_post_cap ?? 10),
  };
}
