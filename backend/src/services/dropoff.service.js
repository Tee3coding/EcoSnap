import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { cleanAccepts, distanceKm, isOpenNow } from '../utils/dropoff.js';

const toDto = (r, here) => {
  const lat = Number(r.latitude);
  const lng = Number(r.longitude);
  return {
    id: r.location_id,
    name: r.name,
    address: r.address,
    area: r.area,
    latitude: lat,
    longitude: lng,
    hours: r.hours,
    accepts: r.accepts ? r.accepts.split(',') : [],
    note: r.note,
    isActive: Boolean(r.is_active),
    isOpen: isOpenNow(r.hours),
    distanceKm: here ? Math.round(distanceKm(here.lat, here.lng, lat, lng) * 10) / 10 : null,
  };
};

const audit = (actorId, action, targetId, details) =>
  pool.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, ?, 'location', ?, ?)`,
    [actorId, action, targetId, JSON.stringify(details)]
  );

const acceptsText = (list) => cleanAccepts(list).join(',');

// ---------------------------------------------------------------- residents
// Visible places. With lat and lng the nearest come first and each gets a distance.
export async function listPublic({ search, accepts, lat, lng } = {}) {
  const where = ['is_active = 1'];
  const params = [];
  const term = String(search ?? '').trim().slice(0, 60);
  if (term) {
    where.push('(name LIKE ? OR area LIKE ? OR address LIKE ?)');
    const like = `%${term.replace(/[\\%_]/g, '\\$&')}%`;
    params.push(like, like, like);
  }
  const type = cleanAccepts(accepts)[0];
  if (type) {
    where.push('FIND_IN_SET(?, accepts) > 0');
    params.push(type);
  }
  const [rows] = await pool.query(`SELECT * FROM drop_off_locations WHERE ${where.join(' AND ')} ORDER BY name ASC`, params);
  const here = Number.isFinite(Number(lat)) && Number.isFinite(Number(lng)) && lat !== undefined && lng !== undefined
    ? { lat: Number(lat), lng: Number(lng) }
    : null;
  const items = rows.map((r) => toDto(r, here));
  if (here) items.sort((a, b) => a.distanceKm - b.distanceKm);
  return items;
}

export async function getPublic(id, { lat, lng } = {}) {
  const [rows] = await pool.query('SELECT * FROM drop_off_locations WHERE location_id = ? AND is_active = 1', [id]);
  if (!rows.length) throw new AppError('Location not found', 404);
  const here = lat !== undefined && lng !== undefined && Number.isFinite(Number(lat)) && Number.isFinite(Number(lng)) ? { lat: Number(lat), lng: Number(lng) } : null;
  return toDto(rows[0], here);
}

// ---------------------------------------------------------------- finding a place by name
// The admin types part of a name ("sunway pyr") and picks the place from a list, so no coordinates are typed.
// Both services below are free OpenStreetMap search, no key needed:
//  - Photon answers while the name is still being typed (used first)
//  - Nominatim wants the full name (used if Photon is not reachable)
const UA = { 'User-Agent': 'EcoSnap/1.0 (student project)' };
const NOT_A_PLACE = new Set(['highway', 'public_transport', 'railway', 'route', 'waterway', 'boundary']);

async function getJson(url) {
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      const res = await fetch(url, { headers: UA, signal: AbortSignal.timeout(10000) });
      if (res.ok) return await res.json();
    } catch {
      // try once more
    }
    if (attempt === 0) await new Promise((r) => setTimeout(r, 1000));
  }
  return null;
}

const clean = (list) => {
  const seen = new Set();
  return list.filter((p) => {
    if (!p.name) return false;
    const key = `${p.name}|${p.latitude.toFixed(3)}|${p.longitude.toFixed(3)}`;
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });
};

async function searchPhoton(q) {
  // lat and lon only bias the order toward Malaysia; the rows are then kept only if they are in Malaysia
  const data = await getJson('https://photon.komoot.io/api/?limit=12&lang=en&lat=3.14&lon=101.69&q=' + encodeURIComponent(q));
  if (!data?.features) return null;
  const rows = data.features.filter((f) => f.properties?.countrycode === 'MY' && !NOT_A_PLACE.has(f.properties.osm_key)).map((f) => {
    const p = f.properties;
    return {
      name: p.name,
      address: [p.name, p.housenumber && p.street ? `${p.housenumber} ${p.street}` : p.street, p.district || p.locality, p.city || p.county, p.state].filter(Boolean).join(', '),
      area: p.city || p.county || p.district || p.state || '',
      latitude: Number(f.geometry.coordinates[1].toFixed(6)),
      longitude: Number(f.geometry.coordinates[0].toFixed(6)),
      malls: p.osm_value === 'mall' ? 0 : 1, // malls first
    };
  });
  rows.sort((a, b) => a.malls - b.malls);
  return clean(rows).slice(0, 7).map(({ malls, ...rest }) => rest);
}

async function searchNominatim(q) {
  const rows = await getJson('https://nominatim.openstreetmap.org/search?format=jsonv2&addressdetails=1&limit=8&countrycodes=my&accept-language=en&q=' + encodeURIComponent(q));
  if (!rows) return null;
  return clean(rows.filter((r) => !NOT_A_PLACE.has(r.category)).map((r) => {
    const a = r.address ?? {};
    return {
      name: r.name || String(r.display_name).split(',')[0],
      address: String(r.display_name).split(',').slice(0, 4).join(',').trim(),
      area: a.city || a.town || a.suburb || a.city_district || a.county || a.state || '',
      latitude: Number(Number(r.lat).toFixed(6)),
      longitude: Number(Number(r.lon).toFixed(6)),
    };
  })).slice(0, 7);
}

export async function searchPlaces(query) {
  const q = String(query ?? '').trim().slice(0, 100);
  if (q.length < 2) return [];
  const found = (await searchPhoton(q)) ?? (await searchNominatim(q));
  if (found === null) throw new AppError('The map search is not reachable right now. Try again in a moment.', 502);
  return found;
}

// ---------------------------------------------------------------- administrators
export async function listAll() {
  const [rows] = await pool.query('SELECT * FROM drop_off_locations ORDER BY is_active DESC, name ASC');
  return rows.map((r) => toDto(r, null));
}

export async function createLocation(adminId, d) {
  const [r] = await pool.query(
    `INSERT INTO drop_off_locations (name, address, area, latitude, longitude, hours, accepts, note, is_active)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [d.name, d.address, d.area, d.latitude, d.longitude, d.hours ?? null, acceptsText(d.accepts), d.note || null, d.isActive === false ? 0 : 1]
  );
  await audit(adminId, 'create_location', r.insertId, { name: d.name });
  const [rows] = await pool.query('SELECT * FROM drop_off_locations WHERE location_id = ?', [r.insertId]);
  return toDto(rows[0], null);
}

