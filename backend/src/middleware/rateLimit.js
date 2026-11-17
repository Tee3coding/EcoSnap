import rateLimit from 'express-rate-limit';

export const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 30,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Too many attempts, please try again later' },
});

// Limits community writes (posts, comments, follows, deletes) per signed-in user
export const communityLimiter = rateLimit({
  windowMs: 5 * 60 * 1000,
  limit: 60,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: (req) => `u${req.user?.id ?? 'anonymous'}`,
  message: { error: 'You are doing that too fast. Please wait a moment.' },
});

// Limits the chat assistant per signed-in user (typed questions also have a daily allowance)
export const chatRouteLimiter = rateLimit({
  windowMs: 5 * 60 * 1000,
  limit: 40,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: (req) => `u${req.user?.id ?? 'anonymous'}`,
  message: { error: 'You are chatting too fast. Please wait a moment.' },
});
