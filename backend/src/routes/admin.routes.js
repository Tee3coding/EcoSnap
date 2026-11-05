import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../middleware/auth.js';
import { requireRole } from '../middleware/roles.js';
import { validate } from '../middleware/validate.js';
import { uploadPhoto } from '../middleware/upload.js';
import { asyncHandler, AppError } from '../utils/error.js';
import { CATEGORIES } from '../config/constants.js';
import * as analytics from '../services/analytics.service.js';
import * as review from '../services/review.service.js';
import * as adminRewards from '../services/adminRewards.service.js';
import * as adminUsers from '../services/adminUsers.service.js';
import * as community from '../services/community.service.js';
import * as motivation from '../services/motivation.service.js';
import { KINDS as MOTIVATION_KINDS } from '../utils/motivation.js';

const router = Router();
router.use(requireAuth, requireRole('admin'));

const idParam = (req) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id < 1) throw new AppError('Invalid id', 400);
  return id;
};

router.get('/ping', (req, res) => res.json({ message: 'admin ok' }));

router.get('/stats', asyncHandler(async (req, res) =>
  res.json(await analytics.getDashboardStats())));

router.get('/analytics', asyncHandler(async (req, res) =>
  res.json(await analytics.getAnalytics(req.query))));

// ---------- Submissions ----------
router.get('/categories', asyncHandler(async (req, res) =>
  res.json({ categories: await review.listCategories() })));

router.get('/submissions', asyncHandler(async (req, res) =>
  res.json(await review.listSubmissions(req.query))));

router.get('/submissions/:id', asyncHandler(async (req, res) =>
  res.json({ submission: await review.getSubmission(idParam(req)) })));

router.get('/submissions/:id/image', asyncHandler(async (req, res) => {
  const image = await review.getSubmissionImage(idParam(req));
  res.set('Content-Type', 'image/jpeg');
  res.set('Cache-Control', 'private, max-age=300');
  res.send(image);
}));

const approveSchema = z.object({
  category: z.enum(CATEGORIES).optional(),
  quantity: z.coerce.number().int().min(1).max(100).optional(),
  // Optional: set the points by hand instead of the formula (a reason is then required)
  points: z.coerce.number().int().min(1).max(10000).optional(),
  pointsReason: z.string().trim().max(200).optional(),
});

router.post('/submissions/:id/approve', validate(approveSchema), asyncHandler(async (req, res) =>
  res.json({ submission: await review.approveSubmission(req.user.id, idParam(req), req.body) })));

const rejectSchema = z.object({
  reason: z.string().trim().min(3, 'Please give a reason').max(255),
});

router.post('/submissions/:id/reject', validate(rejectSchema), asyncHandler(async (req, res) =>
  res.json({ submission: await review.rejectSubmission(req.user.id, idParam(req), req.body.reason) })));

// ---------- Rewards ----------
const rewardCreateSchema = z.object({
  name: z.string().trim().min(2).max(120),
  description: z.string().trim().max(500).optional(),
  pointCost: z.coerce.number().int().min(1).max(100000),
  stockQuantity: z.coerce.number().int().min(0).max(100000),
});

const rewardUpdateSchema = z.object({
  name: z.string().trim().min(2).max(120).optional(),
  description: z.string().trim().max(500).optional(),
  pointCost: z.coerce.number().int().min(1).max(100000).optional(),
  stockQuantity: z.coerce.number().int().min(0).max(100000).optional(),
  isActive: z.boolean().optional(),
}).refine((o) => Object.keys(o).length > 0, { message: 'Nothing to update' });

router.get('/rewards', asyncHandler(async (req, res) =>
  res.json({ rewards: await adminRewards.listAllRewards() })));

router.post('/rewards', validate(rewardCreateSchema), asyncHandler(async (req, res) =>
  res.status(201).json({ reward: await adminRewards.createReward(req.user.id, req.body) })));

router.patch('/rewards/:id', validate(rewardUpdateSchema), asyncHandler(async (req, res) =>
  res.json({ reward: await adminRewards.updateReward(req.user.id, idParam(req), req.body) })));

// ---------- Vouchers ----------
router.get('/vouchers/:code', asyncHandler(async (req, res) =>
  res.json({ voucher: await adminRewards.lookupVoucher(req.params.code) })));

