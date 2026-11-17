import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../middleware/auth.js';
import { requireRole } from '../middleware/roles.js';
import { validate } from '../middleware/validate.js';
import { chatRouteLimiter } from '../middleware/rateLimit.js';
import { asyncHandler } from '../utils/error.js';
import { MAX_MESSAGE, OPTIONS, OPTION_IDS } from '../utils/chat.js';
import * as chat from '../services/chat.service.js';

// The recycling assistant. Residents only: administrators and branch managers do not get it.
const router = Router();
router.use(requireAuth, requireRole('user'), chatRouteLimiter);

const optionSchema = z.object({
  optionId: z.enum(OPTION_IDS),
  lat: z.coerce.number().min(-90).max(90).optional(),
  lng: z.coerce.number().min(-180).max(180).optional(),
});

const messageSchema = z.object({
  message: z.string().trim().min(1, 'Type a question first').max(MAX_MESSAGE, `Keep it under ${MAX_MESSAGE} characters`),
  history: z.array(z.object({ role: z.enum(['user', 'bot']), text: z.string().max(2000) })).max(30).optional(),
});

const feedbackSchema = z.object({
  rating: z.enum(['up', 'down']),
  comment: z.string().trim().max(300).optional(),
});

router.post('/feedback', validate(feedbackSchema), asyncHandler(async (req, res) =>
  res.json(await chat.saveFeedback(req.user.id, req.body))));

router.get('/options', (req, res) => res.json({ options: OPTIONS }));

router.post('/option', validate(optionSchema), asyncHandler(async (req, res) =>
  res.json(await chat.answerOption(req.user.id, req.body.optionId, { lat: req.body.lat, lng: req.body.lng }))));

router.post('/message', validate(messageSchema), asyncHandler(async (req, res) =>
  res.json(await chat.askAssistant(req.user.id, req.body))));

export default router;
