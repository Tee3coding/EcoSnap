import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { BOOKING, STATUS } from '../config/constants.js';
import { addMinutes, isValidDate, prettySlot, slotStarts, toDateTime, TIME_RE } from '../utils/schedule.js';
import { awardPoints } from './points.service.js';
import { notifyUser } from './notification.service.js';
import { fetchImage } from './storage.service.js';

const SELECT = `
  SELECT sc.schedule_id, sc.submission_id, sc.user_id, sc.location_id, sc.status,
         DATE_FORMAT(sc.slot_start, '%Y-%m-%d') AS d, DATE_FORMAT(sc.slot_start, '%H:%i') AS t,
         DATE_FORMAT(sc.slot_end, '%H:%i') AS t_end,
         TIMESTAMPDIFF(MINUTE, NOW(), sc.slot_start) AS mins_left,
         l.name AS location_name, l.address, l.area, l.latitude, l.longitude, l.hours,
         u.name AS user_name, u.email AS user_email,
         s.item_description, s.quantity, s.points_held, s.points_awarded,
         DATE_FORMAT(DATE_SUB(s.hold_expires_at, INTERVAL 1 DAY), '%Y-%m-%d') AS hold_until,
         fc.category_name
  FROM schedules sc
  JOIN drop_off_locations l ON l.location_id = sc.location_id
  JOIN users u ON u.user_id = sc.user_id
  JOIN submissions s ON s.submission_id = sc.submission_id
  LEFT JOIN waste_categories fc ON fc.category_id = s.category_id`;

const toDto = (r) => ({
  id: r.schedule_id,
  submissionId: r.submission_id,
  status: r.status,
  date: r.d,
  time: r.t,
  endTime: r.t_end,
  canChange: r.status === 'scheduled' && Number(r.mins_left) >= BOOKING.CHANGE_BEFORE_MINUTES,
  location: {
    id: r.location_id, name: r.location_name, address: r.address, area: r.area,
    latitude: Number(r.latitude), longitude: Number(r.longitude), hours: r.hours,
  },
  resident: { id: r.user_id, name: r.user_name, email: r.user_email },
  item: { description: r.item_description, category: r.category_name, quantity: r.quantity },
  points: r.status === 'completed' ? Number(r.points_awarded) : Number(r.points_held),
  dropOffBy: r.hold_until,
});

