import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../middleware/auth.js';
import { requireRole } from '../middleware/roles.js';
import { validate } from '../middleware/validate.js';
import { asyncHandler, AppError } from '../utils/error.js';
import { CATEGORIES } from '../config/constants.js';
import * as analytics from '../services/analytics.service.js';
import * as review from '../services/review.service.js';

const router = Router();
router.use(requireAuth, requireRole('admin'));

const idParam = (req) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id < 1) throw new AppError('Invalid submission id', 400);
  return id;
};

router.get('/ping', (req, res) => res.json({ message: 'admin ok' }));

router.get('/stats', asyncHandler(async (req, res) =>
  res.json(await analytics.getDashboardStats())));

router.get('/categories', asyncHandler(async (req, res) =>
  res.json({ categories: await review.listCategories() })));

router.get('/submissions', asyncHandler(async (req, res) =>
  res.json(await review.listSubmissions(req.query))));

router.get('/submissions/:id', asyncHandler(async (req, res) =>
  res.json({ submission: await review.getSubmission(idParam(req)) })));

// The photo itself (private on ImageKit), sent through the backend
router.get('/submissions/:id/image', asyncHandler(async (req, res) => {
  const image = await review.getSubmissionImage(idParam(req));
  res.set('Content-Type', 'image/jpeg');
  res.set('Cache-Control', 'private, max-age=300');
  res.send(image);
}));

const approveSchema = z.object({
  category: z.enum(CATEGORIES).optional(),
  quantity: z.coerce.number().int().min(1).max(100).optional(),
});

router.post('/submissions/:id/approve', validate(approveSchema), asyncHandler(async (req, res) =>
  res.json({ submission: await review.approveSubmission(req.user.id, idParam(req), req.body) })));

const rejectSchema = z.object({
  reason: z.string().trim().min(3, 'Please give a reason').max(255),
});

router.post('/submissions/:id/reject', validate(rejectSchema), asyncHandler(async (req, res) =>
  res.json({ submission: await review.rejectSubmission(req.user.id, idParam(req), req.body.reason) })));

export default router;