import meRoutes from './me.routes.js';
import submissionRoutes from './submission.routes.js';
import { Router } from 'express';
import { pool } from '../config/db.js';
import authRoutes from './auth.routes.js';
import adminRoutes from './admin.routes.js';
import rewardRoutes from './reward.routes.js';
import communityRoutes from './community.routes.js';


const router = Router();
router.use('/submissions', submissionRoutes);
router.use('/me',meRoutes);
router.use('/rewards', rewardRoutes);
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