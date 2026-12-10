import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { STATUS, BOOKING } from '../config/constants.js';
import { getSettings } from './settings.service.js';
import { awardPoints, calculatePoints } from './points.service.js';
import { renameSubmissionImage, fetchImage } from './storage.service.js';
import { notifyUser, prettyCategory } from './notification.service.js';
import { publicUrl } from './storage.service.js';

const HAS_BOOKING = `EXISTS (SELECT 1 FROM schedules sc WHERE sc.submission_id = s.submission_id AND sc.status = 'scheduled')`;

export const WAITING_WHERE = `(s.status = 'pending_review' OR (s.status = 'auto_approved' AND s.reviewed_by IS NULL AND NOT ${HAS_BOOKING}))`;

const APPROVED_WHERE = `(s.status = 'approved' OR (s.status = 'auto_approved' AND s.reviewed_by IS NOT NULL))`;

const BASE_SQL = `
  SELECT s.submission_id AS id, s.status, s.confidence_score, s.item_description, s.ai_reason,
         s.quantity, s.is_contaminated, s.image_quality, s.points_awarded, s.rejection_reason,
         s.submitted_at, s.reviewed_at, s.reviewed_by, s.points_held,
         ${HAS_BOOKING} AS has_booking,
         u.user_id, u.name AS user_name, u.email AS user_email, u.avatar_path AS user_avatar,
         ac.category_name AS ai_category, fc.category_name AS final_category
  FROM submissions s
  JOIN users u ON u.user_id = s.user_id
  LEFT JOIN waste_categories ac ON ac.category_id = s.ai_category_id
  LEFT JOIN waste_categories fc ON fc.category_id = s.category_id`;

const toDto = (r, threshold) => {
  const confidence = r.confidence_score === null ? null : Number(r.confidence_score);
  return {
    id: r.id,
    status: r.status,
    autoRejected: r.status === STATUS.REJECTED && r.reviewed_by === null,
    aiApproved: r.status === STATUS.AUTO_APPROVED && r.reviewed_by === null,
    heldForDropOff: r.status === STATUS.AUTO_APPROVED && r.reviewed_by !== null,
    hasBooking: Boolean(Number(r.has_booking)),
    pointsHeld: Number(r.points_held ?? 0),
    canReview: r.status === STATUS.PENDING_REVIEW || (r.status === STATUS.AUTO_APPROVED && r.reviewed_by === null && !Number(r.has_booking)),
    confidence,
    lowConfidence: confidence === null || confidence < threshold,
    itemDescription: r.item_description,
    reason: r.ai_reason,
    quantity: r.quantity,
    isContaminated: Boolean(r.is_contaminated),
    imageQuality: r.image_quality,
    pointsAwarded: r.points_awarded,
    rejectionReason: r.rejection_reason,
    submittedAt: r.submitted_at,
    reviewedAt: r.reviewed_at,
    userId: r.user_id,
    userName: r.user_name,
    userEmail: r.user_email,
    userAvatarUrl: publicUrl(r.user_avatar, 128),
    aiCategory: r.ai_category,
    finalCategory: r.final_category,
  };
};

export async function listCategories() {
  const [rows] = await pool.query(
    'SELECT category_name, points_per_unit, requires_review FROM waste_categories WHERE is_active = 1 ORDER BY category_id'
  );
  return rows.map((r) => ({
    name: r.category_name,
    pointsPerUnit: r.points_per_unit,
    requiresReview: Boolean(r.requires_review),
  }));
}

export async function listSubmissions({ status = 'pending_review', page = 1, limit = 20 }) {
  const allowed = ['pending_review', 'approved', 'rejected', 'failed', 'all'];
  if (!allowed.includes(status)) throw new AppError('Invalid status filter', 400);

  const p = Math.max(1, Number.parseInt(page, 10) || 1);
  const l = Math.min(50, Math.max(1, Number.parseInt(limit, 10) || 20));
  const where = status === 'all' ? '' : status === 'pending_review' ? `WHERE ${WAITING_WHERE}` : status === 'approved' ? `WHERE ${APPROVED_WHERE}` : 'WHERE s.status = ?';
  const params = ['all', 'pending_review', 'approved'].includes(status) ? [] : [status];
  const order = status === 'pending_review' ? 'ASC' : 'DESC';

  const settings = await getSettings();
  const [rows] = await pool.query(
    `${BASE_SQL} ${where} ORDER BY s.submitted_at ${order} LIMIT ? OFFSET ?`,
    [...params, l, (p - 1) * l]
  );
  const [count] = await pool.query(`SELECT COUNT(*) AS n FROM submissions s ${where}`, params);

  return {
    items: rows.map((r) => toDto(r, settings.confidenceThreshold)),
    page: p,
    limit: l,
    total: Number(count[0].n),
    confidenceThreshold: settings.confidenceThreshold,
  };
}

