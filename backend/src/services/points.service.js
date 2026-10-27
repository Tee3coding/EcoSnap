import { AppError } from '../utils/error.js';

export const calculatePoints = (pointsPerUnit, quantity) => pointsPerUnit * quantity;

// Must be called with a connection that is inside a transaction.
// Updates the balance and writes the ledger row, and returns the new balance.
export async function awardPoints(conn, { userId, submissionId, points, adminId, note }) {
  const [rows] = await conn.query(
    'SELECT points_balance FROM users WHERE user_id = ? FOR UPDATE',
    [userId]
  );
  if (!rows.length) throw new AppError('Resident not found', 404);

  const newBalance = Number(rows[0].points_balance) + points;
  await conn.query('UPDATE users SET points_balance = ? WHERE user_id = ?', [newBalance, userId]);
  await conn.query(
    `INSERT INTO point_transactions (user_id, submission_id, type, amount, balance_after, note, created_by)
     VALUES (?, ?, 'earn', ?, ?, ?, ?)`,
    [userId, submissionId, points, newBalance, note, adminId]
  );
  return newBalance;
}

// Must be called with a connection that is inside a transaction.
// Checks the balance, subtracts the points, and writes the ledger row.
export async function spendPoints(conn, { userId, redemptionId, points, note }) {
  const [rows] = await conn.query(
    'SELECT points_balance FROM users WHERE user_id = ? FOR UPDATE',
    [userId]
  );
  if (!rows.length) throw new AppError('Resident not found', 404);

  const balance = Number(rows[0].points_balance);
  if (balance < points) {
    throw new AppError(`Not enough points. You need ${points - balance} more.`, 400);
  }

  const newBalance = balance - points;
  await conn.query('UPDATE users SET points_balance = ? WHERE user_id = ?', [newBalance, userId]);
  await conn.query(
    `INSERT INTO point_transactions (user_id, redemption_id, type, amount, balance_after, note)
     VALUES (?, ?, 'redeem', ?, ?, ?)`,
    [userId, redemptionId, -points, newBalance, note]
  );
  return newBalance;
}