import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import { uploadPhoto } from '../middleware/upload.js';
import { asyncHandler, AppError } from '../utils/error.js';
import { createSubmission } from '../services/submission.service.js';

const router = Router();

router.post('/', requireAuth, uploadPhoto, asyncHandler(async (req, res) => {
  if (!req.file) throw new AppError('Attach a photo in the "photo" field', 400);
  const submission = await createSubmission(req.user.id, req.file, req.body.quantity);
  res.status(201).json({ submission });
}));

export default router;