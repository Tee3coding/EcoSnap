import { AppError } from './error.js';

export const OPTIONS = [
  { id: 'points', label: 'How do points work?' },
  { id: 'recycle', label: 'What can I recycle?' },
  { id: 'dropoff', label: 'Nearest drop-off' },
  { id: 'photo', label: 'Why was my photo rejected?' },
  { id: 'schedule', label: 'How do I book a drop-off?' },
  { id: 'voucher', label: 'How do I redeem a reward?' },
];
export const OPTION_IDS = OPTIONS.map((o) => o.id);

export const ACTIONS = ['dropoff', 'rewards', 'vouchers', 'history', 'guide', 'scan'];

export const OPTION_EXTRAS = {
  points: { actions: ['guide'] },
  recycle: { actions: ['guide'] },
  dropoff: { actions: ['dropoff'] },
  photo: { actions: ['history', 'scan'] },
  schedule: { actions: ['history'] },
  voucher: { actions: ['rewards', 'vouchers'] },
};

export const REFUSAL =
  'I can only help with recycling and EcoSnap. If you have questions about sorting waste, scanning items, earning points, or dropping off recyclables, just let me know.';

export const MAX_MESSAGE = 500;
export const MAX_HISTORY = 8;
const MAX_HISTORY_TEXT = 600;
const MAX_ANSWER = 700;

export function cleanMessage(text) {
  const t = String(text ?? '').replace(/\s+/g, ' ').trim();
  if (!t) throw new AppError('Type a question first', 400);
  return t.slice(0, MAX_MESSAGE);
}

export function cleanHistory(history) {
  if (!Array.isArray(history)) return [];
  return history
    .filter((h) => h && (h.role === 'user' || h.role === 'bot') && typeof h.text === 'string' && h.text.trim())
    .slice(-MAX_HISTORY)
    .map((h) => ({ role: h.role === 'bot' ? 'model' : 'user', parts: [{ text: h.text.replace(/\s+/g, ' ').trim().slice(0, MAX_HISTORY_TEXT) }] }));
}

export function createMinuteLimiter(max, now = () => Date.now()) {
  let stamps = [];
  return {
    tryTake() {
      const t = now();
      stamps = stamps.filter((s) => t - s < 60_000);
      if (stamps.length >= max) return false;
      stamps.push(t);
      return true;
    },
    reset() { stamps = []; },
  };
}

export function createUserLimiter(max, now = () => Date.now()) {
  const seen = new Map();
  return {
    tryTake(userId) {
      const t = now();
      const stamps = (seen.get(userId) ?? []).filter((s) => t - s < 60_000);
      if (stamps.length >= max) {
        seen.set(userId, stamps);
        return { ok: false, retryAfter: Math.max(1, Math.ceil((60_000 - (t - stamps[0])) / 1000)) };
      }
      stamps.push(t);
      seen.set(userId, stamps);
      if (seen.size > 5000) for (const [k, v] of seen) if (!v.some((s) => t - s < 60_000)) seen.delete(k);
      return { ok: true };
    },
    reset() { seen.clear(); },
  };
}

export function normalizeText(s) {
  return String(s ?? '').toLowerCase().replace(/[^\p{L}\p{N}\s]/gu, ' ').replace(/\s+/g, ' ').trim();
}

export function parseKeywords(input) {
  const list = Array.isArray(input) ? input : String(input ?? '').split(',');
  return [...new Set(list.map((k) => String(k).replace(/,/g, ' ').replace(/\s+/g, ' ').trim().toLowerCase().slice(0, 30)).filter(Boolean))].slice(0, 12);
}

const escapeRe = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

export function keywordHits(message, keywords) {
  const text = normalizeText(message);
  const matched = [];
  for (const raw of keywords) {
    const k = normalizeText(raw);
    if (!k) continue;
    const ascii = /^[\x20-\x7e]+$/.test(k);
    if (ascii ? new RegExp(`(^|\\s)${escapeRe(k)}`).test(text) : text.includes(k)) matched.push(k);
  }
  return matched.filter((k) => !matched.some((o) => o !== k && o.startsWith(k))).length;
}

const words = (s) => normalizeText(s).split(' ').filter((w) => w.length >= 3);

