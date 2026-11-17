import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, requirePermission } from '../middleware/auth.js';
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
import * as adminAccounts from '../services/adminAccounts.service.js';
import * as audit from '../services/audit.service.js';
import * as announcements from '../services/announcement.service.js';
import * as exports_ from '../services/export.service.js';
import * as moderation from '../services/moderation.service.js';
import * as guide from '../services/guide.service.js';
import * as dropoff from '../services/dropoff.service.js';
import * as schedules from '../services/schedule.service.js';
import * as assistant from '../services/assistant.service.js';
import { ADMIN_ROLES } from '../utils/permissions.js';
import { KINDS as MOTIVATION_KINDS } from '../utils/motivation.js';

const router = Router();
router.use(requireAuth, requireRole('admin'));

// What each part of the admin API needs (see utils/permissions.js)
router.use('/analytics', requirePermission('analytics'));
router.use(['/categories', '/submissions'], requirePermission('review'));
router.use(['/rewards', '/vouchers'], requirePermission('rewards'));
router.use('/users', requirePermission('users'));
router.use(['/community', '/reports'], requirePermission('community'));
router.use(['/motivation', '/announcements', '/tips'], requirePermission('messages'));
router.use('/audit', requirePermission('audit'));
router.use('/locations', requirePermission('locations'));
router.use('/schedules', requirePermission('schedules'));
router.use('/assistant', requirePermission('messages'));
router.use('/my-branch', requirePermission('branch'));
router.use('/admins', requirePermission('admins'));
router.use('/export', requirePermission('export'));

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

const bulkSchema = z.object({
  ids: z.array(z.coerce.number().int().positive()).min(1).max(50),
  action: z.enum(['approve', 'reject']),
  reason: z.string().trim().max(255).optional(),
});

router.post('/submissions/bulk', validate(bulkSchema), asyncHandler(async (req, res) =>
  res.json(await review.bulkReview(req.user.id, req.body))));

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

// ---------- Drop-off locations ----------
const locationBase = {
  name: z.string().trim().min(2).max(120),
  address: z.string().trim().min(3).max(255),
  area: z.string().trim().min(2).max(100),
  latitude: z.coerce.number().min(-90).max(90),
  longitude: z.coerce.number().min(-180).max(180),
  hours: z.string().trim().max(120).nullable().optional(),
  accepts: z.array(z.string()).max(6).optional(),
  note: z.string().trim().max(255).nullable().optional(),
  isActive: z.boolean().optional(),
};
const locationCreateSchema = z.object(locationBase);
const locationUpdateSchema = z.object(locationBase).partial().refine((o) => Object.keys(o).length > 0, { message: 'Nothing to update' });

router.get('/locations/search', asyncHandler(async (req, res) => res.json({ places: await dropoff.searchPlaces(req.query.q) })));
router.get('/locations', asyncHandler(async (req, res) => res.json({ locations: await dropoff.listAll() })));
router.post('/locations', validate(locationCreateSchema), asyncHandler(async (req, res) =>
  res.status(201).json({ location: await dropoff.createLocation(req.user.id, req.body) })));
router.patch('/locations/:id', validate(locationUpdateSchema), asyncHandler(async (req, res) =>
  res.json({ location: await dropoff.updateLocation(req.user.id, idParam(req), req.body) })));
router.delete('/locations/:id', asyncHandler(async (req, res) =>
  res.json(await dropoff.deleteLocation(req.user.id, idParam(req)))));

// ---------- Drop-off bookings ----------
// A branch manager is always limited to its own branch (scopeOf); the others see every branch.
router.get('/schedules', asyncHandler(async (req, res) =>
  res.json(await schedules.listForAdmin(schedules.scopeOf(req.user), req.query))));
router.get('/schedules/:id', asyncHandler(async (req, res) =>
  res.json({ booking: await schedules.getForAdmin(schedules.scopeOf(req.user), idParam(req)) })));
// The branch may give a different number of points than the AI's estimate (a reason is needed then)
const completeSchema = z.object({
  points: z.coerce.number().int('Points must be a whole number').min(1, 'Points must be at least 1').max(10000, 'Points can be at most 10000').optional(),
  reason: z.string().trim().max(200).optional(),
});
router.post('/schedules/:id/complete', validate(completeSchema), asyncHandler(async (req, res) =>
  res.json(await schedules.completeBooking(req.user.id, schedules.scopeOf(req.user), idParam(req), req.body))));
router.post('/schedules/:id/miss', asyncHandler(async (req, res) =>
  res.json({ booking: await schedules.markMissed(req.user.id, schedules.scopeOf(req.user), idParam(req)) })));

// A branch manager's own location: it can change the opening hours, what it accepts and the note
const branchSchema = z.object({
  hours: locationBase.hours,
  accepts: locationBase.accepts,
  note: locationBase.note,
}).refine((o) => Object.keys(o).length > 0, { message: 'Nothing to update' });
router.get('/my-branch', asyncHandler(async (req, res) =>
  res.json({ location: await dropoff.getBranch(req.user.branchLocationId) })));
router.patch('/my-branch', validate(branchSchema), asyncHandler(async (req, res) =>
  res.json({ location: await dropoff.updateBranch(req.user.id, req.user.branchLocationId, req.body) })));

