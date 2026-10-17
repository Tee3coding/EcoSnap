//review, rewards, users, analytics
import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import { requireRole } from '../middleware/roles.js';

const router = Router();
router.use(requireAuth, requireRole('admin'));

router.get('/ping', (req, res) => res.json({ message: 'admin ok' }));

export default router;