export function matchFaqs(message, faqs, limit = 5) {
  const mine = new Set(words(message));
  return faqs
    .map((f) => {
      const hits = keywordHits(message, f.keywords ?? []);
      const qw = words(f.question);
      const overlap = qw.length ? qw.filter((w) => mine.has(w)).length / qw.length : 0;
      return { f, hits, overlap, score: hits * 2 + overlap };
    })
    .filter((x) => x.hits >= 1 || x.overlap >= 0.6)
    .sort((a, b) => b.score - a.score)
    .slice(0, limit)
    .map((x) => x.f);
}

const OPTION_KEYWORDS = {
  points: ['point', 'balance', 'mata', 'poin', '积分', '分数', '点数'],
  recycle: ['recycl', 'sort', 'kitar semula', 'kitar', 'boleh dikitar', '回收', '分类'],
  dropoff: ['drop off', 'dropoff', 'drop-off', 'location', 'nearest', 'tempat', 'lokasi', '地点', '附近', '哪里'],
  photo: ['reject', 'photo', 'picture', 'gambar', 'ditolak', '照片', '拒绝', '被拒'],
  schedule: ['book', 'schedule', 'tempah', 'janji temu', '预约', '预订'],
  voucher: ['voucher', 'redeem', 'reward', 'baucar', 'tebus', 'hadiah', '兑换', '奖励', '优惠券'],
};

export function matchOption(message) {
  let best = null;
  let bestHits = 0;
  for (const [id, kws] of Object.entries(OPTION_KEYWORDS)) {
    const hits = keywordHits(message, kws);
    if (hits > bestHits) { best = id; bestHits = hits; }
  }
  return best;
}

export function personalIntents(message) {
  const t = normalizeText(message);
  const english = /\b(i|ive|my|mine|me)\b/.test(t) && /\b(my|mine|have|got|own|left|balance|how many|how much|what is|whats|when is|status|current|total)\b/.test(t);
  const malay = /\b(saya|aku)\b/.test(t);
  const chinese = /我/.test(t);
  const out = new Set();
  if (!english && !malay && !chinese) return out;
  if (/\b(points?|balance)\b|\b(mata|poin|baki)\b|积分|分数|点数/u.test(t)) out.add('points');
  if (/\b(bookings?|appointments?|schedules?)\b|\btempahan\b|预约|预订/u.test(t)) out.add('bookings');
  if (/\b(vouchers?|rewards?|codes?)\b|\bbaucar\b|优惠券|兑换券|代金券/u.test(t)) out.add('vouchers');
  if (/\b(photos?|pictures?|submissions?|scans?)\b|\bgambar\b|照片|图片/u.test(t)) out.add('photos');
  return out;
}

export function parseAssistantJson(text) {
  try {
    const raw = String(text ?? '').trim().replace(/^```(?:json)?\s*|\s*```$/g, '');
    const obj = JSON.parse(raw);
    return obj && typeof obj === 'object' && typeof obj.answer === 'string' ? obj : null;
  } catch {
    return null;
  }
}

export function finalizeAssistantReply(parsed) {
  if (parsed?.on_topic === false) return { reply: REFUSAL, actions: [], kind: 'refusal' };
  const reply = String(parsed?.answer ?? '').replace(/https?:\/\/\S+/g, '').replace(/[*_`#]+/g, '').replace(/[ \t]{2,}/g, ' ').replace(/[ \t]+\n/g, '\n').trim().slice(0, MAX_ANSWER);
  const actions = [...new Set((Array.isArray(parsed?.actions) ? parsed.actions : []).filter((a) => ACTIONS.includes(a)))].slice(0, 2);
  return { reply, actions, kind: 'ai' };
}

const pretty = (c) => (c === 'ewaste' ? 'E-waste' : c.charAt(0).toUpperCase() + c.slice(1));
export const prettyCategoryName = pretty;

export function describePlace(p) {
  const bits = [`${p.name} (${p.area})`];
  if (p.distanceKm != null) bits.push(p.distanceKm < 1 ? `${Math.round(p.distanceKm * 1000)} m` : `${p.distanceKm.toFixed(1)} km`);
  if (p.isOpen === true) bits.push('open now');
  else if (p.isOpen === false) bits.push('closed now');
  if (p.hours) bits.push(p.hours);
  const accepts = (p.accepts ?? []).map(pretty).join(', ');
  return `${bits.join(', ')}${accepts ? `. Accepts: ${accepts}` : ''}`;
}
