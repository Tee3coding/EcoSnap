import { jest } from '@jest/globals';
import { createFakeDb } from '../helpers/fakeDb.js';

const db = createFakeDb();
const notifyUser = jest.fn(async () => {});
jest.unstable_mockModule('../../src/config/db.js', () => ({ pool: db.pool }));
jest.unstable_mockModule('../../src/services/notification.service.js', () => ({ notifyUser, notifyMany: jest.fn() }));

const { slotStarts, addMinutes, isValidDate } = await import('../../src/utils/schedule.js');
const { isAutoApprovable } = await import('../../src/services/submission.service.js');
const schedules = await import('../../src/services/schedule.service.js');
const { createAdmin, updateAdmin } = await import('../../src/services/adminAccounts.service.js');
const { permissionsFor } = await import('../../src/utils/permissions.js');

beforeEach(() => {
  db.calls.length = 0;
  jest.clearAllMocks();
});

describe('time slots', () => {
  test('half-hour slots from opening until the last one that ends before closing', () => {
    const list = slotStarts('10:00 - 22:00, every day');
    expect(list[0]).toBe('10:00');
    expect(list.at(-1)).toBe('21:30');
    expect(list).toHaveLength(24);
  });

  test('hours that cannot be read fall back to 09:00 - 18:00', () => {
    const list = slotStarts('open daily');
    expect([list[0], list.at(-1)]).toEqual(['09:00', '17:30']);
  });

  test('an overnight range stops at midnight', () => {
    expect(slotStarts('18:00 - 02:00').at(-1)).toBe('23:30');
  });

  test('adding minutes can cross midnight, and dates are checked', () => {
    expect(addMinutes('2026-11-20', '23:45', 30)).toBe('2026-11-21 00:15:00');
    expect(isValidDate('2026-11-20')).toBe(true);
    expect(isValidDate('2026-02-31')).toBe(false);
    expect(isValidDate('tomorrow')).toBe(false);
  });
});

describe('automatic approval', () => {
  const recyclable = { points_per_unit: 10 };
  const clear = { category: 'plastic', imageQuality: 'good', contaminated: false, confidence: 0.9 };

  test('a clear recyclable photo above the threshold is approved', () => {
    expect(isAutoApprovable(clear, recyclable, 0.85)).toBe(true);
    expect(isAutoApprovable({ ...clear, confidence: 0.85 }, recyclable, 0.85)).toBe(true);
  });

  test.each([
    ['confidence just below', { confidence: 0.84 }, recyclable],
    ['blurry photo', { imageQuality: 'blurry' }, recyclable],
    ['contaminated item', { contaminated: true }, recyclable],
    ['unclear category', { category: 'unclear' }, recyclable],
    ['category that gives no points', {}, { points_per_unit: 0 }],
    ['category not found', {}, undefined],
  ])('%s goes to an administrator', (_name, change, category) => {
    expect(isAutoApprovable({ ...clear, ...change }, category, 0.85)).toBe(false);
  });
});

