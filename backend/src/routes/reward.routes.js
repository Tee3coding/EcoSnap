import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import { requireRole } from '../middleware/roles.js';
import { asyncHandler, AppError } from '../utils/error.js';
import * as rewards from '../services/reward.service.js';

const router = Router();
router.use(requireAuth, requireRole('user'));

router.get('/', asyncHandler(async (req, res) =>
  res.json(await rewards.listRewards(req.user.id))));

router.post('/:id/redeem', asyncHandler(async (req, res) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id < 1) throw new AppError('Invalid reward id', 400);
  res.status(201).json({ redemption: await rewards.redeemReward(req.user.id, id) });
}));

export default router;