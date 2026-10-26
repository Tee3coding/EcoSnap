import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { toJpeg } from '../utils/imageProcessor.js';
import { sha256 } from '../utils/hash.js';
import { STATUS } from '../config/constants.js';
import { PROMPT_VERSION } from '../prompts/classification.v1.js';
import { getSettings } from './settings.service.js';
import { classifyImage } from './classification.service.js';
import { uploadSubmissionImage, renameSubmissionImage } from './storage.service.js';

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
  let filePath;
  try {
    const up = await uploadSubmissionImage(jpeg, submissionId);
    filePath = up.filePath;
    await pool.query('UPDATE submissions SET image_path = ?, image_file_id = ? WHERE submission_id = ?',
      [up.filePath, up.fileId, submissionId]);
  } catch (err) {
    console.error('ImageKit upload failed:', err.message);
    await pool.query('DELETE FROM submissions WHERE submission_id = ?', [submissionId]);
    throw new AppError('Could not store the photo. Please try again.', 502);
  }

  // 5. Classify with Gemini
  const ai = await classifyImage(jpeg, submissionId);

  // Gemini unavailable: keep the photo and send it to an admin
  if (!ai) {
    await pool.query(
      'UPDATE submissions SET status = ?, ai_reason = ? WHERE submission_id = ?',
      [STATUS.PENDING_REVIEW, 'Automatic classification was unavailable, so this photo needs a manual review.', submissionId]
    );
    return {
      id: submissionId, status: STATUS.PENDING_REVIEW, category: null, confidence: null,
      itemDescription: null, reason: null, quantity: 1, pointsAwarded: 0,
      message: 'Your photo is under review.',
    };
  }

  // 6. Decide: auto-approve or send to review
  const [catRows] = await pool.query(
    'SELECT category_id, category_name, requires_review FROM waste_categories WHERE category_name = ? AND is_active = 1',
    [ai.category]
  );
  const category = catRows[0] ?? null;

  const needsReview =
    !category ||
    Boolean(category.requires_review) ||
    ai.confidence < settings.confidenceThreshold ||
    ai.contaminated ||
    ai.imageQuality !== 'good';
  const status = needsReview ? STATUS.PENDING_REVIEW : STATUS.AUTO_APPROVED;

  const requested = Number.parseInt(bodyQuantity, 10);
  const quantity = clamp(Number.isNaN(requested) ? ai.estimatedQuantity : requested, 1, settings.maxQuantity);

  await pool.query(
    `UPDATE submissions SET
       ai_category_id = ?, category_id = ?, confidence_score = ?, item_description = ?,
       ai_reason = ?, estimated_qty = ?, quantity = ?, is_contaminated = ?,
       image_quality = ?, status = ?
     WHERE submission_id = ?`,
    [
      category ? category.category_id : null,
      status === STATUS.AUTO_APPROVED ? category.category_id : null, // final category only once confirmed
      ai.confidence, ai.itemDescription, ai.reason, ai.estimatedQuantity, quantity,
      ai.contaminated ? 1 : 0, ai.imageQuality, status, submissionId,
    ]
  );

  // 7. Category confirmed: rename EcoSnap_<id>.jpg to <category>_<id>.jpg
  if (status === STATUS.AUTO_APPROVED) {
    try {
      const newPath = await renameSubmissionImage(filePath, `${category.category_name}_${submissionId}.jpg`);
      await pool.query('UPDATE submissions SET image_path = ? WHERE submission_id = ?', [newPath, submissionId]);
    } catch (err) {
      console.error('Rename failed (the original name was kept):', err.message);
    }
  }

  return {
    id: submissionId,
    status,
    category: ai.category,
    confidence: ai.confidence,
    itemDescription: ai.itemDescription,
    reason: ai.reason,
    quantity,
    pointsAwarded: 0, // points are credited by the points service (next step)
    message: status === STATUS.AUTO_APPROVED
      ? `Classified as ${ai.category}.`
      : 'Your photo is under review.',
  };
}