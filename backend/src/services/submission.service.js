import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { toJpeg } from '../utils/imageProcessor.js';
import { sha256 } from '../utils/hash.js';
import { STATUS, AUTO_REJECT_MESSAGES, BOOKING } from '../config/constants.js';
import { calculatePoints } from './points.service.js';
import { PROMPT_VERSION } from '../prompts/classification.v1.js';
import { getSettings } from './settings.service.js';
import { classifyImage } from './classification.service.js';
import { uploadSubmissionImage } from './storage.service.js';

const clamp = (n, min, max) => Math.min(max, Math.max(min, n));

export async function createSubmission(userId, file, bodyQuantity) {
  const settings = await getSettings();

  // 1. Daily limit
  const [capRows] = await pool.query(
    'SELECT COUNT(*) AS n FROM submissions WHERE user_id = ? AND DATE(submitted_at) = CURDATE()',
    [userId]
  );
  if (Number(capRows[0].n) >= settings.dailySubmissionCap) {
    throw new AppError(`Daily limit of ${settings.dailySubmissionCap} submissions reached`, 429);
  }

  // 2. Convert to JPEG, hash, and block duplicates
  const jpeg = await toJpeg(file.buffer);
  const hash = sha256(jpeg);
  const [dups] = await pool.query(
    'SELECT submission_id FROM submissions WHERE user_id = ? AND image_hash = ?',
    [userId, hash]
  );
  if (dups.length) throw new AppError('You have already submitted this photo', 409);

  // 3. Create the row (the ID becomes the image number)
  let submissionId;
  try {
    const [r] = await pool.query(
      `INSERT INTO submissions (user_id, image_path, image_hash, status, prompt_version)
       VALUES (?, 'pending', ?, ?, ?)`,
      [userId, hash, STATUS.PROCESSING, PROMPT_VERSION]
    );
    submissionId = r.insertId;
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') throw new AppError('You have already submitted this photo', 409);
    throw err;
  }

  // 4. Store the photo on ImageKit as EcoSnap_<id>.jpg
  try {
    const up = await uploadSubmissionImage(jpeg, submissionId);
    await pool.query('UPDATE submissions SET image_path = ?, image_file_id = ? WHERE submission_id = ?',
      [up.filePath, up.fileId, submissionId]);
  } catch (err) {
    console.error('ImageKit upload failed:', err.message);
    await pool.query('DELETE FROM submissions WHERE submission_id = ?', [submissionId]);
    throw new AppError('Could not store the photo. Please try again.', 502);
  }

  const submittedMessage = 'Submitted. An administrator will confirm your item and award your points.';

  // 5. Ask Gemini for a SUGGESTED category
  const ai = await classifyImage(jpeg, submissionId);

  // Gemini unavailable: keep the photo and let an administrator decide
  if (!ai) {
    await pool.query(
      'UPDATE submissions SET status = ?, ai_reason = ? WHERE submission_id = ?',
      [STATUS.PENDING_REVIEW, 'Automatic classification was unavailable. The administrator will choose the category.', submissionId]
    );
    return {
      id: submissionId, status: STATUS.PENDING_REVIEW, category: null, confidence: null,
      itemDescription: null, reason: null, quantity: 1, pointsAwarded: 0, message: submittedMessage,
    };
  }

  // 6. Decide: unclear photos are rejected automatically, except "too many items"
  const [catRows] = await pool.query(
    'SELECT category_id, points_per_unit FROM waste_categories WHERE category_name = ? AND is_active = 1',
    [ai.category]
  );
  const requested = Number.parseInt(bodyQuantity, 10);
  const quantity = clamp(Number.isNaN(requested) ? ai.estimatedQuantity : requested, 1, settings.maxQuantity);

  const autoReject = ai.category === 'unclear' && ai.unclearReason !== 'too_many_items';
  const tooMany = ai.category === 'unclear' && ai.unclearReason === 'too_many_items';
  // A clear, uncontaminated photo of a recyclable item that the AI is sure about is approved without an
  // administrator. The points are held until a branch confirms the drop-off (see schedule.service.js).
  const autoApprove = !autoReject && !tooMany && isAutoApprovable(ai, catRows[0], settings.autoApproveConfidence);
  const pointsHeld = autoApprove ? calculatePoints(catRows[0].points_per_unit, quantity) : 0;

  const status = autoReject ? STATUS.REJECTED : autoApprove ? STATUS.AUTO_APPROVED : STATUS.PENDING_REVIEW;
  const rejectionReason = autoReject
    ? (AUTO_REJECT_MESSAGES[ai.unclearReason] ?? AUTO_REJECT_MESSAGES.other)
    : null;

  await pool.query(
    `UPDATE submissions SET
       ai_category_id = ?, confidence_score = ?, item_description = ?, ai_reason = ?,
       estimated_qty = ?, quantity = ?, is_contaminated = ?, image_quality = ?,
       status = ?, rejection_reason = ?, reviewed_at = IF(?, NOW(), NULL),
       category_id = ?, points_held = ?,
       hold_expires_at = IF(?, TIMESTAMP(DATE_ADD(CURDATE(), INTERVAL ? DAY)), NULL)
     WHERE submission_id = ?`,
    [
      catRows[0] ? catRows[0].category_id : null,
      ai.confidence, ai.itemDescription, ai.reason, ai.estimatedQuantity, quantity,
      ai.contaminated ? 1 : 0, ai.imageQuality,
      status, rejectionReason, autoReject ? 1 : 0,
      autoApprove ? catRows[0].category_id : null, pointsHeld,
      autoApprove ? 1 : 0, BOOKING.HOLD_DAYS + 1, submissionId,
    ]
  );

  // Record the automatic decision (actor NULL = the system)
  if (autoReject) {
    await pool.query(
      `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details)
       VALUES (NULL, 'auto_reject_submission', 'submission', ?, ?)`,
      [submissionId, JSON.stringify({ unclearReason: ai.unclearReason, confidence: ai.confidence })]
    );
  }

  if (autoApprove) {
    await pool.query(
      `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details)
       VALUES (NULL, 'auto_approve_submission', 'submission', ?, ?)`,
      [submissionId, JSON.stringify({ category: ai.category, quantity, pointsHeld, confidence: ai.confidence })]
    );
  }
  let dropOffBy = null;
  if (autoApprove) {
    const [[d]] = await pool.query(
      `SELECT DATE_FORMAT(DATE_SUB(hold_expires_at, INTERVAL 1 DAY), '%Y-%m-%d') AS d FROM submissions WHERE submission_id = ?`, [submissionId]);
    dropOffBy = d?.d ?? null;
  }

  let message = submittedMessage;
  if (autoReject) message = rejectionReason;
  else if (tooMany) message = 'This photo has many items. An administrator will count and confirm it.';
  else if (autoApprove) message = 'Your photo is clear. Drop the item off at a branch to receive your points.';

  return {
    id: submissionId,
    status,
    category: ai.category,
    confidence: ai.confidence,
    itemDescription: ai.itemDescription,
    reason: ai.reason,
    quantity,
    pointsAwarded: 0,
    pointsHeld,
    dropOffBy,
    canSchedule: autoApprove,
    message,
  };
}

// Auto-approval needs every one of these: a recognised recyclable category that gives points, a clear and
// uncontaminated photo, and an AI confidence at or above the threshold
export function isAutoApprovable(ai, category, threshold) {
  return Boolean(
    category && Number(category.points_per_unit) > 0 &&
    ai.category !== 'unclear' && ai.imageQuality === 'good' && !ai.contaminated &&
    Number(ai.confidence) >= threshold
  );
}