// ---------- Recycling assistant: FAQ answers and feedback ----------
const faqSchema = z.object({
  question: z.string().trim().min(3).max(200),
  answer: z.string().trim().min(3).max(1000),
  keywords: z.array(z.string()).max(12).optional(),
  isActive: z.boolean().optional(),
});
router.get('/assistant', asyncHandler(async (req, res) => res.json(await assistant.overview())));
router.post('/assistant/faq', validate(faqSchema), asyncHandler(async (req, res) =>
  res.status(201).json({ faq: await assistant.createFaq(req.user.id, req.body) })));
router.patch('/assistant/faq/:id', validate(faqSchema.partial().refine((o) => Object.keys(o).length > 0, { message: 'Nothing to update' })), asyncHandler(async (req, res) =>
  res.json({ faq: await assistant.updateFaq(req.user.id, idParam(req), req.body) })));
router.delete('/assistant/faq/:id', asyncHandler(async (req, res) =>
  res.json(await assistant.deleteFaq(req.user.id, idParam(req)))));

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

// ---------- Recycling tips (shown in the residents' guide and the daily reminder) ----------
const tipCreateSchema = z.object({
  text: z.string().trim().min(5, 'Tip is too short').max(500),
  category: z.enum(CATEGORIES).nullable().optional(),
});
const tipUpdateSchema = z.object({
  text: z.string().trim().min(5, 'Tip is too short').max(500).optional(),
  category: z.enum(CATEGORIES).nullable().optional(),
  isActive: z.boolean().optional(),
}).refine((o) => Object.keys(o).length > 0, { message: 'Nothing to update' });

router.get('/tips', asyncHandler(async (req, res) => res.json({ tips: await guide.listTips() })));
router.post('/tips', validate(tipCreateSchema), asyncHandler(async (req, res) =>
  res.status(201).json({ tip: await guide.createTip(req.body) })));
router.patch('/tips/:id', validate(tipUpdateSchema), asyncHandler(async (req, res) =>
  res.json({ tip: await guide.updateTip(idParam(req), req.body) })));
router.delete('/tips/:id', asyncHandler(async (req, res) => res.json(await guide.deleteTip(idParam(req)))));

// ---------- Announcements ----------
const announcementSchema = z.object({
  title: z.string().trim().min(3, 'Title is too short').max(100),
  body: z.string().trim().min(3, 'Message is too short').max(400),
});

router.post('/announcements', validate(announcementSchema), asyncHandler(async (req, res) =>
  res.status(201).json(await announcements.sendAnnouncement(req.user.id, req.body))));

// ---------- Audit log ----------
router.get('/audit', asyncHandler(async (req, res) => res.json(await audit.listAuditLogs(req.query))));

// ---------- Administrator accounts ----------
const adminCreateSchema = z.object({
  name: z.string().trim().min(2).max(100),
  email: z.string().trim().toLowerCase().email().max(255).optional(),
  password: z.string().min(8, 'Password must be at least 8 characters').max(72),
  adminRole: z.enum(ADMIN_ROLES),
  // branch managers only
  username: z.string().trim().toLowerCase().regex(/^[a-z0-9._-]{3,30}$/, 'The username needs 3 to 30 letters, numbers, dots, dashes or underscores').optional(),
  branchLocationId: z.coerce.number().int().positive().optional(),
});
const adminUpdateSchema = z.object({
  adminRole: z.enum(ADMIN_ROLES).optional(),
  isActive: z.boolean().optional(),
  password: z.string().min(8, 'Password must be at least 8 characters').max(72).optional(),
}).refine((o) => Object.keys(o).length > 0, { message: 'Nothing to update' });

router.get('/admins', asyncHandler(async (req, res) => res.json({ admins: await adminAccounts.listAdmins() })));

router.post('/admins', validate(adminCreateSchema), asyncHandler(async (req, res) =>
  res.status(201).json({ admin: await adminAccounts.createAdmin(req.user.id, req.body) })));

router.patch('/admins/:id', validate(adminUpdateSchema), asyncHandler(async (req, res) =>
  res.json({ admin: await adminAccounts.updateAdmin(req.user.id, idParam(req), req.body) })));

// ---------- Reports from residents ----------
router.get('/reports', asyncHandler(async (req, res) => res.json(await moderation.listReports(req.query))));

const resolveSchema = z.object({
  action: z.enum(['dismiss', 'hide', 'delete', 'warn']),
  note: z.string().trim().min(3, 'Please give a reason').max(255).optional(),
});

router.post('/reports/:id/resolve', validate(resolveSchema), asyncHandler(async (req, res) =>
  res.json({ report: await moderation.resolveReport(req.user.id, idParam(req), req.body) })));

// ---------- CSV exports ----------
router.get('/export/:kind', asyncHandler(async (req, res) => {
  const { filename, csv } = await exports_.exportCsv(req.params.kind, req.query);
  res.set('Content-Type', 'text/csv; charset=utf-8');
  res.set('Content-Disposition', `attachment; filename="${filename}"`);
  res.send(`﻿${csv}`); // the byte-order mark makes Excel read the file as UTF-8
}));

// ---------- Warn a resident ----------
router.post('/users/:id/warn', validate(hideSchema), asyncHandler(async (req, res) =>
  res.json({ result: await adminUsers.warnUser(req.user.id, idParam(req), req.body.reason) })));

export default router;
