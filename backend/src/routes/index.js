import meRoutes from './me.routes.js';
import submissionRoutes from './submission.routes.js';
import scheduleRoutes from './schedule.routes.js';
import chatRoutes from './chat.routes.js';
import { Router } from 'express';
import { pool } from '../config/db.js';
import authRoutes from './auth.routes.js';
import adminRoutes from './admin.routes.js';
import rewardRoutes from './reward.routes.js';
import communityRoutes from './community.routes.js';
import { requireAuth } from '../middleware/auth.js';
import { asyncHandler } from '../utils/error.js';
import { getGuide } from '../services/guide.service.js';
import * as dropoff from '../services/dropoff.service.js';

const router = Router();
router.use('/submissions', submissionRoutes);
router.use('/schedules', scheduleRoutes);
router.use('/chat', chatRoutes);
router.use('/me',meRoutes);
router.use('/rewards', rewardRoutes);
// Recycling guide: what each category is worth, plus tips (any signed-in user)
router.get('/guide', requireAuth, asyncHandler(async (req, res) => res.json(await getGuide())));
// Drop-off points for residents; ?lat=&lng= adds distances and sorts nearest first
router.get('/locations', requireAuth, asyncHandler(async (req, res) =>
  res.json({ locations: await dropoff.listPublic(req.query) })));
router.get('/locations/:id', requireAuth, asyncHandler(async (req, res) =>
  res.json({ location: await dropoff.getPublic(Number(req.params.id), req.query) })));
router.get('/health', async (req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'ok', db: 'connected' });
  } catch (err) {
    res.status(500).json({ status: 'error', db: 'disconnected', message: err.message });
  }
});

router.use('/auth', authRoutes);
router.use('/admin', adminRoutes);
router.use('/community',communityRoutes);

export default router;