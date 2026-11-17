import { GoogleGenAI } from '@google/genai';
import { env } from '../config/env.js';
import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { BOOKING } from '../config/constants.js';
import { chatSystemPrompt } from '../prompts/chat.v1.js';
import {
  ACTIONS, OPTION_EXTRAS, cleanHistory, cleanMessage, createMinuteLimiter, createUserLimiter, describePlace,
  finalizeAssistantReply, matchFaqs, matchOption, parseAssistantJson, parseKeywords, personalIntents, prettyCategoryName,
} from '../utils/chat.js';
import { getSettings } from './settings.service.js';
import { listPublic } from './dropoff.service.js';

// The recycling assistant. Two ways to answer:
//  - the quick options are answered from the app's own data (accurate, instant, no Gemini needed)
//  - a typed question goes to Gemini, which is told the real rules and kept to recycling and the app
// If Gemini cannot answer, the closest FAQ entry or quick option is used instead.

let client = null;
const gemini = () => (client ??= new GoogleGenAI({ apiKey: env.gemini.apiKey }));

export const chatConfig = { timeoutMs: 15_000, retryDelayMs: 1000 };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// The chat together may start this many Gemini calls a minute (photo checks have their own queue),
// and each resident may ask this many typed questions a minute.
export const chatLimiter = createMinuteLimiter(8);
export const userLimiter = createUserLimiter(5);

// ---------------------------------------------------------------- the facts both ways of answering use
async function categories() {
  const [rows] = await pool.query(
    `SELECT category_name, points_per_unit FROM waste_categories WHERE is_active = 1 AND points_per_unit > 0 ORDER BY category_id`);
  return rows;
}

const pointsLines = (cats) => cats.map((c) => `- ${prettyCategoryName(c.category_name)}: ${c.points_per_unit} points for each item`);

async function activeFaqs() {
  const [rows] = await pool.query('SELECT faq_id, question, answer, keywords FROM chat_faq WHERE is_active = 1');
  return rows.map((r) => ({ id: r.faq_id, question: r.question, answer: r.answer, keywords: parseKeywords(r.keywords) }));
}

// What the resident has, for a question about themselves ("how many points do I have?"). Only their own
// non-sensitive data, and only the parts the question is about. No email, name or address.
async function personalText(userId, intents) {
  const out = [];
  if (intents.has('points')) {
    const [[u]] = await pool.query('SELECT points_balance FROM users WHERE user_id = ?', [userId]);
    const [[h]] = await pool.query(`SELECT COALESCE(SUM(points_held), 0) AS held FROM submissions WHERE user_id = ? AND status = 'auto_approved'`, [userId]);
    out.push(`Points balance: ${Number(u?.points_balance ?? 0)}. Points on hold until a drop-off is confirmed: ${Number(h?.held ?? 0)}.`);
  }
  if (intents.has('bookings')) {
    const [rows] = await pool.query(
      `SELECT DATE_FORMAT(s.slot_start, '%a %e %b %H:%i') AS at, l.name FROM schedules s JOIN drop_off_locations l ON l.location_id = s.location_id
       WHERE s.user_id = ? AND s.status = 'scheduled' AND s.slot_start >= NOW() ORDER BY s.slot_start LIMIT 3`, [userId]);
    out.push(rows.length ? `Upcoming drop-off bookings: ${rows.map((r) => `${r.name} on ${r.at}`).join('; ')}.` : 'Upcoming drop-off bookings: none.');
  }
  if (intents.has('vouchers')) {
    const [rows] = await pool.query(
      `SELECT w.reward_name, DATE_FORMAT(r.expires_at, '%e %b') AS expires FROM redemptions r JOIN rewards w ON w.reward_id = r.reward_id
       WHERE r.user_id = ? AND r.status = 'issued' AND (r.expires_at IS NULL OR r.expires_at > NOW()) ORDER BY r.expires_at LIMIT 5`, [userId]);
    out.push(rows.length ? `Unused vouchers: ${rows.map((r) => `${r.reward_name}${r.expires ? ` (expires ${r.expires})` : ''}`).join('; ')}.` : 'Unused vouchers: none.');
  }
  if (intents.has('photos')) {
    const [rows] = await pool.query(
      `SELECT status, rejection_reason FROM submissions WHERE user_id = ? AND status <> 'processing' ORDER BY submission_id DESC LIMIT 3`, [userId]);
    out.push(rows.length ? `Latest photos: ${rows.map((r) => `${r.status}${r.rejection_reason ? ` (${r.rejection_reason})` : ''}`).join('; ')}.` : 'Latest photos: none sent yet.');
  }
  return out.join('\n');
}

