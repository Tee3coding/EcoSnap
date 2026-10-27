import { pool } from '../config/db.js';

export async function getPoints(userId) {
  const [u] = await pool.query('SELECT points_balance FROM users WHERE user_id = ?', [userId]);
  const [tx] = await pool.query(
    `SELECT transaction_id AS id, type, amount, balance_after, note, created_at
     FROM point_transactions WHERE user_id = ? ORDER BY transaction_id DESC LIMIT 20`,
    [userId]
  );
  return {
    balance: u[0] ? Number(u[0].points_balance) : 0,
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
            s.item_description, s.submitted_at, s.reviewed_at,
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
    })),
    page: p,
    limit: l,
  };
}