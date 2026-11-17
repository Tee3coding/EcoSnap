// Small helpers for the chat assistant (kept apart so they can be tested without a database or Gemini)
import { AppError } from './error.js';

// The quick options a resident can tap. They are answered from the app's own data, without Gemini.
export const OPTIONS = [
  { id: 'points', label: 'How do points work?' },
  { id: 'recycle', label: 'What can I recycle?' },
  { id: 'dropoff', label: 'Nearest drop-off' },
  { id: 'photo', label: 'Why was my photo rejected?' },
  { id: 'schedule', label: 'How do I book a drop-off?' },
  { id: 'voucher', label: 'How do I redeem a reward?' },
];
export const OPTION_IDS = OPTIONS.map((o) => o.id);

export const MAX_MESSAGE = 500;
export const MAX_HISTORY = 8;
const MAX_HISTORY_TEXT = 600;

// "  hello   there \n " -> "hello there"; refuses an empty message and cuts a very long one
export function cleanMessage(text) {
  const t = String(text ?? '').replace(/\s+/g, ' ').trim();
  if (!t) throw new AppError('Type a question first', 400);
  return t.slice(0, MAX_MESSAGE);
}

// The last few turns, in the shape Gemini expects. Only "user" and "bot" turns with text are kept,
// so a caller cannot slip in a system turn.
export function cleanHistory(history) {
  if (!Array.isArray(history)) return [];
  return history
    .filter((h) => h && (h.role === 'user' || h.role === 'bot') && typeof h.text === 'string' && h.text.trim())
    .slice(-MAX_HISTORY)
    .map((h) => ({ role: h.role === 'bot' ? 'model' : 'user', parts: [{ text: h.text.replace(/\s+/g, ' ').trim().slice(0, MAX_HISTORY_TEXT) }] }));
}

// At most `max` calls in any minute, for the whole server. Chat shares Gemini's free-tier limit with
// photo checks, so it gets its own small allowance and cannot starve them.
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
  };
}

const pretty = (c) => (c === 'ewaste' ? 'E-waste' : c.charAt(0).toUpperCase() + c.slice(1));
export const prettyCategoryName = pretty;

// "Suria KLCC (Kuala Lumpur), 1.2 km, open now. Accepts: Plastic, Paper"
export function describePlace(p) {
  const bits = [`${p.name} (${p.area})`];
  if (p.distanceKm != null) bits.push(p.distanceKm < 1 ? `${Math.round(p.distanceKm * 1000)} m` : `${p.distanceKm.toFixed(1)} km`);
  if (p.isOpen === true) bits.push('open now');
  else if (p.isOpen === false) bits.push('closed now');
  if (p.hours) bits.push(p.hours);
  const accepts = (p.accepts ?? []).map(pretty).join(', ');
  return `${bits.join(', ')}${accepts ? `. Accepts: ${accepts}` : ''}`;
}
