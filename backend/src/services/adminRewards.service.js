import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { toJpeg } from '../utils/imageProcessor.js';
import { uploadPublicImage, publicUrl, deleteImage } from './storage.service.js';

const REWARD_FOLDER = '/ecosnap/rewards';

const REWARD_SQL = `
  SELECT r.*, (SELECT COUNT(*) FROM redemptions d WHERE d.reward_id = r.reward_id) AS redeemed
  FROM rewards r`;

const toDto = (r) => ({
  id: r.reward_id,
  name: r.reward_name,
  description: r.description,
  pointCost: r.point_cost,
  stockQuantity: r.stock_quantity,
  isActive: Boolean(r.is_active),
  redeemed: Number(r.redeemed ?? 0),
  imageUrl: publicUrl(r.image_path, 400),
});

const audit = (actorId, action, targetType, targetId, details) =>
  pool.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, ?, ?, ?, ?)`,
    [actorId, action, targetType, targetId, JSON.stringify(details)]
  );

async function getReward(id) {
  const [rows] = await pool.query(`${REWARD_SQL} WHERE r.reward_id = ?`, [id]);
  if (!rows.length) throw new AppError('Reward not found', 404);
  return toDto(rows[0]);
}

export async function listAllRewards() {
  const [rows] = await pool.query(`${REWARD_SQL} ORDER BY r.is_active DESC, r.point_cost ASC, r.reward_id ASC`);
  return rows.map(toDto);
}

export async function createReward(adminId, { name, description, pointCost, stockQuantity }) {
  const [r] = await pool.query(
    'INSERT INTO rewards (reward_name, description, point_cost, stock_quantity) VALUES (?, ?, ?, ?)',
    [name, description || null, pointCost, stockQuantity]
  );
  await audit(adminId, 'create_reward', 'reward', r.insertId, { name, pointCost, stockQuantity });
  return getReward(r.insertId);
}

export async function updateReward(adminId, id, changes) {
  await getReward(id); // 404 if it does not exist

  const fields = [];
  const params = [];
  if (changes.name !== undefined) { fields.push('reward_name = ?'); params.push(changes.name); }
  if (changes.description !== undefined) { fields.push('description = ?'); params.push(changes.description || null); }
  if (changes.pointCost !== undefined) { fields.push('point_cost = ?'); params.push(changes.pointCost); }
  if (changes.stockQuantity !== undefined) { fields.push('stock_quantity = ?'); params.push(changes.stockQuantity); }
  if (changes.isActive !== undefined) { fields.push('is_active = ?'); params.push(changes.isActive ? 1 : 0); }
  if (!fields.length) throw new AppError('Nothing to update', 400);

  await pool.query(`UPDATE rewards SET ${fields.join(', ')} WHERE reward_id = ?`, [...params, id]);
  await audit(adminId, 'update_reward', 'reward', id, changes);
  return getReward(id);
}

// Sets or replaces the reward's picture (a public ImageKit file)
export async function setRewardImage(adminId, id, file) {
  const [rows] = await pool.query('SELECT image_file_id FROM rewards WHERE reward_id = ?', [id]);
  if (!rows.length) throw new AppError('Reward not found', 404);

  const jpeg = await toJpeg(file.buffer);
  let up;
  try {
    up = await uploadPublicImage(jpeg, { folder: REWARD_FOLDER, fileName: `reward_${id}.jpg` });
  } catch (err) {
    console.error('Reward image upload failed:', err.message);
    throw new AppError('Could not store the picture. Please try again.', 502);
  }

  await pool.query('UPDATE rewards SET image_path = ?, image_file_id = ? WHERE reward_id = ?',
    [up.filePath, up.fileId, id]);
  if (rows[0].image_file_id) {
    deleteImage(rows[0].image_file_id).catch((e) => console.error('Could not delete the old reward image:', e.message));
  }
  await audit(adminId, 'set_reward_image', 'reward', id, { filePath: up.filePath });
  return getReward(id);
}

// ---------- Vouchers ----------
const CODE_RE = /^ECO-[A-Z0-9]{4}-[A-Z0-9]{4}$/;

export async function lookupVoucher(code) {
  const c = String(code || '').trim().toUpperCase();
  if (!CODE_RE.test(c)) throw new AppError('Invalid voucher code format (expected ECO-XXXX-XXXX)', 400);

  const [rows] = await pool.query(
    `SELECT d.redemption_id, d.voucher_code, d.points_spent, d.status, d.redeemed_at, d.expires_at,
            (d.status = 'issued' AND d.expires_at IS NOT NULL AND d.expires_at < NOW()) AS is_expired,
            w.reward_name, w.image_path, u.name AS user_name, u.email AS user_email
     FROM redemptions d
     JOIN rewards w ON w.reward_id = d.reward_id
     JOIN users u ON u.user_id = d.user_id
     WHERE d.voucher_code = ?`,
    [c]
  );
  if (!rows.length) throw new AppError('Voucher not found', 404);
  const r = rows[0];
  return {
    id: r.redemption_id,
    voucherCode: r.voucher_code,
    rewardName: r.reward_name,
    imageUrl: publicUrl(r.image_path, 300),
    pointsSpent: r.points_spent,
    status: r.is_expired ? 'expired' : r.status,
    redeemedAt: r.redeemed_at,
    expiresAt: r.expires_at,
    userName: r.user_name,
    userEmail: r.user_email,
  };
}

export async function useVoucher(adminId, code) {
  const v = await lookupVoucher(code);
  if (v.status !== 'issued') throw new AppError(`This voucher is already ${v.status}`, 409);

  const [r] = await pool.query(
    `UPDATE redemptions SET status = 'used' WHERE redemption_id = ? AND status = 'issued'`,
    [v.id]
  );
  if (r.affectedRows === 0) throw new AppError('This voucher was already used', 409);
  await audit(adminId, 'use_voucher', 'redemption', v.id, { code: v.voucherCode });
  return { ...v, status: 'used' };
}