describe('booking a drop-off', () => {
  const submission = (over = {}) => [{ submission_id: 5, user_id: 4, status: 'auto_approved', points_held: 120, ...over }];
  const row = (over = {}) => ({
    schedule_id: 7, submission_id: 5, user_id: 4, location_id: 3, status: 'scheduled', d: '2099-01-02', t: '14:30', t_end: '15:00',
    mins_left: 3000, location_name: 'Suria KLCC', address: 'KLCC', area: 'Kuala Lumpur', latitude: 3.15, longitude: 101.7,
    hours: '10:00 - 22:00', user_name: 'Ben', user_email: 'ben@example.com', item_description: 'Bottle', quantity: 2,
    points_held: 120, points_awarded: 0, hold_until: '2099-01-10', category_name: 'plastic', ...over,
  });
  const rules = (over = {}) => [
    [/FROM submissions WHERE submission_id = \? AND user_id = \? FOR UPDATE/, over.submission ?? submission()],
    [/FROM drop_off_locations WHERE location_id = \? AND is_active = 1 FOR UPDATE/, over.place ?? [{ location_id: 3, name: 'Suria KLCC', hours: '10:00 - 22:00' }]],
    [/SELECT 1 FROM schedules WHERE submission_id/, over.open ?? []],
    [/status = 'missed'/, [{ n: over.missed ?? 0 }]],
    [/AS mins, \(\? <= hold_expires_at\)/, [{ mins: over.mins ?? 3000, within_hold: over.withinHold ?? 1, last_day: '2099-12-31' }]],
    [/COUNT\(\*\) AS n FROM schedules WHERE location_id/, [{ n: over.taken ?? 0 }]],
    [/INSERT INTO schedules/, { insertId: 7 }],
    [/sc\.schedule_id = \? AND sc\.user_id = \?/, [row()]],
  ];
  const book = (over) => {
    db.setRules(rules(over));
    return schedules.createBooking(4, { submissionId: 5, locationId: 3, date: '2099-01-02', time: '14:30' });
  };

  test('books the slot, stores its start and end, and tells the resident', async () => {
    const booking = await book();
    expect(db.paramsOf('INSERT INTO schedules')).toEqual([5, 4, 3, '2099-01-02 14:30:00', '2099-01-02 15:00:00']);
    expect(booking).toMatchObject({ id: 7, status: 'scheduled', time: '14:30', points: 120, location: { name: 'Suria KLCC' } });
    expect(notifyUser).toHaveBeenCalledTimes(1);
  });

  test('only automatically approved photos can be scheduled', async () => {
    await expect(book({ submission: submission({ status: 'pending_review' }) })).rejects.toMatchObject({ status: 409 });
    await expect(book({ submission: submission({ status: 'approved' }) })).rejects.toMatchObject({ status: 409 });
    expect(db.ran('INSERT INTO schedules')).toBe(false);
  });

  test('a photo whose deadline passed cannot be scheduled', async () => {
    await expect(book({ submission: submission({ status: 'expired' }) })).rejects.toMatchObject({ status: 409 });
  });

  test("someone else's photo is not found", async () => {
    await expect(book({ submission: [] })).rejects.toMatchObject({ status: 404 });
  });

  test('a photo can only have one active booking', async () => {
    await expect(book({ open: [{ 1: 1 }] })).rejects.toMatchObject({ status: 409 });
  });

  test('after 3 recent misses new bookings are paused', async () => {
    await expect(book({ missed: 3 })).rejects.toMatchObject({ status: 403 });
    await expect(book({ missed: 2 })).resolves.toBeDefined();
  });

  test('past times, a time outside the opening hours and a day after the deadline are refused', async () => {
    await expect(book({ mins: -5 })).rejects.toMatchObject({ status: 400 });
    await expect(book({ withinHold: 0 })).rejects.toMatchObject({ status: 400 });
    db.setRules(rules());
    await expect(schedules.createBooking(4, { submissionId: 5, locationId: 3, date: '2099-01-02', time: '08:00' })).rejects.toMatchObject({ status: 400 });
  });

  test('a full slot is refused, the fifth place is not', async () => {
    await expect(book({ taken: 5 })).rejects.toMatchObject({ status: 409 });
    await expect(book({ taken: 4 })).resolves.toBeDefined();
  });

  test('the transaction is rolled back when a rule fails', async () => {
    await expect(book({ taken: 5 })).rejects.toBeDefined();
    expect(db.conn.rollback).toHaveBeenCalled();
    expect(db.conn.commit).not.toHaveBeenCalled();
  });

  test('changing a booking less than 2 hours before it is refused', async () => {
    db.setRules([[/FROM schedules sc WHERE sc\.schedule_id = \? AND sc\.user_id = \? FOR UPDATE/, [{ schedule_id: 7, status: 'scheduled', mins_left: 90 }]]]);
    await expect(schedules.cancelBooking(4, 7)).rejects.toMatchObject({ status: 409 });
    await expect(schedules.rescheduleBooking(4, 7, { date: '2099-01-03', time: '10:00' })).rejects.toMatchObject({ status: 409 });
    expect(db.ran("SET status = 'cancelled'")).toBe(false);
  });

  test('a booking 2 hours or more ahead can be cancelled', async () => {
    db.setRules([
      [/FROM schedules sc WHERE sc\.schedule_id = \? AND sc\.user_id = \? FOR UPDATE/, [{ schedule_id: 7, status: 'scheduled', mins_left: 120 }]],
      [/sc\.schedule_id = \? AND sc\.user_id = \?$/, [row({ status: 'cancelled' })]],
    ]);
    const booking = await schedules.cancelBooking(4, 7);
    expect(db.ran("SET status = 'cancelled'")).toBe(true);
    expect(booking.status).toBe('cancelled');
  });
});