export async function updateLocation(adminId, id, d) {
  const [rows] = await pool.query('SELECT * FROM drop_off_locations WHERE location_id = ?', [id]);
  if (!rows.length) throw new AppError('Location not found', 404);
  const cur = rows[0];
  const next = {
    name: d.name ?? cur.name,
    address: d.address ?? cur.address,
    area: d.area ?? cur.area,
    latitude: d.latitude ?? cur.latitude,
    longitude: d.longitude ?? cur.longitude,
    hours: d.hours === undefined ? cur.hours : d.hours || null,
    accepts: d.accepts === undefined ? cur.accepts : acceptsText(d.accepts),
    note: d.note === undefined ? cur.note : d.note || null,
    isActive: d.isActive === undefined ? cur.is_active : d.isActive ? 1 : 0,
  };
  await pool.query(
    `UPDATE drop_off_locations SET name = ?, address = ?, area = ?, latitude = ?, longitude = ?, hours = ?, accepts = ?, note = ?, is_active = ?
     WHERE location_id = ?`,
    [next.name, next.address, next.area, next.latitude, next.longitude, next.hours, next.accepts, next.note, next.isActive, id]
  );
  await audit(adminId, 'update_location', id, { changed: Object.keys(d) });
  const [after] = await pool.query('SELECT * FROM drop_off_locations WHERE location_id = ?', [id]);
  return toDto(after[0], null);
}

// A branch manager's own location (the id comes from the account, never from the request)
export async function getBranch(locationId) {
  if (!locationId) throw new AppError('No branch is assigned to this account', 404);
  const [rows] = await pool.query('SELECT * FROM drop_off_locations WHERE location_id = ?', [locationId]);
  if (!rows.length) throw new AppError('Branch not found', 404);
  return toDto(rows[0], null);
}

// Only the opening hours, what is accepted and the note; the place itself stays with the super administrator
export async function updateBranch(adminId, locationId, d) {
  if (!locationId) throw new AppError('No branch is assigned to this account', 404);
  const allowed = {};
  for (const key of ['hours', 'accepts', 'note']) if (d[key] !== undefined) allowed[key] = d[key];
  return updateLocation(adminId, locationId, allowed);
}

export async function deleteLocation(adminId, id) {
  const [rows] = await pool.query('SELECT name FROM drop_off_locations WHERE location_id = ?', [id]);
  if (!rows.length) throw new AppError('Location not found', 404);
  const [open] = await pool.query(`SELECT 1 FROM schedules WHERE location_id = ? AND status = 'scheduled' LIMIT 1`, [id]);
  if (open.length) throw new AppError('This location has upcoming bookings. Hide it instead, or wait until they are done.', 409);
  await pool.query('UPDATE users SET is_active = 0, branch_location_id = NULL WHERE branch_location_id = ?', [id]);
  await pool.query('DELETE FROM drop_off_locations WHERE location_id = ?', [id]);
  await audit(adminId, 'delete_location', id, { name: rows[0].name });
  return { id };
}
