import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import { asyncHandler } from '../utils/error.js';
import * as me from '../services/me.service.js';

const router = Router();
router.use(requireAuth);

router.get('/impact',asyncHandler(async(req, res) => res.json(await me.getImpact(req.user.id))));
router.get('/points', asyncHandler(async (req, res) => res.json(await me.getPoints(req.user.id))));
router.get('/submissions', asyncHandler(async (req, res) =>
  res.json(await me.listSubmissions(req.user.id, req.query))));
router.get('/redemptions', asyncHandler(async(req, res) =>
  res.json(await me.listRedemptions(req.user.id))));
export default router;