export async function getSubmission(id) {
  const settings = await getSettings();
  const [rows] = await pool.query(`${BASE_SQL} WHERE s.submission_id = ?`, [id]);
  if (!rows.length) throw new AppError('Submission not found', 404);
  return toDto(rows[0], settings.confidenceThreshold);
}

export async function getSubmissionImage(id) {
  const [rows] = await pool.query('SELECT image_path FROM submissions WHERE submission_id = ?', [id]);
  if (!rows.length) throw new AppError('Submission not found', 404);
  try {
    return await fetchImage(rows[0].image_path);
  } catch (err) {
    console.error('Could not load image:', err.message);
    throw new AppError('Could not load the photo', 502);
  }
}

export async function approveSubmission(adminId, submissionId, { category, quantity, points: manualPoints, pointsReason, mode = 'now' }) {
  const hold = mode === 'hold';
  const settings = await getSettings();
  const conn = await pool.getConnection();
  let result;
  let sub;
  let cat;

  try {
    await conn.beginTransaction();

    const [subs] = await conn.query('SELECT * FROM submissions WHERE submission_id = ? FOR UPDATE', [submissionId]);
    sub = subs[0];
    if (!sub) throw new AppError('Submission not found', 404);

    const reopened = sub.status === STATUS.REJECTED && sub.reviewed_by === null;
    if (sub.status === STATUS.AUTO_APPROVED) {
      if (sub.reviewed_by !== null) throw new AppError('This photo is already approved and waiting for a drop-off', 409);
      const [booked] = await conn.query(`SELECT 1 FROM schedules WHERE submission_id = ? AND status = 'scheduled' LIMIT 1`, [submissionId]);
      if (booked.length) throw new AppError('This photo already has a drop-off booking. Confirm it from the Schedules page.', 409);
    } else if (sub.status !== STATUS.PENDING_REVIEW && !reopened) {
      throw new AppError('This submission has already been reviewed', 409);
    }

    if (category) {
      const [c] = await conn.query('SELECT * FROM waste_categories WHERE category_name = ? AND is_active = 1', [category]);
      cat = c[0];
    } else if (sub.ai_category_id) {
      const [c] = await conn.query('SELECT * FROM waste_categories WHERE category_id = ?', [sub.ai_category_id]);
      cat = c[0];
    }
    if (!cat) throw new AppError('Choose a category before approving', 400);
    if (cat.points_per_unit <= 0) {
      throw new AppError(`"${cat.category_name}" gives no points. Choose a recyclable category or reject the photo.`, 400);
    }

    const qty = quantity ?? sub.quantity;
    if (qty < 1 || qty > 100) throw new AppError('Quantity must be between 1 and 100', 400);

    const formula = calculatePoints(cat.points_per_unit, qty);
    const adjusted = manualPoints !== undefined && manualPoints !== formula;
    if (adjusted) {
      if (!Number.isInteger(manualPoints) || manualPoints < 1 || manualPoints > 10000) {
        throw new AppError('Points must be a whole number from 1 to 10000', 400);
      }
      if (!pointsReason || pointsReason.trim().length < 3) {
        throw new AppError('Please give a reason for changing the points', 400);
      }
    }
    const points = adjusted ? manualPoints : formula;

    let note = adjusted
      ? `${qty} x ${cat.category_name} confirmed; points set by administrator (formula ${formula}): ${pointsReason.trim()}`
      : `${qty} x ${cat.category_name} confirmed by administrator`;
    if (reopened) note += ' (reopened after automatic rejection)';

    if (hold) {
      const keepDeadline = sub.status === STATUS.AUTO_APPROVED && sub.hold_expires_at;
      await conn.query(
        `UPDATE submissions
         SET status = ?, category_id = ?, quantity = ?, points_held = ?, points_awarded = 0,
             reviewed_by = ?, reviewed_at = NOW(), rejection_reason = NULL,
             hold_expires_at = ${keepDeadline ? 'hold_expires_at' : 'TIMESTAMP(DATE_ADD(CURDATE(), INTERVAL ? DAY))'}
         WHERE submission_id = ?`,
        keepDeadline
          ? [STATUS.AUTO_APPROVED, cat.category_id, qty, points, adminId, submissionId]
          : [STATUS.AUTO_APPROVED, cat.category_id, qty, points, adminId, BOOKING.HOLD_DAYS + 1, submissionId]
      );
      const [[d]] = await conn.query(
        `SELECT DATE_FORMAT(DATE_SUB(hold_expires_at, INTERVAL 1 DAY), '%Y-%m-%d') AS d FROM submissions WHERE submission_id = ?`, [submissionId]);
      await conn.query(
        `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details)
         VALUES (?, 'approve_submission_hold', 'submission', ?, ?)`,
        [adminId, submissionId, JSON.stringify({
          category: cat.category_name, quantity: qty, pointsHeld: points, formula, adjusted,
          pointsReason: adjusted ? pointsReason.trim() : null, reopened, aiCategoryId: sub.ai_category_id,
        })]
      );
      await conn.commit();
      result = {
        id: submissionId, status: STATUS.AUTO_APPROVED, category: cat.category_name, quantity: qty,
        pointsAwarded: 0, pointsHeld: points, dropOffBy: d?.d ?? null, formulaPoints: formula, adjusted, reopened, hold: true,
      };
    } else {
      const newBalance = await awardPoints(conn, {
        userId: sub.user_id,
        submissionId,
        points,
        adminId,
        note: note.slice(0, 255),
      });

      await conn.query(
        `UPDATE submissions
         SET status = ?, category_id = ?, quantity = ?, points_awarded = ?,
             reviewed_by = ?, reviewed_at = NOW(), rejection_reason = NULL,
             points_held = 0, hold_expires_at = NULL
         WHERE submission_id = ?`,
        [STATUS.APPROVED, cat.category_id, qty, points, adminId, submissionId]
      );
      await conn.query(
        `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details)
         VALUES (?, 'approve_submission', 'submission', ?, ?)`,
        [adminId, submissionId, JSON.stringify({
          category: cat.category_name, quantity: qty, points, formula, adjusted,
          pointsReason: adjusted ? pointsReason.trim() : null, reopened, aiCategoryId: sub.ai_category_id,
        })]
      );

      await conn.commit();
      result = {
        id: submissionId, status: STATUS.APPROVED, category: cat.category_name, quantity: qty,
        pointsAwarded: points, formulaPoints: formula, adjusted, reopened, newBalance,
      };
    }
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }

  void notifyUser(sub.user_id, result.hold ? {
    type: 'review_result',
    title: 'Photo approved',
    body: `${result.quantity} x ${prettyCategory(result.category)} approved. Book a drop-off${result.dropOffBy ? ` by ${result.dropOffBy}` : ''} to receive ${result.pointsHeld} points.`,
    data: { screen: 'history' },
  } : {
    type: 'points_earned',
    title: 'Points earned',
    body: result.reopened
      ? `Good news: an administrator reviewed your photo again and accepted it. You earned ${result.pointsAwarded} points.`
      : `${result.quantity} x ${prettyCategory(result.category)} confirmed. You earned ${result.pointsAwarded} points.`,
    data: { screen: 'history' },
  });

  try {
    const newName = `${cat.category_name}_${submissionId}.jpg`;
    if (!sub.image_path.endsWith(`/${newName}`)) {
      const newPath = await renameSubmissionImage(sub.image_path, newName);
      await pool.query('UPDATE submissions SET image_path = ? WHERE submission_id = ?', [newPath, submissionId]);
    }
  } catch (err) {
    console.error('Rename failed (the original name was kept):', err.message);
  }

  return result;
}