async function factsText(message, userId) {
  const settings = await getSettings();
  const cats = await categories();
  const parts = [
    'Points per item:',
    ...pointsLines(cats),
    `A photo the AI is clearly sure about (at least ${Math.round(settings.autoApproveConfidence * 100)}% confident, clear, not contaminated) is approved automatically. Its points are held until a branch confirms the drop-off, within ${BOOKING.HOLD_DAYS} days, or they are lost.`,
    'Any other photo waits for an administrator, who gives the points when approved. A blurry, dark or unclear photo is rejected with a reason.',
    `Residents can send up to ${settings.dailySubmissionCap} photos a day.`,
    `Drop-off booking: after an automatic approval, choose a branch, a day (up to ${BOOKING.DAYS_AHEAD} days ahead) and a ${BOOKING.SLOT_MINUTES}-minute time. A booking can be changed or cancelled up to ${BOOKING.CHANGE_BEFORE_MINUTES / 60} hours before. Missing ${BOOKING.MISS_LIMIT} bookings in ${BOOKING.MISS_WINDOW_DAYS} days pauses new bookings. The branch can change the points when it confirms the items.`,
    `Rewards: spend points in the Rewards tab. A voucher is valid for ${settings.voucherExpiryDays} days and is shown in My vouchers.`,
    'Drop-off locations are in Home, Drop-off. They show opening hours and what each place accepts.',
  ];

  // answers written by the EcoSnap team that fit this question
  let faqText = '';
  for (const f of matchFaqs(message, await activeFaqs(), 5)) {
    const line = `- ${f.question}: ${f.answer}`;
    if (faqText.length + line.length > 2500) break;
    faqText += `${faqText ? '\n' : ''}${line}`;
  }
  if (faqText) parts.push('', 'Answers from the EcoSnap team (use them when they fit the question):', faqText);

  const intents = personalIntents(message);
  if (intents.size) parts.push('', 'About this resident (use only to answer their question about themselves):', await personalText(userId, intents));
  return parts.join('\n');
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
      '- Bring the item at that time. The branch confirms it and your points are released.',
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
  return { reply: await make(userId, where), ...OPTION_EXTRAS[optionId], kind: 'option' };
}

// ---------------------------------------------------------------- when Gemini cannot answer
// The closest FAQ entry, then the closest quick option; null when nothing fits
const PERSONAL_ACTIONS = { points: 'rewards', bookings: 'history', vouchers: 'vouchers', photos: 'history' };

async function fallbackAnswer(userId, text, notice) {
  try {
    // a question about the resident's own points, bookings, vouchers or photos is answered from their data
    const intents = personalIntents(text);
    if (intents.size) {
      const mine = await personalText(userId, intents);
      const actions = [...new Set([...intents].map((i) => PERSONAL_ACTIONS[i]))];
      if (mine) return { reply: mine, actions, kind: 'fallback', fallback: true, notice };
    }
    const [faq] = matchFaqs(text, await activeFaqs(), 1);
    if (faq) return { reply: faq.answer, actions: [], kind: 'fallback', fallback: true, notice };
    const option = matchOption(text);
    if (option) return { ...(await answerOption(userId, option)), kind: 'fallback', fallback: true, notice };
  } catch (err) {
    console.error('Assistant fallback failed:', String(err.message).slice(0, 200));
  }
  return null;
}

