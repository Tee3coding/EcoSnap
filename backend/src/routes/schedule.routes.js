import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../middleware/auth.js';
import { validate } from '../middleware/validate.js';
import { asyncHandler, AppError } from '../utils/error.js';
import { DATE_RE, TIME_RE } from '../utils/schedule.js';
import * as schedules from '../services/schedule.service.js';

// Residents book, change and cancel their own drop-offs
const router = Router();
router.use(requireAuth);

const when = {
  date: z.string().regex(DATE_RE, 'Choose a day'),
  time: z.string().regex(TIME_RE, 'Choose a time'),
};
const createSchema = z.object({
  submissionId: z.coerce.number().int().positive(),
  locationId: z.coerce.number().int().positive(),
  ...when,
});
const changeSchema = z.object({ locationId: z.coerce.number().int().positive().optional(), ...when });

const idParam = (req) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id < 1) throw new AppError('Invalid id', 400);
  return id;
};

router.get('/slots', asyncHandler(async (req, res) => {
  const locationId = Number(req.query.locationId);
  if (!Number.isInteger(locationId) || locationId < 1) throw new AppError('Choose a location', 400);
  res.json(await schedules.listSlots(locationId, String(req.query.date ?? '')));
}));

router.get('/mine', asyncHandler(async (req, res) => res.json({ bookings: await schedules.listMine(req.user.id) })));

router.post('/', validate(createSchema), asyncHandler(async (req, res) =>
  res.status(201).json({ booking: await schedules.createBooking(req.user.id, req.body) })));

router.patch('/:id', validate(changeSchema), asyncHandler(async (req, res) =>
  res.json({ booking: await schedules.rescheduleBooking(req.user.id, idParam(req), req.body) })));

router.post('/:id/cancel', asyncHandler(async (req, res) =>
  res.json({ booking: await schedules.cancelBooking(req.user.id, idParam(req)) })));

export default router;
