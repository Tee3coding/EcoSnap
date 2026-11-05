import crypto from 'node:crypto';
import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { getSettings } from './settings.service.js';
import { spendPoints } from './points.service.js';
import { notifyUser } from './notification.service.js';
import { publicUrl } from './storage.service.js';

// No 0, O, 1 or I, so codes are easy to read out
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

function makeVoucherCode() {
  const bytes = crypto.randomBytes(8);
  let s = '';
  for (const b of bytes) s += ALPHABET[b % ALPHABET.length];
  return `ECO-${s.slice(0, 4)}-${s.slice(4)}`;
}

export async function listRewards(userId) {
  const [[user]] = await pool.query('SELECT points_balance FROM users WHERE user_id = ?', [userId]);
  const [rows] = await pool.query(
    `SELECT reward_id, reward_name, description, image_path, point_cost, stock_quantity
     FROM rewards WHERE is_active = 1 ORDER BY point_cost ASC, reward_id ASC`
  );
  return {
    balance: user ? Number(user.points_balance) : 0,
    rewards: rows.map((r) => ({
      id: r.reward_id,
      name: r.reward_name,
      description: r.description,
      imageUrl: publicUrl(r.image_path, 600),
      pointCost: r.point_cost,
      stockQuantity: r.stock_quantity,
      inStock: r.stock_quantity > 0,
    })),
  };
}

export async function redeemReward(userId, rewardId) {
  const settings = await getSettings();
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    // Lock the reward so two residents cannot take the last one
    const [rewards] = await conn.query(
      'SELECT * FROM rewards WHERE reward_id = ? AND is_active = 1 FOR UPDATE',
      [rewardId]
    );
    const reward = rewards[0];
    if (!reward) throw new AppError('Reward not found', 404);
    if (reward.stock_quantity <= 0) throw new AppError('Sorry, this reward is out of stock', 409);

    // Create the redemption with a unique voucher code
    let redemptionId = null;
    let code = null;
    for (let attempt = 0; attempt < 5 && !redemptionId; attempt++) {
      code = makeVoucherCode();
      try {
        const [r] = await conn.query(
          `INSERT INTO redemptions (user_id, reward_id, points_spent, voucher_code, status, expires_at)
           VALUES (?, ?, ?, ?, 'issued', DATE_ADD(NOW(), INTERVAL ? DAY))`,
          [userId, rewardId, reward.point_cost, code, settings.voucherExpiryDays]
        );
        redemptionId = r.insertId;
      } catch (err) {
        if (err.code !== 'ER_DUP_ENTRY') throw err;
      }
    }
    if (!redemptionId) throw new AppError('Could not create a voucher code. Please try again.', 500);

    // Checks the balance, subtracts the points and writes the ledger row
    const newBalance = await spendPoints(conn, {
      userId,
      redemptionId,
      points: reward.point_cost,
      note: `Redeemed: ${reward.reward_name}`,
    });

    await conn.query('UPDATE rewards SET stock_quantity = stock_quantity - 1 WHERE reward_id = ?', [rewardId]);
    const [red] = await conn.query('SELECT expires_at FROM redemptions WHERE redemption_id = ?', [redemptionId]);

    await conn.commit();

    void notifyUser(userId, {
      type: 'redemption',
      title: 'Reward redeemed',
      body: `${reward.reward_name} is ready. Find your voucher under Rewards, then My vouchers.`,
      data: { screen: 'vouchers' },
    });

    return {
      id: redemptionId,
      rewardName: reward.reward_name,
      imageUrl: publicUrl(reward.image_path, 600),
      pointsSpent: reward.point_cost,
      voucherCode: code,
      expiresAt: red[0].expires_at,
      newBalance,
    };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
}
