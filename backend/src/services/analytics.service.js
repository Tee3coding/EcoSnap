import { pool } from '../config/db.js';

const count = (result) => Number(result[0][0].n);

export async function getDashboardStats() {
  const results = await Promise.all([
    pool.query("SELECT COUNT(*) AS n FROM submissions WHERE status = 'pending_review'"),
    pool.query("SELECT COUNT(*) AS n FROM users WHERE role = 'user'"),
    pool.query('SELECT COUNT(*) AS n FROM submissions WHERE DATE(submitted_at) = CURDATE()'),
    pool.query('SELECT COUNT(*) AS n FROM submissions'),
    pool.query("SELECT COALESCE(SUM(amount), 0) AS n FROM point_transactions WHERE type = 'earn'"),
    pool.query(
      `SELECT c.category_name AS category, SUM(s.quantity) AS items
       FROM submissions s
       JOIN waste_categories c ON c.category_id = s.category_id
       WHERE s.status IN ('auto_approved', 'approved')
         AND s.submitted_at >= NOW() - INTERVAL 30 DAY
       GROUP BY c.category_name
       ORDER BY items DESC`
    ),
  ]);

  return {
    pendingReviews: count(results[0]),
    totalUsers: count(results[1]),
    submissionsToday: count(results[2]),
    totalSubmissions: count(results[3]),
    pointsIssued: count(results[4]),
    byCategory: results[5][0].map((r) => ({ category: r.category, items: Number(r.items) })),
  };
}