describe('the branch confirms a drop-off', () => {
  const scheduled = (over = {}) => [{ schedule_id: 7, location_id: 3, submission_id: 5, user_id: 4, status: 'scheduled', ...over }];
  const held = (over = {}) => [{ submission_id: 5, user_id: 4, status: 'auto_approved', points_held: 120, quantity: 2, hold_expires_at: 'x', ...over }];
  const rules = (over = {}) => [
    [/SELECT schedule_id, location_id, submission_id, user_id, status FROM schedules WHERE schedule_id = \? FOR UPDATE/, over.schedule ?? scheduled()],
    [/SELECT \* FROM submissions WHERE submission_id = \? FOR UPDATE/, over.submission ?? held()],
    [/AS late/, [{ late: over.late ?? 0 }]],
    [/SELECT points_balance FROM users/, [{ points_balance: 10 }]],
    [/FROM schedules sc/, [{ schedule_id: 7, location_id: 3, submission_id: 5, user_id: 4, status: 'completed', d: '2099-01-02', t: '14:30', t_end: '15:00', points_awarded: 120, points_held: 0, latitude: 3, longitude: 101 }]],
  ];

  test('completing gives the held points once, approves the photo and tells the resident', async () => {
    db.setRules(rules());
    const res = await schedules.completeBooking(9, { locationId: 3 }, 7);
    expect(res.points).toBe(120);
    expect(db.paramsOf('INSERT INTO point_transactions')).toEqual([4, 5, 120, 130, 'Drop-off confirmed at the branch (2 items)', 9]);
    expect(db.paramsOf('UPDATE submissions SET status')).toEqual(['approved', 120, 9, 5]);
    expect(db.ran("SET status = 'completed'")).toBe(true);
    expect(db.conn.commit).toHaveBeenCalled();
    expect(notifyUser).toHaveBeenCalledWith(4, expect.objectContaining({ type: 'points_earned' }));
  });

  test('the branch can give different points than the AI estimate, with a reason', async () => {
    db.setRules(rules());
    const res = await schedules.completeBooking(9, { locationId: 3 }, 7, { points: 80, reason: 'One bottle was dirty' });
    expect(res.points).toBe(80);
    const ledger = db.paramsOf('INSERT INTO point_transactions');
    expect(ledger.slice(2, 4)).toEqual([80, 90]);
    expect(ledger[4]).toContain('One bottle was dirty');
    expect(db.paramsOf('UPDATE submissions SET status')).toEqual(['approved', 80, 9, 5]);
    const audit = JSON.parse(db.paramsOf("INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, 'complete_booking'")[2]);
    expect(audit).toMatchObject({ points: 80, estimate: 120, adjusted: true, pointsReason: 'One bottle was dirty' });
  });

  test('a changed number needs a reason and must be between 1 and 10000', async () => {
    db.setRules(rules());
    await expect(schedules.completeBooking(9, { locationId: 3 }, 7, { points: 80 })).rejects.toMatchObject({ status: 400 });
    await expect(schedules.completeBooking(9, { locationId: 3 }, 7, { points: 80, reason: ' ' })).rejects.toMatchObject({ status: 400 });
    await expect(schedules.completeBooking(9, { locationId: 3 }, 7, { points: 0, reason: 'None' })).rejects.toMatchObject({ status: 400 });
    await expect(schedules.completeBooking(9, { locationId: 3 }, 7, { points: 10001, reason: 'Too many' })).rejects.toMatchObject({ status: 400 });
    expect(db.ran('INSERT INTO point_transactions')).toBe(false);
  });

  test('giving the same number as the estimate needs no reason', async () => {
    db.setRules(rules());
    const res = await schedules.completeBooking(9, { locationId: 3 }, 7, { points: 120 });
    expect(res.points).toBe(120);
  });

  test('a branch manager cannot complete a booking of another branch', async () => {
    db.setRules(rules());
    await expect(schedules.completeBooking(9, { locationId: 8 }, 7)).rejects.toMatchObject({ status: 404 });
    expect(db.ran('INSERT INTO point_transactions')).toBe(false);
  });

  test('a booking that is already closed gives nothing a second time', async () => {
    db.setRules(rules({ schedule: scheduled({ status: 'completed' }) }));
    await expect(schedules.completeBooking(9, { locationId: null }, 7)).rejects.toMatchObject({ status: 409 });
    expect(db.ran('INSERT INTO point_transactions')).toBe(false);
  });

  test('nothing is given when the points are no longer on hold or the deadline passed', async () => {
    db.setRules(rules({ submission: held({ status: 'expired', points_held: 0 }) }));
    await expect(schedules.completeBooking(9, { locationId: null }, 7)).rejects.toMatchObject({ status: 409 });
    db.setRules(rules({ late: 1 }));
    await expect(schedules.completeBooking(9, { locationId: null }, 7)).rejects.toMatchObject({ status: 409 });
    expect(db.ran('INSERT INTO point_transactions')).toBe(false);
    expect(db.conn.rollback).toHaveBeenCalled();
  });

  test('marking a booking missed respects the branch too', async () => {
    db.setRules([[/FROM schedules sc/, [{ schedule_id: 7, location_id: 3, status: 'scheduled', user_id: 4, location_name: 'Suria KLCC', d: '2099-01-02', t: '14:30', latitude: 3, longitude: 101 }]]]);
    await expect(schedules.markMissed(9, { locationId: 8 }, 7)).rejects.toMatchObject({ status: 404 });
    expect(db.ran("SET status = 'missed'")).toBe(false);
    await schedules.markMissed(9, { locationId: 3 }, 7);
    expect(db.ran("SET status = 'missed'")).toBe(true);
  });

  test('scope: a branch manager sees its branch, a manager with no branch sees nothing, others see all', () => {
    expect(schedules.scopeOf({ adminRole: 'branch_manager', branchLocationId: 3 })).toEqual({ locationId: 3 });
    expect(schedules.scopeOf({ adminRole: 'branch_manager', branchLocationId: null })).toEqual({ locationId: -1 });
    expect(schedules.scopeOf({ adminRole: 'super' })).toEqual({ locationId: null });
  });
});

