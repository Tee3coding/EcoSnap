import { pool } from '../config/db.js';
import { publicUrl } from './storage.service.js';

export async function getPoints(userId) {
  const [u] = await pool.query('SELECT points_balance FROM users WHERE user_id = ?', [userId]);
  const [tx] = await pool.query(
    `SELECT transaction_id AS id, type, amount, balance_after, note, created_at
     FROM point_transactions WHERE user_id = ? ORDER BY transaction_id DESC LIMIT 20`,
    [userId]
  );
  const [[held]] = await pool.query(
    `SELECT COALESCE(SUM(points_held), 0) AS held FROM submissions WHERE user_id = ? AND status = 'auto_approved'`, [userId]);
  return {
    balance: u[0] ? Number(u[0].points_balance) : 0,
    held: Number(held.held), // points waiting for a branch to confirm a drop-off
    transactions: tx.map((t) => ({
      id: t.id, type: t.type, amount: t.amount, balanceAfter: t.balance_after,
      note: t.note, createdAt: t.created_at,
    })),
  };
}

export async function listSubmissions(userId, { page = 1, limit = 20 }) {
  const p = Math.max(1, Number.parseInt(page, 10) || 1);
  const l = Math.min(50, Math.max(1, Number.parseInt(limit, 10) || 20));
  const [rows] = await pool.query(
    `SELECT s.submission_id AS id, s.status, s.quantity, s.points_awarded, s.rejection_reason,
            s.item_description, s.submitted_at, s.reviewed_at, s.points_held,
            DATE_FORMAT(DATE_SUB(s.hold_expires_at, INTERVAL 1 DAY), '%Y-%m-%d') AS drop_off_by,
            (SELECT sc.schedule_id FROM schedules sc WHERE sc.submission_id = s.submission_id AND sc.status = 'scheduled' LIMIT 1) AS booking_id,
            (SELECT DATE_FORMAT(sc.slot_start, '%Y-%m-%d %H:%i') FROM schedules sc WHERE sc.submission_id = s.submission_id AND sc.status = 'scheduled' LIMIT 1) AS booking_at,
            ac.category_name AS ai_category, fc.category_name AS final_category
     FROM submissions s
     LEFT JOIN waste_categories ac ON ac.category_id = s.ai_category_id
     LEFT JOIN waste_categories fc ON fc.category_id = s.category_id
     WHERE s.user_id = ? ORDER BY s.submission_id DESC LIMIT ? OFFSET ?`,
    [userId, l, (p - 1) * l]
  );
  return {
    items: rows.map((r) => ({
      id: r.id, status: r.status, quantity: r.quantity, pointsAwarded: r.points_awarded,
      rejectionReason: r.rejection_reason, itemDescription: r.item_description,
      submittedAt: r.submitted_at, reviewedAt: r.reviewed_at,
      aiCategory: r.ai_category, finalCategory: r.final_category,
      pointsHeld: Number(r.points_held), dropOffBy: r.status === 'auto_approved' ? r.drop_off_by : null,
      bookingId: r.booking_id ?? null, bookingAt: r.booking_at ?? null,
    })),
    page: p,
    limit: l,
  };
}

export async function getImpact(userId) {
  const [[counts]] = await pool.query(
    `SELECT COUNT(*) AS total,
            COALESCE(SUM(status = 'pending_review'), 0) AS waiting,
            COALESCE(SUM(status = 'approved'), 0) AS approved,
            COALESCE(SUM(status = 'rejected'), 0) AS rejected,
            COALESCE(SUM(CASE WHEN status = 'approved' THEN quantity ELSE 0 END), 0) AS items,
            COALESCE(SUM(points_awarded), 0) AS points
     FROM submissions WHERE user_id = ?`,
    [userId]
  );
  const [cats] = await pool.query(
    `SELECT c.category_name AS category, SUM(s.quantity) AS items
     FROM submissions s
     JOIN waste_categories c ON c.category_id = s.category_id
     WHERE s.user_id = ? AND s.status = 'approved'
     GROUP BY c.category_name ORDER BY items DESC`,
    [userId]
  );
  return {
    totalSubmissions: Number(counts.total),
    waiting: Number(counts.waiting),
    approved: Number(counts.approved),
    rejected: Number(counts.rejected),
    itemsRecycled: Number(counts.items),
    pointsEarned: Number(counts.points),
    byCategory: cats.map((c) => ({ category: c.category, items: Number(c.items) })),
  };
}

export async function listRedemptions(userId) {
  const [rows] = await pool.query(
    `SELECT r.redemption_id AS id, w.reward_name, w.image_path, r.points_spent, r.voucher_code, r.status,
            r.redeemed_at, r.expires_at,
            (r.status = 'issued' AND r.expires_at IS NOT NULL AND r.expires_at < NOW()) AS is_expired
     FROM redemptions r JOIN rewards w ON w.reward_id = r.reward_id
     WHERE r.user_id = ? ORDER BY r.redemption_id DESC LIMIT 100`,
    [userId]
  );
  return {
    items: rows.map((r) => ({
      id: r.id,
      rewardName: r.reward_name,
      imageUrl: publicUrl(r.image_path, 400),
      pointsSpent: r.points_spent,
      voucherCode: r.voucher_code,
      status: r.is_expired ? 'expired' : r.status,
      redeemedAt: r.redeemed_at,
      expiresAt: r.expires_at,
    })),
  };
}
