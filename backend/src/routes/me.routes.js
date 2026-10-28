import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../middleware/auth.js';
import { validate } from '../middleware/validate.js';
import { asyncHandler, AppError } from '../utils/error.js';
import * as me from '../services/me.service.js';
import * as notifications from '../services/notification.service.js';

const router = Router();
router.use(requireAuth);

router.get('/points', asyncHandler(async (req, res) => res.json(await me.getPoints(req.user.id))));
router.get('/submissions', asyncHandler(async (req, res) =>
  res.json(await me.listSubmissions(req.user.id, req.query))));
router.get('/impact', asyncHandler(async (req, res) => res.json(await me.getImpact(req.user.id))));
router.get('/redemptions', asyncHandler(async (req, res) =>
  res.json(await me.listRedemptions(req.user.id))));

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