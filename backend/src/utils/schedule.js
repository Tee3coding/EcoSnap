// Small helpers for drop-off bookings (kept apart so they can be tested without a database).
// Times are plain text in the server's local time ("2026-11-20", "14:30"), so no time zone maths is needed.
import { parseHours } from './dropoff.js';

export const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;
export const TIME_RE = /^([01]\d|2[0-3]):[0-5]\d$/;

const pad = (n) => String(n).padStart(2, '0');
export const minutesToText = (m) => `${pad(Math.floor(m / 60))}:${pad(m % 60)}`;

// "10:00 - 22:00, every day" -> ['10:00', '10:30', ... '21:30']  (every slot that ends before closing).
// Hours that cannot be read fall back to 09:00 - 18:00; an overnight range stops at midnight.
export function slotStarts(hoursText, step = 30) {
  const parsed = parseHours(hoursText) ?? { open: 540, close: 1080 };
  const close = parsed.close > parsed.open ? parsed.close : 1440;
  const list = [];
  for (let m = parsed.open; m + step <= close; m += step) list.push(minutesToText(m));
  return list;
}

export const isValidDate = (text) => {
  if (!DATE_RE.test(String(text))) return false;
  const d = new Date(`${text}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === text;
};

export const toDateTime = (date, time) => `${date} ${time}:00`;

// "2026-11-20", "14:30", 30 -> "2026-11-20 15:00:00"
export function addMinutes(date, time, minutes) {
  const d = new Date(`${date}T${time}:00Z`);
  d.setUTCMinutes(d.getUTCMinutes() + minutes);
  return `${d.toISOString().slice(0, 10)} ${d.toISOString().slice(11, 16)}:00`;
}

// "Fri 20 Nov, 14:30" for notifications
export function prettySlot(date, time) {
  const d = new Date(`${date}T${time}:00Z`);
  const day = d.toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', month: 'short', timeZone: 'UTC' });
  return `${day}, ${time}`;
}
