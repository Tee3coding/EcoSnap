//review, rewards, users, analytics
import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import { requireRole } from '../middleware/roles.js';
import * as analytics from '../services/analytics.service.js';
import { asyncHandler } from '../utils/error.js';

const router = Router();
router.use(requireAuth, requireRole('admin'));

router.get('/ping', (req, res) => res.json({ message: 'admin ok' }));
router.get('/stats', asyncHandler(async (req, res) => {
  res.json(await analytics.getDashboardStats());
}));

export default router;