describe('background work', () => {
  const late = { schedule_id: 7, user_id: 4, location_name: 'Suria KLCC', d: '2099-01-02', t: '14:30', item_description: 'Bottle' };

  test('bookings nobody came to become Missed', async () => {
    db.setRules([[/sc\.slot_end < DATE_SUB/, [late]]]);
    const done = await schedules.runScheduleMaintenance();
    expect(done.missed).toBe(1);
    expect(db.ran("UPDATE schedules SET status = 'missed'")).toBe(true);
  });

  test('held points past their deadline are lost, not given', async () => {
    db.setRules([[/hold_expires_at < NOW\(\)/, [{ submission_id: 5, user_id: 4, points_held: 120 }]]]);
    const done = await schedules.runScheduleMaintenance();
    expect(done.expired).toBe(1);
    expect(db.paramsOf('UPDATE submissions SET status')).toEqual(['expired', 5, 'auto_approved']);
    expect(db.ran("UPDATE schedules SET status = 'cancelled'")).toBe(true);
    expect(db.ran('INSERT INTO point_transactions')).toBe(false);
  });

  test('a reminder goes out once', async () => {
    db.setRules([[/sc\.reminded = 0/, [late]]]);
    const done = await schedules.runScheduleMaintenance();
    expect(done.reminded).toBe(1);
    expect(db.ran('SET reminded = 1')).toBe(true);
  });
});