const audit = (actorId, action, targetId, details) =>
  pool.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, ?, 'schedule', ?, ?)`,
    [actorId, action, targetId, JSON.stringify(details)]
  );

export const scopeOf = (user) =>
  user?.adminRole === 'branch_manager' ? { locationId: user.branchLocationId ?? -1 } : { locationId: null };

async function clock(db = pool) {
  const [[r]] = await db.query(
    `SELECT DATE_FORMAT(NOW(), '%Y-%m-%d') AS today, DATE_FORMAT(NOW(), '%H:%i') AS now_time,
            DATE_FORMAT(DATE_ADD(NOW(), INTERVAL ? DAY), '%Y-%m-%d') AS last_day`, [BOOKING.DAYS_AHEAD]);
  return r;
}

export async function listSlots(locationId, date) {
  if (!isValidDate(date)) throw new AppError('Choose a valid date', 400);
  const [places] = await pool.query('SELECT location_id, name, hours FROM drop_off_locations WHERE location_id = ? AND is_active = 1', [locationId]);
  if (!places.length) throw new AppError('Location not found', 404);
  const now = await clock();
  if (date < now.today || date > now.last_day) {
    throw new AppError(`You can book from today up to ${BOOKING.DAYS_AHEAD} days ahead`, 400);
  }
  const [taken] = await pool.query(
    `SELECT DATE_FORMAT(slot_start, '%H:%i') AS t, COUNT(*) AS n FROM schedules
     WHERE location_id = ? AND DATE(slot_start) = ? AND status = 'scheduled' GROUP BY t`, [locationId, date]);
  const used = Object.fromEntries(taken.map((r) => [r.t, Number(r.n)]));
  return {
    location: { id: places[0].location_id, name: places[0].name, hours: places[0].hours },
    date,
    slots: slotStarts(places[0].hours, BOOKING.SLOT_MINUTES).map((t) => {
      const left = Math.max(0, BOOKING.SLOT_CAPACITY - (used[t] ?? 0));
      const past = date === now.today && t <= now.now_time;
      return { time: t, left, full: left === 0, past, available: left > 0 && !past };
    }),
  };
}

async function checkSlot(conn, { location, submissionId, date, time, ignoreId = 0 }) {
  if (!isValidDate(date) || !TIME_RE.test(time)) throw new AppError('Choose a valid day and time', 400);
  if (!slotStarts(location.hours, BOOKING.SLOT_MINUTES).includes(time)) {
    throw new AppError('That time is outside the opening hours', 400);
  }
  const start = toDateTime(date, time);
  const [[c]] = await conn.query(
    `SELECT TIMESTAMPDIFF(MINUTE, NOW(), ?) AS mins, (? <= hold_expires_at) AS within_hold,
            DATE_FORMAT(DATE_ADD(NOW(), INTERVAL ? DAY), '%Y-%m-%d') AS last_day
     FROM submissions WHERE submission_id = ?`, [start, start, BOOKING.DAYS_AHEAD, submissionId]);
  if (!c || Number(c.mins) <= 0) throw new AppError('Choose a time in the future', 400);
  if (date > c.last_day) throw new AppError(`You can book up to ${BOOKING.DAYS_AHEAD} days ahead`, 400);
  if (!c.within_hold) throw new AppError('That is after the drop-off deadline. Choose an earlier day.', 400);
  const [[n]] = await conn.query(
    `SELECT COUNT(*) AS n FROM schedules WHERE location_id = ? AND slot_start = ? AND status = 'scheduled' AND schedule_id <> ?`,
    [location.location_id, start, ignoreId]);
  if (Number(n.n) >= BOOKING.SLOT_CAPACITY) throw new AppError('That time is full. Choose another.', 409);
  return { start, end: addMinutes(date, time, BOOKING.SLOT_MINUTES) };
}

export async function createBooking(userId, { submissionId, locationId, date, time }) {
  const conn = await pool.getConnection();
  let id;
  let place;
  try {
    await conn.beginTransaction();
    const [subs] = await conn.query('SELECT * FROM submissions WHERE submission_id = ? AND user_id = ? FOR UPDATE', [submissionId, userId]);
    const sub = subs[0];
    if (!sub) throw new AppError('Submission not found', 404);
    if (sub.status === STATUS.EXPIRED) throw new AppError('The drop-off deadline for this photo has passed', 409);
    if (sub.status !== STATUS.AUTO_APPROVED) throw new AppError('Only approved photos waiting for a drop-off can be booked', 409);

    const [places] = await conn.query('SELECT * FROM drop_off_locations WHERE location_id = ? AND is_active = 1 FOR UPDATE', [locationId]);
    place = places[0];
    if (!place) throw new AppError('Location not found', 404);

    const [open] = await conn.query(`SELECT 1 FROM schedules WHERE submission_id = ? AND status = 'scheduled'`, [submissionId]);
    if (open.length) throw new AppError('This photo already has a booking. Reschedule it instead.', 409);

    const [[missed]] = await conn.query(
      `SELECT COUNT(*) AS n FROM schedules WHERE user_id = ? AND status = 'missed' AND slot_start > DATE_SUB(NOW(), INTERVAL ? DAY)`,
      [userId, BOOKING.MISS_WINDOW_DAYS]);
    if (Number(missed.n) >= BOOKING.MISS_LIMIT) {
      throw new AppError(`You missed ${BOOKING.MISS_LIMIT} drop-offs recently, so new bookings are paused for a while.`, 403);
    }

    const slot = await checkSlot(conn, { location: place, submissionId, date, time });
    const [r] = await conn.query(
      'INSERT INTO schedules (submission_id, user_id, location_id, slot_start, slot_end) VALUES (?, ?, ?, ?, ?)',
      [submissionId, userId, locationId, slot.start, slot.end]);
    id = r.insertId;
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
  void notifyUser(userId, {
    type: 'system', title: 'Drop-off booked',
    body: `${place.name}, ${prettySlot(date, time)}. Your points are released when the branch confirms it.`,
    data: { screen: 'history' },
  });
  return getMine(userId, id);
}

export async function listMine(userId) {
  const [rows] = await pool.query(`${SELECT} WHERE sc.user_id = ? ORDER BY sc.slot_start DESC LIMIT 50`, [userId]);
  return rows.map(toDto);
}

export async function getMine(userId, id) {
  const [rows] = await pool.query(`${SELECT} WHERE sc.schedule_id = ? AND sc.user_id = ?`, [id, userId]);
  if (!rows.length) throw new AppError('Booking not found', 404);
  return toDto(rows[0]);
}

async function lockOwn(conn, userId, id) {
  const [rows] = await conn.query(
    `SELECT sc.*, TIMESTAMPDIFF(MINUTE, NOW(), sc.slot_start) AS mins_left FROM schedules sc WHERE sc.schedule_id = ? AND sc.user_id = ? FOR UPDATE`,
    [id, userId]);
  const row = rows[0];
  if (!row) throw new AppError('Booking not found', 404);
  if (row.status !== 'scheduled') throw new AppError('This booking can no longer be changed', 409);
  if (Number(row.mins_left) < BOOKING.CHANGE_BEFORE_MINUTES) {
    throw new AppError(`Bookings can only be changed up to ${BOOKING.CHANGE_BEFORE_MINUTES / 60} hours before the time`, 409);
  }
  return row;
}

export async function rescheduleBooking(userId, id, { locationId, date, time }) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const row = await lockOwn(conn, userId, id);
    const [places] = await conn.query('SELECT * FROM drop_off_locations WHERE location_id = ? AND is_active = 1 FOR UPDATE', [locationId ?? row.location_id]);
    if (!places.length) throw new AppError('Location not found', 404);
    const slot = await checkSlot(conn, { location: places[0], submissionId: row.submission_id, date, time, ignoreId: id });
    await conn.query(
      'UPDATE schedules SET location_id = ?, slot_start = ?, slot_end = ?, reminded = 0 WHERE schedule_id = ?',
      [places[0].location_id, slot.start, slot.end, id]);
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
  return getMine(userId, id);
}

export async function cancelBooking(userId, id) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    await lockOwn(conn, userId, id);
    await conn.query(`UPDATE schedules SET status = 'cancelled' WHERE schedule_id = ?`, [id]);
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
  return getMine(userId, id);
}

const FILTERS = {
  upcoming: `sc.status = 'scheduled' AND sc.slot_start >= NOW()`,
  today: `sc.status = 'scheduled' AND DATE(sc.slot_start) = CURDATE()`,
  completed: `sc.status = 'completed'`,
  missed: `sc.status = 'missed'`,
  cancelled: `sc.status = 'cancelled'`,
};

export async function listForAdmin(scope, { status = 'upcoming', locationId, date } = {}, { max = 200 } = {}) {
  const where = [];
  const params = [];
  const branch = scope.locationId ?? (Number.isInteger(Number(locationId)) && Number(locationId) > 0 ? Number(locationId) : null);
  if (branch !== null) { where.push('sc.location_id = ?'); params.push(branch); }
  const filter = FILTERS[status] ?? FILTERS.upcoming;
  const dateOk = isValidDate(date);
  if (dateOk) { where.push('DATE(sc.slot_start) = ?'); params.push(date); }
  const [rows] = await pool.query(
    `${SELECT} WHERE ${filter} ${where.length ? `AND ${where.join(' AND ')}` : ''}
     ORDER BY ${status === 'completed' || status === 'missed' || status === 'cancelled' ? 'sc.slot_start DESC' : 'sc.slot_start ASC'} LIMIT ?`,
    [...params, max]);

  const scopeSql = branch !== null ? 'AND location_id = ?' : '';
  const scopeParams = branch !== null ? [branch] : [];
  const [[c]] = await pool.query(
    `SELECT COALESCE(SUM(status = 'scheduled' AND DATE(slot_start) = CURDATE()), 0) AS today,
            COALESCE(SUM(status = 'scheduled' AND slot_start >= NOW()), 0) AS upcoming,
            COALESCE(SUM(status = 'completed'), 0) AS completed,
            COALESCE(SUM(status = 'missed'), 0) AS missed
     FROM schedules WHERE 1 = 1 ${scopeSql}`, scopeParams);
  return {
    items: rows.map(toDto),
    counts: { today: Number(c.today), upcoming: Number(c.upcoming), completed: Number(c.completed), missed: Number(c.missed) },
  };
}

async function ownedBy(db, scope, id, lock = false) {
  const [rows] = await db.query(`${SELECT} WHERE sc.schedule_id = ? ${lock ? 'FOR UPDATE' : ''}`, [id]);
  const row = rows[0];
  if (!row || (scope.locationId !== null && row.location_id !== scope.locationId)) throw new AppError('Booking not found', 404);
  return row;
}

export async function getBookingImage(scope, id) {
  const row = await ownedBy(pool, scope, id);
  const [subs] = await pool.query('SELECT image_path FROM submissions WHERE submission_id = ?', [row.submission_id]);
  if (!subs.length || !subs[0].image_path || subs[0].image_path === 'pending') throw new AppError('This booking has no photo', 404);
  try {
    return await fetchImage(subs[0].image_path);
  } catch (err) {
    console.error('Could not load booking photo:', err.message);
    throw new AppError('Could not load the photo', 502);
  }
}

export async function getForAdmin(scope, id) {
  return toDto(await ownedBy(pool, scope, id));
}

export async function completeBooking(adminId, scope, id, { points: manualPoints, reason } = {}) {
  const conn = await pool.getConnection();
  let result;
  let row;
  try {
    await conn.beginTransaction();
    const [lockedRows] = await conn.query(`SELECT schedule_id, location_id, submission_id, user_id, status FROM schedules WHERE schedule_id = ? FOR UPDATE`, [id]);
    const locked = lockedRows[0];
    if (!locked || (scope.locationId !== null && locked.location_id !== scope.locationId)) throw new AppError('Booking not found', 404);
    if (locked.status !== 'scheduled') throw new AppError('This booking is already closed', 409);

    const [subs] = await conn.query('SELECT * FROM submissions WHERE submission_id = ? FOR UPDATE', [locked.submission_id]);
    const sub = subs[0];
    if (!sub || sub.status !== STATUS.AUTO_APPROVED || Number(sub.points_held) <= 0) {
      throw new AppError('The points for this photo are no longer on hold', 409);
    }
    const [[late]] = await conn.query('SELECT (NOW() > ?) AS late', [sub.hold_expires_at]);
    if (late.late) throw new AppError('The drop-off deadline for this photo has passed', 409);

    const held = Number(sub.points_held);
    const adjusted = manualPoints !== undefined && manualPoints !== held;
    if (adjusted) {
      if (!Number.isInteger(manualPoints) || manualPoints < 1 || manualPoints > 10000) {
        throw new AppError('Points must be a whole number from 1 to 10000', 400);
      }
      if (!reason || reason.trim().length < 3) throw new AppError('Please give a reason for changing the points', 400);
    }
    const points = adjusted ? manualPoints : held;
    const note = adjusted
      ? `Drop-off confirmed at the branch; points set by the branch (estimate ${held}): ${reason.trim()}`
      : `Drop-off confirmed at the branch (${sub.quantity} item${sub.quantity === 1 ? '' : 's'})`;
    const newBalance = await awardPoints(conn, {
      userId: sub.user_id, submissionId: sub.submission_id, points, adminId, note: note.slice(0, 255),
    });
    await conn.query(
      `UPDATE submissions SET status = ?, points_awarded = ?, points_held = 0, reviewed_by = ?, reviewed_at = NOW() WHERE submission_id = ?`,
      [STATUS.APPROVED, points, adminId, sub.submission_id]);
    await conn.query(`UPDATE schedules SET status = 'completed', completed_by = ?, completed_at = NOW() WHERE schedule_id = ?`, [adminId, id]);
    await conn.query(
      `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, 'complete_booking', 'schedule', ?, ?)`,
      [adminId, id, JSON.stringify({
        submissionId: sub.submission_id, points, estimate: held, adjusted,
        pointsReason: adjusted ? reason.trim() : null, locationId: locked.location_id,
      })]);
    await conn.commit();
    result = { points, newBalance };
    row = locked;
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
  void notifyUser(row.user_id, {
    type: 'points_earned', title: 'Points earned',
    body: `Your drop-off was confirmed. You earned ${result.points} points.`,
    data: { screen: 'history' },
  });
  return { ...result, booking: await getForAdmin(scope, id) };
}

export async function markMissed(adminId, scope, id) {
  const row = await ownedBy(pool, scope, id);
  if (row.status !== 'scheduled') throw new AppError('This booking is already closed', 409);
  await pool.query(`UPDATE schedules SET status = 'missed' WHERE schedule_id = ? AND status = 'scheduled'`, [id]);
  await audit(adminId, 'miss_booking', id, { submissionId: row.submission_id });
  void notifyUser(row.user_id, {
    type: 'system', title: 'Drop-off missed',
    body: `You did not come to ${row.location_name} on ${prettySlot(row.d, row.t)}. You can book again before the deadline.`,
    data: { screen: 'history' },
  });
  return getForAdmin(scope, id);
}

export async function rejectBooking(adminId, scope, id, reason) {
  const conn = await pool.getConnection();
  let locked;
  let held;
  try {
    await conn.beginTransaction();
    const [lockedRows] = await conn.query(`SELECT schedule_id, location_id, submission_id, user_id, status FROM schedules WHERE schedule_id = ? FOR UPDATE`, [id]);
    locked = lockedRows[0];
    if (!locked || (scope.locationId !== null && locked.location_id !== scope.locationId)) throw new AppError('Booking not found', 404);
    if (locked.status !== 'scheduled') throw new AppError('This booking is already closed', 409);

    const [subs] = await conn.query('SELECT submission_id, status, points_held FROM submissions WHERE submission_id = ? FOR UPDATE', [locked.submission_id]);
    const sub = subs[0];
    if (!sub || sub.status !== STATUS.AUTO_APPROVED) throw new AppError('This photo is no longer waiting for a drop-off', 409);
    held = Number(sub.points_held);

    await conn.query(
      `UPDATE submissions SET status = ?, rejection_reason = ?, points_held = 0, hold_expires_at = NULL, reviewed_by = ?, reviewed_at = NOW() WHERE submission_id = ?`,
      [STATUS.REJECTED, reason, adminId, sub.submission_id]);
    await conn.query(`UPDATE schedules SET status = 'cancelled', completed_by = ?, completed_at = NOW() WHERE schedule_id = ?`, [adminId, id]);
    await conn.query(
      `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, 'reject_booking', 'schedule', ?, ?)`,
      [adminId, id, JSON.stringify({ submissionId: sub.submission_id, reason, pointsLost: held, locationId: locked.location_id })]);
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
  void notifyUser(locked.user_id, {
    type: 'review_result', title: 'Drop-off not accepted',
    body: `The branch did not accept your item from photo #${locked.submission_id}: ${reason}`,
    data: { screen: 'history' },
  });
  return getForAdmin(scope, id);
}