router.post('/vouchers/:code/use', asyncHandler(async (req, res) =>
  res.json({ voucher: await adminRewards.useVoucher(req.user.id, req.params.code) })));

// ---------- Users ----------
const adjustSchema = z.object({
  amount: z.coerce.number().int().min(-100000).max(100000)
    .refine((n) => n !== 0, 'Amount cannot be 0'),
  reason: z.string().trim().min(3, 'Please give a reason').max(200),
});

const statusSchema = z.object({ isActive: z.boolean() });

router.get('/users', asyncHandler(async (req, res) =>
  res.json(await adminUsers.listUsers(req.query))));

router.get('/users/:id', asyncHandler(async (req, res) =>
  res.json(await adminUsers.getUser(idParam(req)))));

router.post('/users/:id/points', validate(adjustSchema), asyncHandler(async (req, res) =>
  res.json({ result: await adminUsers.adjustPoints(req.user.id, idParam(req), req.body.amount, req.body.reason) })));

router.patch('/users/:id/status', validate(statusSchema), asyncHandler(async (req, res) =>
  res.json({ result: await adminUsers.setActive(req.user.id, idParam(req), req.body.isActive) })));

// ---------- Community moderation ----------
router.get('/community/posts', asyncHandler(async (req, res) =>
  res.json(await community.adminListPosts(req.query))));

const hideSchema = z.object({ reason: z.string().trim().min(3, 'Please give a reason').max(255) });

router.post('/community/posts/:id/hide', validate(hideSchema), asyncHandler(async (req, res) =>
  res.json({ post: await community.adminSetPostHidden(req.user.id, idParam(req), true, req.body.reason) })));

router.post('/community/posts/:id/unhide', asyncHandler(async (req, res) =>
  res.json({ post: await community.adminSetPostHidden(req.user.id, idParam(req), false, null) })));

// ---------- Reward picture ----------
router.post('/rewards/:id/image', uploadPhoto, asyncHandler(async (req, res) => {
  if (!req.file) throw new AppError('Attach a picture in the "photo" field', 400);
  res.json({ reward: await adminRewards.setRewardImage(req.user.id, idParam(req), req.file) });
}));

// ---------- Comment moderation ----------
router.get('/community/posts/:id/comments', asyncHandler(async (req, res) =>
  res.json(await community.adminListComments(idParam(req)))));

router.post('/community/comments/:id/hide', validate(hideSchema), asyncHandler(async (req, res) =>
  res.json({ comment: await community.adminSetCommentHidden(req.user.id, idParam(req), true, req.body.reason) })));

router.post('/community/comments/:id/unhide', asyncHandler(async (req, res) =>
  res.json({ comment: await community.adminSetCommentHidden(req.user.id, idParam(req), false, null) })));

router.post('/community/comments/:id/delete', validate(hideSchema), asyncHandler(async (req, res) =>
  res.json({ comment: await community.adminDeleteComment(req.user.id, idParam(req), req.body.reason) })));

// ---------- Motivational messages ----------
const motivationCreateSchema = z.object({
  kind: z.enum(MOTIVATION_KINDS),
  message: z.string().trim().min(3, 'Message is too short').max(255),
});
const motivationUpdateSchema = z.object({
  message: z.string().trim().min(3, 'Message is too short').max(255).optional(),
  isActive: z.boolean().optional(),
}).refine((o) => Object.keys(o).length > 0, { message: 'Nothing to update' });

router.get('/motivation', asyncHandler(async (req, res) =>
  res.json({ messages: await motivation.listMessages() })));

router.post('/motivation', validate(motivationCreateSchema), asyncHandler(async (req, res) =>
  res.status(201).json({ message: await motivation.createMessage(req.body) })));

router.patch('/motivation/:id', validate(motivationUpdateSchema), asyncHandler(async (req, res) =>
  res.json({ message: await motivation.updateMessage(idParam(req), req.body) })));

router.delete('/motivation/:id', asyncHandler(async (req, res) =>
  res.json(await motivation.deleteMessage(idParam(req)))));

// ---------- Warn a resident ----------
router.post('/users/:id/warn', validate(hideSchema), asyncHandler(async (req, res) =>
  res.json({ result: await adminUsers.warnUser(req.user.id, idParam(req), req.body.reason) })));

export default router;
