import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../middleware/auth.js';
import { validate } from '../middleware/validate.js';
import { uploadPhoto } from '../middleware/upload.js';
import { communityLimiter } from '../middleware/rateLimit.js';
import { asyncHandler, AppError } from '../utils/error.js';
import * as me from '../services/me.service.js';
import * as review from '../services/review.service.js';
import { pool } from '../config/db.js';
import * as notifications from '../services/notification.service.js';
import * as profiles from '../services/profile.service.js';

const router = Router();
router.use(requireAuth);

router.get('/points', asyncHandler(async (req, res) => res.json(await me.getPoints(req.user.id))));
router.get('/submissions', asyncHandler(async (req, res) =>
  res.json(await me.listSubmissions(req.user.id, req.query))));
// The photo of one of the resident's own submissions (for the History thumbnails)
router.get('/submissions/:id/image', asyncHandler(async (req, res) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id < 1) throw new AppError('Invalid id', 400);
  const [rows] = await pool.query('SELECT 1 FROM submissions WHERE submission_id = ? AND user_id = ?', [id, req.user.id]);
  if (!rows.length) throw new AppError('Submission not found', 404);
  res.set('Content-Type', 'image/jpeg');
  res.set('Cache-Control', 'private, max-age=300');
  res.send(await review.getSubmissionImage(id));
}));
router.get('/impact', asyncHandler(async (req, res) => res.json(await me.getImpact(req.user.id))));
router.get('/redemptions', asyncHandler(async (req, res) =>
  res.json(await me.listRedemptions(req.user.id))));

// ---------- Profile ----------
const profileSchema = z.object({
  name: z.string().trim().min(2).max(100).optional(),
  bio: z.string().trim().max(150).nullable().optional(),
  location: z.string().trim().max(100).nullable().optional(),
  gender: z.enum(['male', 'female', 'other', 'prefer_not_to_say']).nullable().optional(),
  age: z.coerce.number().int().min(13, 'You must be at least 13').max(120).nullable().optional(),
  email: z.string().trim().toLowerCase().email('Enter a valid email').max(255).optional(),
  currentPassword: z.string().min(1).max(72).optional(),
}).refine((o) => Object.keys(o).length > 0, { message: 'Nothing to update' });

router.patch('/profile', communityLimiter, validate(profileSchema), asyncHandler(async (req, res) =>
  res.json({ profile: await profiles.updateProfile(req.user.id, req.body) })));

router.post('/avatar', communityLimiter, uploadPhoto, asyncHandler(async (req, res) => {
  if (!req.file) throw new AppError('Attach a picture in the "photo" field', 400);
  res.json({ profile: await profiles.setAvatar(req.user.id, req.file) });
}));

// ---------- Notifications ----------
router.get('/notifications', asyncHandler(async (req, res) =>
  res.json(await notifications.listNotifications(req.user.id, req.query))));

router.post('/notifications/read-all', asyncHandler(async (req, res) => {
  await notifications.markAllRead(req.user.id);
  res.json({ ok: true });
}));

router.post('/notifications/:id/read', asyncHandler(async (req, res) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id < 1) throw new AppError('Invalid notification id', 400);
  await notifications.markRead(req.user.id, id);
  res.json({ ok: true });
}));

// ---------- Notification preferences ----------
const prefsSchema = z.object({
  reminders: z.boolean().optional(),
  community: z.boolean().optional(),
  announcements: z.boolean().optional(),
}).refine((o) => Object.keys(o).length > 0, { message: 'Nothing to update' });

router.get('/notification-preferences', asyncHandler(async (req, res) =>
  res.json({ preferences: await notifications.getPreferences(req.user.id) })));

router.patch('/notification-preferences', validate(prefsSchema), asyncHandler(async (req, res) =>
  res.json({ preferences: await notifications.updatePreferences(req.user.id, req.body) })));

// ---------- Push device tokens ----------
const tokenSchema = z.object({
  token: z.string().trim().min(20).max(512),
  platform: z.enum(['android', 'web']).default('android'),
});

router.post('/device-token', validate(tokenSchema), asyncHandler(async (req, res) => {
  await notifications.registerDevice(req.user.id, req.body.token, req.body.platform);
  res.json({ ok: true });
}));

router.post('/device-token/remove', validate(z.object({ token: z.string().trim().min(20).max(512) })),
  asyncHandler(async (req, res) => {
    await notifications.removeDevice(req.user.id, req.body.token);
    res.json({ ok: true });
  }));

export default router;
