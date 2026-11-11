// Small helpers for the drop-off locations (kept apart so they can be tested without a database)

export const ACCEPT_TYPES = ['plastic', 'paper', 'glass', 'metal', 'ewaste', 'organic'];

// "10:00 - 22:00, every day" -> { open: 600, close: 1320 } (minutes after midnight), or null when no times are found
export function parseHours(text) {
  const m = /(\d{1,2}):(\d{2})\s*-\s*(\d{1,2}):(\d{2})/.exec(String(text ?? ''));
  if (!m) return null;
  const open = Number(m[1]) * 60 + Number(m[2]);
  const close = Number(m[3]) * 60 + Number(m[4]);
  if (open > 1439 || close > 1439) return null;
  return { open, close };
}

// true / false when the hours can be read, null when they cannot
export function isOpenNow(text, now = new Date()) {
  const h = parseHours(text);
  if (!h) return null;
  const minutes = now.getHours() * 60 + now.getMinutes();
  return h.open <= h.close ? minutes >= h.open && minutes < h.close : minutes >= h.open || minutes < h.close;
}

// Straight-line distance in kilometres between two coordinates
export function distanceKm(lat1, lng1, lat2, lng2) {
  const rad = (d) => (d * Math.PI) / 180;
  const dLat = rad(lat2 - lat1);
  const dLng = rad(lng2 - lng1);
  const a = Math.sin(dLat / 2) ** 2 + Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(dLng / 2) ** 2;
  return 6371 * 2 * Math.asin(Math.sqrt(a));
}

// "plastic, Paper ,nonsense" -> ['plastic', 'paper']  (only known types, no repeats)
export function cleanAccepts(list) {
  const items = Array.isArray(list) ? list : String(list ?? '').split(',');
  return [...new Set(items.map((s) => String(s).trim().toLowerCase()).filter((s) => ACCEPT_TYPES.includes(s)))];
}
