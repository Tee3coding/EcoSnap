import { Router } from 'express';
import { z } from 'zod';
import { validate } from '../middleware/validate.js';
import { requireAuth } from '../middleware/auth.js';
import { authLimiter } from '../middleware/rateLimit.js';
import { asyncHandler } from '../utils/error.js';
import * as auth from '../services/auth.service.js';

const router = Router();

const registerSchema = z.object({
  name: z.string().trim().min(2).max(100),
  email: z.string().trim().toLowerCase().email().max(255),
  password: z.string().min(8, 'Password must be at least 8 characters').max(72),
});

const loginSchema = z.object({
  email: z.string().trim().toLowerCase().email(),
  password: z.string().min(1),
});

router.post('/register', authLimiter, validate(registerSchema),
  asyncHandler(async (req, res) => res.status(201).json(await auth.register(req.body))));

router.post('/login', authLimiter, validate(loginSchema),
  asyncHandler(async (req, res) => res.json(await auth.login(req.body))));

router.get('/me', requireAuth,
  asyncHandler(async (req, res) => res.json({ user: await auth.getMe(req.user.id) })));

export default router;