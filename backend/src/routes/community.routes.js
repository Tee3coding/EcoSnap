import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../middleware/auth.js';
import { requireRole } from '../middleware/roles.js';
import { validate } from '../middleware/validate.js';
import { uploadPhoto } from '../middleware/upload.js';
import { communityLimiter } from '../middleware/rateLimit.js';
import { asyncHandler, AppError } from '../utils/error.js';
import * as community from '../services/community.service.js';
import * as follows from '../services/follow.service.js';
import * as profiles from '../services/profile.service.js';
import * as social from '../services/social.service.js';
import * as leaderboard from '../services/leaderboard.service.js';

const router = Router();
router.use(requireAuth, requireRole('user')); // the community is for residents

const idParam = (req) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id < 1) throw new AppError('Invalid id', 400);
  return id;
};

// ---------- Posts ----------
router.get('/posts', asyncHandler(async (req, res) =>
  res.json(await community.listFeed(req.user.id, req.query))));

// Multipart with an optional "photo" file and a "content" text field, or plain JSON { content }
router.post('/posts', communityLimiter, uploadPhoto, asyncHandler(async (req, res) =>
  res.status(201).json({ post: await community.createPost(req.user.id, req.file, req.body?.content) })));

router.get('/trending', asyncHandler(async (req, res) =>
  res.json({ hashtags: await community.trendingHashtags(req.query.limit) })));

router.get('/posts/:id', asyncHandler(async (req, res) =>
  res.json({ post: await community.getPost(req.user.id, idParam(req)) })));

// Multipart (text "content", optional "photo" file, optional "removeImage"=true) or plain JSON
router.patch('/posts/:id', communityLimiter, uploadPhoto, asyncHandler(async (req, res) => {
  const body = req.body ?? {};
  if (body.content !== undefined && typeof body.content !== 'string') throw new AppError('Invalid content', 400);
  const removeImage = body.removeImage === true || body.removeImage === 'true';
  res.json({
    post: await community.editPost(req.user.id, idParam(req), { content: body.content, file: req.file, removeImage }),
  });
}));

router.delete('/posts/:id', communityLimiter, asyncHandler(async (req, res) =>
  res.json(await community.deletePost(req.user.id, idParam(req)))));

// ---------- Comments and replies ----------
const commentSchema = z.object({
  content: z.string().trim().min(1, 'Write a comment first').max(1000),
  parentId: z.coerce.number().int().positive().nullish(),
});

router.get('/posts/:id/comments', asyncHandler(async (req, res) =>
  res.json(await community.listComments(req.user.id, idParam(req)))));

router.post('/posts/:id/comments', communityLimiter, validate(commentSchema), asyncHandler(async (req, res) =>
  res.status(201).json({ comment: await community.addComment(req.user.id, idParam(req), req.body) })));

router.patch('/comments/:id', communityLimiter,
  validate(z.object({ content: z.string().trim().min(1, 'Write a comment first').max(1000) })),
  asyncHandler(async (req, res) =>
    res.json({ comment: await community.editComment(req.user.id, idParam(req), req.body.content) })));

router.delete('/comments/:id', communityLimiter, asyncHandler(async (req, res) =>
  res.json(await community.deleteComment(req.user.id, idParam(req)))));

// ---------- Likes ----------
router.post('/posts/:id/like', communityLimiter, asyncHandler(async (req, res) =>
  res.json(await social.setPostLike(req.user.id, idParam(req), true))));

router.post('/posts/:id/unlike', communityLimiter, asyncHandler(async (req, res) =>
  res.json(await social.setPostLike(req.user.id, idParam(req), false))));

router.post('/comments/:id/like', communityLimiter, asyncHandler(async (req, res) =>
  res.json(await social.setCommentLike(req.user.id, idParam(req), true))));

router.post('/comments/:id/unlike', communityLimiter, asyncHandler(async (req, res) =>
  res.json(await social.setCommentLike(req.user.id, idParam(req), false))));

// ---------- Reports ----------
const reportSchema = z.object({
  targetType: z.enum(['post', 'comment', 'user']),
  targetId: z.coerce.number().int().positive(),
  reason: z.string().trim().min(3, 'Please say what is wrong').max(255),
});

router.post('/reports', communityLimiter, validate(reportSchema), asyncHandler(async (req, res) =>
  res.status(201).json(await social.createReport(req.user.id, req.body))));

// ---------- Blocking ----------
router.get('/blocked', asyncHandler(async (req, res) =>
  res.json({ items: await social.listBlocked(req.user.id) })));

router.post('/users/:id/block', communityLimiter, asyncHandler(async (req, res) =>
  res.json(await social.block(req.user.id, idParam(req)))));

router.post('/users/:id/unblock', communityLimiter, asyncHandler(async (req, res) =>
  res.json(await social.unblock(req.user.id, idParam(req)))));

// ---------- Leaderboard ----------
router.get('/leaderboard', asyncHandler(async (req, res) =>
  res.json(await leaderboard.getLeaderboard(req.user.id, req.query))));

// ---------- People ----------
router.get('/users', asyncHandler(async (req, res) =>
  res.json(await profiles.searchUsers(req.user.id, req.query.search))));

router.get('/users/:id', asyncHandler(async (req, res) =>
  res.json({ profile: await profiles.getProfile(req.user.id, idParam(req)) })));

router.get('/users/:id/posts', asyncHandler(async (req, res) =>
  res.json(await community.listUserPosts(req.user.id, idParam(req), req.query))));

router.get('/users/:id/followers', asyncHandler(async (req, res) =>
  res.json(await follows.listFollowers(req.user.id, idParam(req), req.query))));

router.get('/users/:id/following', asyncHandler(async (req, res) =>
  res.json(await follows.listFollowing(req.user.id, idParam(req), req.query))));

router.post('/users/:id/follow', communityLimiter, asyncHandler(async (req, res) =>
  res.json(await follows.follow(req.user.id, idParam(req)))));

router.post('/users/:id/unfollow', communityLimiter, asyncHandler(async (req, res) =>
  res.json(await follows.unfollow(req.user.id, idParam(req)))));

export default router;
