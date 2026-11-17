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

// "email" can also be a branch manager's username
const loginSchema = z.object({
  email: z.string().trim().toLowerCase().min(1).max(255),
  password: z.string().min(1),
});

router.post('/register', authLimiter, validate(registerSchema),
  asyncHandler(async (req, res) => res.status(201).json(await auth.register(req.body))));

router.post('/login', authLimiter, validate(loginSchema),
  asyncHandler(async (req, res) => res.json(await auth.login({ ...req.body, client: req.get('x-client') }))));

router.get('/me', requireAuth,
  asyncHandler(async (req, res) => res.json({ user: await auth.getMe(req.user.id) })));

// ---------- Confirm email ----------
const verifySchema = z.object({
  email: z.string().trim().toLowerCase().email(),
  code: z.string().trim().regex(/^\d{6}$/, 'The code has 6 digits'),
});

router.post('/verify-email', authLimiter, validate(verifySchema),
  asyncHandler(async (req, res) => res.json(await auth.verifyEmail(req.body))));

router.post('/resend-verification', authLimiter, validate(z.object({ email: z.string().trim().toLowerCase().email() })),
  asyncHandler(async (req, res) => {
    await auth.resendVerification(req.body.email);
    res.json({ message: 'If that email is waiting to be confirmed, a new code has been sent.' });
  }));

// ---------- Forgot password ----------
const forgotSchema = z.object({ email: z.string().trim().toLowerCase().email() });
const resetSchema = z.object({
  email: z.string().trim().toLowerCase().email(),
  code: z.string().trim().regex(/^\d{6}$/, 'The code has 6 digits'),
  newPassword: z.string().min(8, 'Password must be at least 8 characters').max(72),
});

router.post('/forgot-password', authLimiter, validate(forgotSchema), asyncHandler(async (req, res) => {
  await auth.requestPasswordReset(req.body.email);
  res.json({ message: 'If that email is registered, a reset code has been sent.' });
}));

router.post('/verify-reset-code', authLimiter, validate(resetSchema.pick({ email: true, code: true })),
  asyncHandler(async (req, res) => res.json(await auth.verifyResetCode(req.body))));

router.post('/reset-password', authLimiter, validate(resetSchema),
  asyncHandler(async (req, res) => res.json(await auth.resetPassword(req.body))));

export default router;