// ---------------------------------------------------------------- typed questions
// A call to Gemini that gives up after 15 seconds
async function callGemini(facts, contents) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), chatConfig.timeoutMs);
  try {
    return await gemini().models.generateContent({
      model: env.gemini.model,
      contents,
      config: {
        systemInstruction: chatSystemPrompt(facts),
        maxOutputTokens: 600,
        temperature: 0.4,
        responseMimeType: 'application/json',
        responseSchema: {
          type: 'OBJECT',
          properties: {
            answer: { type: 'STRING' },
            on_topic: { type: 'BOOLEAN' },
            actions: { type: 'ARRAY', items: { type: 'STRING', enum: ACTIONS } },
          },
          required: ['answer', 'on_topic'],
        },
        abortSignal: controller.signal,
      },
    });
  } catch (err) {
    if (controller.signal.aborted) err.timeout = true;
    throw err;
  } finally {
    clearTimeout(timer);
  }
}

const retryable = (err) => err.timeout === true || [429, 500, 503].includes(err.status ?? err.code);

// Asks Gemini and checks the answer (used by the chat and by the guard test script).
// A busy or slow Gemini is tried once more.
export async function generateStructured({ facts, history, message }) {
  const contents = [...cleanHistory(history), { role: 'user', parts: [{ text: message }] }];
  let res;
  try {
    res = await callGemini(facts, contents);
  } catch (err) {
    if (!retryable(err) || !chatLimiter.tryTake()) throw err;
    await sleep(chatConfig.retryDelayMs);
    res = await callGemini(facts, contents);
  }
  const text = String(res.text ?? '').trim();
  if (!text) throw new Error('empty answer');
  const parsed = parseAssistantJson(text);
  const out = finalizeAssistantReply(parsed ?? { answer: text, on_topic: true });
  if (!out.reply) throw new Error('empty answer');
  return out;
}

// Counts the question for today, and refuses it once the daily allowance is used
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

const BUSY = 'The assistant is busy, so here is the closest answer:';

export async function askAssistant(userId, { message, history } = {}) {
  const text = cleanMessage(message);

  const fast = userLimiter.tryTake(userId);
  if (!fast.ok) throw new AppError(`You are asking too fast. Try again in ${fast.retryAfter} seconds.`, 429);

  const settings = await getSettings();
  let used;
  try {
    used = await takeDaily(userId, settings.dailyChatCap);
  } catch (err) {
    if (err.status === 429) {
      const fb = await fallbackAnswer(userId, text, 'You have used your typed questions for today, so here is the closest answer:');
      if (fb) return { ...fb, remaining: 0 };
    }
    throw err;
  }

  if (!chatLimiter.tryTake()) {
    await refundDaily(userId);
    const fb = await fallbackAnswer(userId, text, BUSY);
    if (fb) return { ...fb, remaining: Math.max(0, settings.dailyChatCap - used + 1) };
    throw new AppError('The assistant is busy right now. Try again in a minute, or use one of the quick options.', 429);
  }

  try {
    const out = await generateStructured({ facts: await factsText(text, userId), history, message: text });
    return { ...out, remaining: Math.max(0, settings.dailyChatCap - used) };
  } catch (err) {
    console.error('Assistant failed:', String(err.message).slice(0, 200));
    await refundDaily(userId); // a failed answer does not use up a question
    const fb = await fallbackAnswer(userId, text, BUSY);
    if (fb) return { ...fb, remaining: Math.max(0, settings.dailyChatCap - used + 1) };
    throw new AppError('The assistant is not available right now. You can still use the quick options.', 503);
  }
}

// ---------------------------------------------------------------- thumbs
// Only the rating and a comment the resident chose to write. Typed questions are never stored.
export async function saveFeedback(userId, { rating, comment }) {
  const text = rating === 'down' ? String(comment ?? '').replace(/\s+/g, ' ').trim().slice(0, 300) : '';
  await pool.query('INSERT INTO chat_feedback (user_id, rating, comment) VALUES (?, ?, ?)', [userId, rating, text || null]);
  return { ok: true };
}

// Feedback is kept for one day only
export async function purgeOldFeedback() {
  const [res] = await pool.query('DELETE FROM chat_feedback WHERE created_at < DATE_SUB(NOW(), INTERVAL 1 DAY)');
  return res.affectedRows ?? 0;
}

export { parseKeywords };
