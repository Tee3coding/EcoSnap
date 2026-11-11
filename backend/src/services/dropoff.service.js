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

export async function deleteLocation(adminId, id) {
  const [rows] = await pool.query('SELECT name FROM drop_off_locations WHERE location_id = ?', [id]);
  if (!rows.length) throw new AppError('Location not found', 404);
  await pool.query('DELETE FROM drop_off_locations WHERE location_id = ?', [id]);
  await audit(adminId, 'delete_location', id, { name: rows[0].name });
  return { id };
}