export async function rejectSubmission(adminId, submissionId, reason) {
  const [r] = await pool.query(
    `UPDATE submissions s
     SET s.status = ?, s.rejection_reason = ?, s.reviewed_by = ?, s.reviewed_at = NOW(),
         s.points_held = 0, s.hold_expires_at = NULL
     WHERE s.submission_id = ? AND ${WAITING_WHERE}`,
    [STATUS.REJECTED, reason, adminId, submissionId]
  );
  if (r.affectedRows === 0) {
    const [rows] = await pool.query('SELECT status FROM submissions WHERE submission_id = ?', [submissionId]);
    if (!rows.length) throw new AppError('Submission not found', 404);
    throw new AppError('This submission has already been reviewed', 409);
  }
  await pool.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details)
     VALUES (?, 'reject_submission', 'submission', ?, ?)`,
    [adminId, submissionId, JSON.stringify({ reason })]
  );

  const [owner] = await pool.query('SELECT user_id FROM submissions WHERE submission_id = ?', [submissionId]);
  if (owner[0]) {
    void notifyUser(owner[0].user_id, {
      type: 'review_result',
      title: 'Photo not accepted',
      body: `Your photo #${submissionId} was not accepted: ${reason}`,
      data: { screen: 'history' },
    });
  }
  return { id: submissionId, status: STATUS.REJECTED, rejectionReason: reason };
}

export async function bulkReview(adminId, { ids, action, reason, mode = 'now' }) {
  const unique = [...new Set(ids)];
  if (!unique.length) throw new AppError('Choose at least one submission', 400);
  if (unique.length > 50) throw new AppError('You can review at most 50 submissions at once', 400);
  if (action === 'reject' && (!reason || reason.trim().length < 3)) {
    throw new AppError('Please give a reason', 400);
  }

  const done = [];
  const failed = [];
  for (const id of unique) {
    try {
      if (action === 'approve') await approveSubmission(adminId, id, { mode });
      else await rejectSubmission(adminId, id, reason.trim());
      done.push(id);
    } catch (err) {
      failed.push({ id, error: err.message });
    }
  }
  return { action, done, failed };
}
