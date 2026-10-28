import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { STATUS } from '../config/constants.js';
import { getSettings } from './settings.service.js';
import { awardPoints, calculatePoints } from './points.service.js';
import { renameSubmissionImage, fetchImage } from './storage.service.js';
import {notifyUser, prettyCategory} from './notification.service.js';

const BASE_SQL = `
  SELECT s.submission_id AS id, s.status, s.confidence_score, s.item_description, s.ai_reason,
         s.quantity, s.is_contaminated, s.image_quality, s.points_awarded, s.rejection_reason,
         s.submitted_at, s.reviewed_at,
         u.user_id, u.name AS user_name, u.email AS user_email,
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
  const where = status === 'all' ? '' : 'WHERE s.status = ?';
  const params = status === 'all' ? [] : [status];
  const order = status === 'pending_review' ? 'ASC' : 'DESC'; // oldest waiting first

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

// The administrator confirms the item was received: credit points and mark it approved
export async function approveSubmission(adminId, submissionId, { category, quantity }) {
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
    if (sub.status !== STATUS.PENDING_REVIEW) throw new AppError('This submission has already been reviewed', 409);

    // Final category: the admin's choice, otherwise the AI suggestion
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
    if (qty < 1 || qty > 100) {
      throw new AppError('Quantity must be between 1 and 100', 400);
    }

    const points = calculatePoints(cat.points_per_unit, qty);
    const newBalance = await awardPoints(conn, {
      userId: sub.user_id,
      submissionId,
      points,
      adminId,
      note: `${qty} x ${cat.category_name} confirmed by administrator`,
    });

    await conn.query(
      `UPDATE submissions
       SET status = ?, category_id = ?, quantity = ?, points_awarded = ?,
           reviewed_by = ?, reviewed_at = NOW(), rejection_reason = NULL
       WHERE submission_id = ?`,
      [STATUS.APPROVED, cat.category_id, qty, points, adminId, submissionId]
    );
    await conn.query(
      `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details)
       VALUES (?, 'approve_submission', 'submission', ?, ?)`,
      [adminId, submissionId, JSON.stringify({ category: cat.category_name, quantity: qty, points, aiCategoryId: sub.ai_category_id })]
    );

    await conn.commit();
    result = { id: submissionId, status: STATUS.APPROVED, category: cat.category_name, quantity: qty, pointsAwarded: points, newBalance };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
  
  void notifyUser(sub.user_id, {
    type: 'points_earned',
    title: 'Points earned',
    body: `${result.quantity} x ${prettyCategory(result.category)} confirmed. You earned ${result.pointsAwarded} points.`,
    data: { screen: 'history' },
  });  

  // After the commit: rename EcoSnap_<id>.jpg to <category>_<id>.jpg.
  // A failed rename must never undo the approval or the points.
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
       `UPDATE submissions
        SET status = ?, rejection_reason = ?, reviewed_by = ?, reviewed_at = NOW()
        WHERE submission_id = ? AND status = ?`,
       [STATUS.REJECTED, reason, adminId, submissionId, STATUS.PENDING_REVIEW]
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