export async function runScheduleMaintenance() {
  const done = { missed: 0, expired: 0, reminded: 0 };

  const [late] = await pool.query(
    `${SELECT} WHERE sc.status = 'scheduled' AND sc.slot_end < DATE_SUB(NOW(), INTERVAL ? MINUTE)`, [BOOKING.MISSED_AFTER_MINUTES]);
  for (const r of late) {
    const [res] = await pool.query(`UPDATE schedules SET status = 'missed' WHERE schedule_id = ? AND status = 'scheduled'`, [r.schedule_id]);
    if (!res.affectedRows) continue;
    done.missed++;
    void notifyUser(r.user_id, {
      type: 'system', title: 'Drop-off missed',
      body: `You did not come to ${r.location_name} on ${prettySlot(r.d, r.t)}. You can book again before the deadline.`,
      data: { screen: 'history' },
    });
  }

  const [expired] = await pool.query(
    `SELECT submission_id, user_id, points_held FROM submissions WHERE status = ? AND hold_expires_at IS NOT NULL AND hold_expires_at < NOW()`,
    [STATUS.AUTO_APPROVED]);
  for (const s of expired) {
    const [res] = await pool.query(
      `UPDATE submissions SET status = ?, points_held = 0 WHERE submission_id = ? AND status = ?`, [STATUS.EXPIRED, s.submission_id, STATUS.AUTO_APPROVED]);
    if (!res.affectedRows) continue;
    await pool.query(`UPDATE schedules SET status = 'cancelled' WHERE submission_id = ? AND status = 'scheduled'`, [s.submission_id]);
    await pool.query(
      `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (NULL, 'expire_held_points', 'submission', ?, ?)`,
      [s.submission_id, JSON.stringify({ pointsLost: Number(s.points_held) })]);
    done.expired++;
    void notifyUser(s.user_id, {
      type: 'system', title: 'Points expired',
      body: `The drop-off deadline passed, so the ${s.points_held} held points were not given.`,
      data: { screen: 'history' },
    });
  }

  const [soon] = await pool.query(
    `${SELECT} WHERE sc.status = 'scheduled' AND sc.reminded = 0 AND sc.slot_start BETWEEN NOW() AND DATE_ADD(NOW(), INTERVAL ? MINUTE)`,
    [BOOKING.REMIND_BEFORE_MINUTES]);
  for (const r of soon) {
    await pool.query('UPDATE schedules SET reminded = 1 WHERE schedule_id = ?', [r.schedule_id]);
    done.reminded++;
    void notifyUser(r.user_id, {
      type: 'system', pref: 'reminders', title: 'Drop-off soon',
      body: `Today at ${r.t}: ${r.location_name}. Bring your ${r.item_description ?? 'item'}.`,
      data: { screen: 'history' },
    });
  }
  return done;
}
