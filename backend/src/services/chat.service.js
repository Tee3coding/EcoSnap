import { GoogleGenAI } from '@google/genai';
import { env } from '../config/env.js';
import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { BOOKING } from '../config/constants.js';
import { chatSystemPrompt } from '../prompts/chat.v1.js';
import { cleanHistory, cleanMessage, createMinuteLimiter, describePlace, prettyCategoryName } from '../utils/chat.js';
import { getSettings } from './settings.service.js';
import { listPublic } from './dropoff.service.js';

// The recycling assistant. Two ways to answer:
//  - the quick options are answered from the app's own data (accurate, instant, no Gemini needed)
//  - a typed question goes to Gemini, which is told the real rules and kept to recycling and the app

let client = null;
const gemini = () => (client ??= new GoogleGenAI({ apiKey: env.gemini.apiKey }));

// All of the chat together may start this many Gemini calls a minute (photo checks have their own queue)
export const chatLimiter = createMinuteLimiter(8);

// ---------------------------------------------------------------- the facts both ways of answering use
async function categories() {
  const [rows] = await pool.query(
    `SELECT category_name, points_per_unit FROM waste_categories WHERE is_active = 1 AND points_per_unit > 0 ORDER BY category_id`);
  return rows;
}

const pointsLines = (cats) => cats.map((c) => `- ${prettyCategoryName(c.category_name)}: ${c.points_per_unit} points for each item`);

async function factsText() {
  const settings = await getSettings();
  const cats = await categories();
  return [
    'Points per item:',
    ...pointsLines(cats),
    `A photo the AI is clearly sure about (at least ${Math.round(settings.autoApproveConfidence * 100)}% confident, clear, not contaminated) is approved automatically. Its points are held until a branch confirms the drop-off, within ${BOOKING.HOLD_DAYS} days, or they are lost.`,
    'Any other photo waits for an administrator, who gives the points when approved. A blurry, dark or unclear photo is rejected with a reason.',
    `Residents can send up to ${settings.dailySubmissionCap} photos a day.`,
    `Drop-off booking: after an automatic approval, choose a branch, a day (up to ${BOOKING.DAYS_AHEAD} days ahead) and a ${BOOKING.SLOT_MINUTES}-minute time. A booking can be changed or cancelled up to ${BOOKING.CHANGE_BEFORE_MINUTES / 60} hours before. Missing ${BOOKING.MISS_LIMIT} bookings in ${BOOKING.MISS_WINDOW_DAYS} days pauses new bookings. The branch can change the points when it confirms the items.`,
    `Rewards: spend points in the Rewards tab. A voucher is valid for ${settings.voucherExpiryDays} days and is shown in My vouchers.`,
    'Drop-off locations are in Home, Drop-off. They show opening hours and what each place accepts.',
  ].join('\n');
}