describe('branch manager accounts', () => {
  const rules = (over = {}) => [
    [/SELECT location_id FROM drop_off_locations/, over.place ?? [{ location_id: 3 }]],
    [/SELECT 1 FROM users WHERE branch_location_id/, over.taken ?? []],
    [/INSERT INTO users/, { insertId: 9 }],
    [/FROM users WHERE user_id = \?/, [{ user_id: 9, name: 'Suria', email: 'suria.klcc@branch.ecosnap.local', username: 'suria.klcc', admin_role: 'branch_manager', branch_location_id: 3, branch_name: 'Suria KLCC', is_active: 1 }]],
  ];
  const input = { name: 'Suria KLCC branch', password: 'Password123', adminRole: 'branch_manager', username: 'suria.klcc', branchLocationId: 3 };

  test('has only the schedule and branch permissions', () => {
    expect(permissionsFor('branch_manager')).toEqual(['schedules', 'branch']);
    expect(permissionsFor('reviewer')).not.toContain('schedules');
    expect(permissionsFor('super')).toContain('schedules');
    expect(permissionsFor('super')).not.toContain('branch');
    expect(permissionsFor('branch_manager')).not.toContain('dashboard');
  });

  test('is created with a username and one branch, and a hashed password', async () => {
    db.setRules(rules());
    const admin = await createAdmin(1, input);
    const params = db.paramsOf('INSERT INTO users');
    expect(params.slice(0, 3)).toEqual(['Suria KLCC branch', 'suria.klcc@branch.ecosnap.local', 'suria.klcc']);
    expect(params[3]).toMatch(/^\$2[aby]\$/);
    expect(params.slice(-2)).toEqual(['branch_manager', 3]);
    expect(admin).toMatchObject({ adminRole: 'branch_manager', username: 'suria.klcc', branch: { id: 3, name: 'Suria KLCC' } });
  });

  test('needs a branch and a username, and the branch must exist and be free', async () => {
    db.setRules(rules());
    await expect(createAdmin(1, { ...input, branchLocationId: undefined })).rejects.toMatchObject({ status: 400 });
    await expect(createAdmin(1, { ...input, username: undefined })).rejects.toMatchObject({ status: 400 });
    db.setRules(rules({ place: [] }));
    await expect(createAdmin(1, input)).rejects.toMatchObject({ status: 404 });
    db.setRules(rules({ taken: [{ 1: 1 }] }));
    await expect(createAdmin(1, input)).rejects.toMatchObject({ status: 409 });
  });

  test('another administrator level still needs an email', async () => {
    db.setRules(rules());
    await expect(createAdmin(1, { name: 'Sam', password: 'Password123', adminRole: 'reviewer' })).rejects.toMatchObject({ status: 400 });
  });

  test('its level cannot be changed, but it can be switched off and its password reset', async () => {
    db.setRules([[/WHERE user_id = \? AND role = 'admin'/, [{ user_id: 9, admin_role: 'branch_manager', is_active: 1 }]], ...rules()]);
    await expect(updateAdmin(1, 9, { adminRole: 'reviewer' })).rejects.toMatchObject({ status: 400 });
    await expect(updateAdmin(1, 9, { adminRole: 'branch_manager' })).rejects.toMatchObject({ status: 400 });
    await updateAdmin(1, 9, { isActive: false, password: 'Another12345' });
    const params = db.paramsOf('UPDATE users SET');
    expect(params[0]).toBe(0);
    expect(params[1]).toMatch(/^\$2[aby]\$/);
  });

  test('a password can only be set here for a branch manager', async () => {
    db.setRules([[/WHERE user_id = \? AND role = 'admin'/, [{ user_id: 2, admin_role: 'reviewer', is_active: 1 }]]]);
    await expect(updateAdmin(1, 2, { password: 'Another12345' })).rejects.toMatchObject({ status: 400 });
  });
});

describe('the branch rejects the item at drop-off', () => {
  const rules = (over = {}) => [
    [/SELECT schedule_id, location_id, submission_id, user_id, status FROM schedules WHERE schedule_id = \? FOR UPDATE/, over.schedule ?? [{ schedule_id: 7, location_id: 3, submission_id: 5, user_id: 4, status: 'scheduled' }]],
    [/SELECT submission_id, status, points_held FROM submissions WHERE submission_id = \? FOR UPDATE/, over.submission ?? [{ submission_id: 5, status: 'auto_approved', points_held: 120 }]],
    [/FROM schedules sc/, [{ schedule_id: 7, location_id: 3, submission_id: 5, user_id: 4, status: 'cancelled', d: '2099-01-02', t: '14:30', t_end: '15:00', points_awarded: 0, points_held: 0, latitude: 3, longitude: 101 }]],
  ];

  test('rejecting removes the held points, closes the booking and tells the resident', async () => {
    db.setRules(rules());
    const booking = await schedules.rejectBooking(9, { locationId: 3 }, 7, 'The bottle was full of oil');
    expect(db.paramsOf('UPDATE submissions SET status')).toEqual(['rejected', 'The bottle was full of oil', 9, 5]);
    expect(db.ran("SET status = 'cancelled'")).toBe(true);
    expect(db.ran('INSERT INTO point_transactions')).toBe(false);
    expect(db.conn.commit).toHaveBeenCalled();
    const audit = JSON.parse(db.paramsOf("INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, 'reject_booking'")[2]);
    expect(audit).toMatchObject({ submissionId: 5, pointsLost: 120 });
    expect(notifyUser).toHaveBeenCalledWith(4, expect.objectContaining({ title: 'Drop-off not accepted' }));
    expect(booking.status).toBe('cancelled');
  });

  test('a closed booking or another branch cannot be rejected', async () => {
    db.setRules(rules({ schedule: [{ schedule_id: 7, location_id: 3, submission_id: 5, user_id: 4, status: 'completed' }] }));
    await expect(schedules.rejectBooking(9, { locationId: 3 }, 7, 'Wrong item')).rejects.toMatchObject({ status: 409 });
    db.setRules(rules());
    await expect(schedules.rejectBooking(9, { locationId: 8 }, 7, 'Wrong item')).rejects.toMatchObject({ status: 404 });
    expect(db.ran('UPDATE submissions SET status')).toBe(false);
  });
});