// ---------------------------------------------------------------- quick options
const OPTION_ANSWERS = {
  async points() {
    const settings = await getSettings();
    const cats = await categories();
    return [
      'You earn points for every recyclable item:',
      ...pointsLines(cats),
      '',
      `A clear photo is approved automatically and its points are held until a branch confirms your drop-off (within ${BOOKING.HOLD_DAYS} days). Other photos are checked by an administrator first.`,
      `You can send up to ${settings.dailySubmissionCap} photos a day.`,
    ].join('\n');
  },

  async recycle() {
    const cats = await categories();
    const [tips] = await pool.query(
      `SELECT c.category_name AS category, t.tip_text FROM tips t LEFT JOIN waste_categories c ON c.category_id = t.category_id
       WHERE t.is_active = 1 ORDER BY t.tip_id LIMIT 6`);
    return [
      `These count for points: ${cats.map((c) => prettyCategoryName(c.category_name)).join(', ')}.`,
      '',
      ...(tips.length ? ['Tips:', ...tips.map((t) => `- ${t.tip_text}`)] : []),
      '',
      'Show one item at a time, in good light. You can read more in Profile, Recycling guide.',
    ].join('\n').trim();
  },

  async dropoff(userId, { lat, lng } = {}) {
    const places = await listPublic({ lat, lng });
    if (!places.length) return 'There are no drop-off locations yet. Please check again later.';
    const hasHere = places[0].distanceKm != null;
    return [
      hasHere ? 'The nearest drop-off points:' : 'Some drop-off points (turn on location in the app to see the nearest first):',
      ...places.slice(0, 3).map((p) => `- ${describePlace(p)}`),
      '',
      'Open Home, Drop-off to see them on a map.',
    ].join('\n');
  },

  async photo(userId) {
    const [rows] = await pool.query(
      `SELECT status, rejection_reason FROM submissions WHERE user_id = ? AND status <> 'processing' ORDER BY submission_id DESC LIMIT 3`, [userId]);
    if (!rows.length) {
      return 'You have not sent a photo yet. Tap the scan button, show one item in good light, and send it.';
    }
    const labels = { pending_review: 'waiting for an administrator', auto_approved: 'approved, waiting for your drop-off', approved: 'approved', rejected: 'rejected', expired: 'expired', failed: 'could not be checked' };
    return [
      'Your latest photos:',
      ...rows.map((r) => `- ${labels[r.status] ?? r.status}${r.status === 'rejected' && r.rejection_reason ? `: ${r.rejection_reason}` : ''}`),
      '',
      'Photos are rejected when they are blurry, dark, show more than one kind of item, or do not show a recyclable item. Retake it in daylight with one item filling the frame.',
    ].join('\n');
  },

  async schedule(userId) {
    const [[held]] = await pool.query(
      `SELECT COUNT(*) AS n, COALESCE(SUM(points_held), 0) AS points FROM submissions WHERE user_id = ? AND status = 'auto_approved'`, [userId]);
    return [
      'To book a drop-off:',
      '- Send a photo. If it is approved automatically, tap Schedule drop-off.',
      '- Choose a branch, a day and a time, then confirm.',
      `- Bring the item at that time. The branch confirms it and your points are released.`,
      `You can change or cancel a booking up to ${BOOKING.CHANGE_BEFORE_MINUTES / 60} hours before.`,
      '',
      Number(held.n) > 0
        ? `You have ${held.n} photo${Number(held.n) === 1 ? '' : 's'} waiting for a drop-off, with ${held.points} points on hold. Find them in Recent activity.`
        : 'You have no photos waiting for a drop-off right now.',
    ].join('\n');
  },

  async voucher(userId) {
    const settings = await getSettings();
    const [[u]] = await pool.query('SELECT points_balance FROM users WHERE user_id = ?', [userId]);
    const [rewards] = await pool.query(
      `SELECT reward_name, point_cost FROM rewards WHERE is_active = 1 AND stock_quantity > 0 ORDER BY point_cost ASC LIMIT 3`);
    const balance = Number(u?.points_balance ?? 0);
    return [
      `You have ${balance} points.`,
      'To redeem: open the Rewards tab, choose a reward and confirm. Your voucher appears in My vouchers.',
      `A voucher is valid for ${settings.voucherExpiryDays} days.`,
      ...(rewards.length ? ['', 'Cheapest rewards:', ...rewards.map((r) => `- ${r.reward_name}: ${r.point_cost} points${balance >= r.point_cost ? ' (you can redeem this now)' : ''}`)] : []),
    ].join('\n');
  },
};

export async function answerOption(userId, optionId, where = {}) {
  const make = OPTION_ANSWERS[optionId];
  if (!make) throw new AppError('Unknown option', 400);
  return { reply: await make(userId, where) };
}

// ---------------------------------------------------------------- typed questions
// Counts the message for today, and refuses it once the daily allowance is used
async function takeDaily(userId, cap) {
  const [[row]] = await pool.query('SELECT messages FROM chat_usage WHERE user_id = ? AND day = CURDATE()', [userId]);
  if (Number(row?.messages ?? 0) >= cap) {
    throw new AppError(`You have used your ${cap} questions for today. The quick options still work, and you can ask again tomorrow.`, 429);
  }
  await pool.query(
    'INSERT INTO chat_usage (user_id, day, messages) VALUES (?, CURDATE(), 1) ON DUPLICATE KEY UPDATE messages = messages + 1', [userId]);
  return Number(row?.messages ?? 0) + 1;
}

const refundDaily = (userId) =>
  pool.query('UPDATE chat_usage SET messages = GREATEST(messages - 1, 0) WHERE user_id = ? AND day = CURDATE()', [userId]).catch(() => {});

export async function askAssistant(userId, { message, history } = {}) {
  const text = cleanMessage(message);
  const settings = await getSettings();
  const used = await takeDaily(userId, settings.dailyChatCap);

  if (!chatLimiter.tryTake()) {
    await refundDaily(userId);
    throw new AppError('The assistant is busy right now. Try again in a minute, or use one of the quick options.', 429);
  }

  try {
    const res = await gemini().models.generateContent({
      model: env.gemini.model,
      contents: [...cleanHistory(history), { role: 'user', parts: [{ text }] }],
      config: { systemInstruction: chatSystemPrompt(await factsText()), maxOutputTokens: 400, temperature: 0.4 },
    });
    const reply = String(res.text ?? '').trim();
    if (!reply) throw new Error('empty answer');
    return { reply: reply.slice(0, 1500), remaining: Math.max(0, settings.dailyChatCap - used) };
  } catch (err) {
    console.error('Assistant failed:', String(err.message).slice(0, 200));
    await refundDaily(userId); // a failed answer does not use up a question
    throw new AppError('The assistant is not available right now. You can still use the quick options.', 503);
  }
}
