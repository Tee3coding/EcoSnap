import { jest } from '@jest/globals';
import request from 'supertest';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { createFakeDb } from '../helpers/fakeDb.js';

// The whole Express app runs for real (routes, middleware, validation); only the database is fake.
const db = createFakeDb();
jest.unstable_mockModule('../../src/config/db.js', () => ({ pool: db.pool }));

const { default: app } = await import('../../src/app.js');

const token = (id) => jwt.sign({ sub: String(id) }, 'test-secret', { expiresIn: '1h' });
const auth = (id) => ({ Authorization: `Bearer ${token(id)}` });

// Users by id: what requireAuth finds in the database
const USERS = {
  1: { role: 'admin', admin_role: 'super', is_active: 1 },
  2: { role: 'admin', admin_role: 'reviewer', is_active: 1 },
  3: { role: 'admin', admin_role: 'moderator', is_active: 1 },
  4: { role: 'user', admin_role: null, is_active: 1 },
  5: { role: 'user', admin_role: null, is_active: 0 },
  6: { role: 'admin', admin_role: 'branch_manager', branch_location_id: 3, is_active: 1 },
  7: { role: 'admin', admin_role: 'branch_manager', branch_location_id: null, is_active: 1 },
};

beforeEach(async () => {
  db.calls.length = 0;
  const passwordHash = await bcrypt.hash('Correct1234', 4);
  db.setRules([
    [/SELECT role, admin_role, branch_location_id, is_active FROM users/, (p) => (USERS[p[0]] ? [USERS[p[0]]] : [])],
    [/SELECT \* FROM users WHERE email/, (p) =>
      p[0] === 'ben@example.com'
        ? [{ user_id: 4, name: 'Ben', email: 'ben@example.com', role: 'user', points_balance: 10, is_active: 1, password_hash: passwordHash }]
        : p[0] === 'boss@example.com'
          ? [{ user_id: 1, name: 'Boss', email: 'boss@example.com', role: 'admin', admin_role: 'super', is_active: 1, password_hash: passwordHash }]
          : []],
    [/COALESCE\(SUM\(status = 'scheduled'/, [{ today: 0, upcoming: 0, completed: 0, missed: 0 }]], // booking counts
    [/SUM\(messages\)/, [{ n: 0 }]], // assistant numbers
    [/SUM\(rating = 'up'\)/, [{ up: 0, down: 0 }]],
    [/FROM chat_faq WHERE faq_id/, [{ faq_id: 1, question: 'How do I use my voucher?', answer: 'Show the code.', keywords: 'voucher', is_active: 1, updated_at: '2026-11-17' }]],
    [/SELECT 1/, [{ 1: 1 }]],
    [/COUNT\(\*\) AS n/, [{ n: 0 }]], // list endpoints count their rows; there are none
  ]);
});

describe('health', () => {
  test('GET /api/health reports the database', async () => {
    const res = await request(app).get('/api/health');
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ status: 'ok', db: 'connected' });
  });
});

describe('login', () => {
  test('returns a token for the right password', async () => {
    const res = await request(app).post('/api/auth/login').send({ email: 'ben@example.com', password: 'Correct1234' });
    expect(res.status).toBe(200);
    expect(res.body.user).toMatchObject({ id: 4, role: 'user', pointsBalance: 10 });
    expect(jwt.verify(res.body.token, 'test-secret').sub).toBe('4');
  });

  test('rejects a wrong password and an unknown email the same way', async () => {
    const wrong = await request(app).post('/api/auth/login').send({ email: 'ben@example.com', password: 'nope' });
    const unknown = await request(app).post('/api/auth/login').send({ email: 'x@example.com', password: 'nope' });
    expect(wrong.status).toBe(401);
    expect(unknown.status).toBe(401);
    expect(wrong.body).toEqual(unknown.body);
  });

  test('validates the body', async () => {
    const res = await request(app).post('/api/auth/login').send({ email: 'not-an-email' });
    expect(res.status).toBe(400);
  });

  test('an administrator is refused when the request comes from the phone app', async () => {
    const phone = await request(app).post('/api/auth/login').set('X-Client', 'mobile').send({ email: 'boss@example.com', password: 'Correct1234' });
    expect(phone.status).toBe(403);
    expect(phone.body.token).toBeUndefined();
    const web = await request(app).post('/api/auth/login').set('X-Client', 'web').send({ email: 'boss@example.com', password: 'Correct1234' });
    expect(web.status).toBe(200);
  });

  test('a resident can still log in from the phone app', async () => {
    const res = await request(app).post('/api/auth/login').set('X-Client', 'mobile').send({ email: 'ben@example.com', password: 'Correct1234' });
    expect(res.status).toBe(200);
  });
});

describe('forgot password', () => {
  test('answers the same for a known and an unknown email', async () => {
    const known = await request(app).post('/api/auth/forgot-password').send({ email: 'ben@example.com' });
    const unknown = await request(app).post('/api/auth/forgot-password').send({ email: 'ghost@example.com' });
    expect(known.status).toBe(200);
    expect(unknown.status).toBe(200);
    expect(known.body).toEqual(unknown.body);
  });

  test('refuses a code that is not 6 digits', async () => {
    const res = await request(app).post('/api/auth/reset-password')
      .send({ email: 'ben@example.com', code: '12', newPassword: 'Newpassword1' });
    expect(res.status).toBe(400);
  });
});

describe('who may use the admin API', () => {
  test('no token: 401', async () => {
    expect((await request(app).get('/api/admin/stats')).status).toBe(401);
  });

  test('a resident: 403', async () => {
    expect((await request(app).get('/api/admin/stats').set(auth(4))).status).toBe(403);
  });

  test('a suspended account: 401', async () => {
    expect((await request(app).get('/api/admin/stats').set(auth(5))).status).toBe(401);
  });

  test('an unknown account: 401', async () => {
    expect((await request(app).get('/api/admin/stats').set(auth(99))).status).toBe(401);
  });

  test('a reviewer can review submissions but cannot manage administrators or read the audit log', async () => {
    expect((await request(app).get('/api/admin/submissions').set(auth(2))).status).toBe(200);
    expect((await request(app).get('/api/admin/admins').set(auth(2))).status).toBe(403);
    expect((await request(app).get('/api/admin/audit').set(auth(2))).status).toBe(403);
  });

  test('a moderator can open community reports but not reviews or rewards', async () => {
    expect((await request(app).get('/api/admin/reports').set(auth(3))).status).toBe(200);
    expect((await request(app).get('/api/admin/submissions').set(auth(3))).status).toBe(403);
    expect((await request(app).get('/api/admin/rewards').set(auth(3))).status).toBe(403);
  });

  test('a super administrator can open everything', async () => {
    expect((await request(app).get('/api/admin/admins').set(auth(1))).status).toBe(200);
    expect((await request(app).get('/api/admin/audit').set(auth(1))).status).toBe(200);
  });

  test('bulk review needs the review permission and validates the body', async () => {
    const body = { ids: [1], action: 'reject', reason: 'blurry' };
    expect((await request(app).post('/api/admin/submissions/bulk').set(auth(3)).send(body)).status).toBe(403);
    expect((await request(app).post('/api/admin/submissions/bulk').set(auth(2)).send({ ids: [], action: 'approve' })).status).toBe(400);
  });
});

describe('branch managers', () => {
  const get = (url, id = 6) => request(app).get(url).set(auth(id));

  test('can open the bookings and their own branch', async () => {
    expect((await get('/api/admin/schedules')).status).toBe(200);
    // the fake database has no branch row, so these are not 403 (they are let through) rather than 200
    expect((await get('/api/admin/my-branch')).status).not.toBe(403);
    expect((await get('/api/auth/me')).status).not.toBe(403);
  });

  test('cannot reach anything else, even the pages with no permission check', async () => {
    for (const url of [
      '/api/admin/stats', '/api/admin/ping', '/api/admin/users', '/api/admin/submissions', '/api/admin/rewards',
      '/api/admin/locations', '/api/admin/admins', '/api/admin/audit', '/api/admin/reports', '/api/admin/analytics',
      '/api/admin/export/users', '/api/rewards', '/api/me/points', '/api/community/feed', '/api/locations', '/api/schedules/mine',
    ]) {
      expect([url, (await get(url)).status]).toEqual([url, 403]);
    }
  });

  test('cannot post, change or delete outside the bookings either', async () => {
    expect((await request(app).post('/api/admin/locations').set(auth(6)).send({})).status).toBe(403);
    expect((await request(app).delete('/api/admin/locations/3').set(auth(6))).status).toBe(403);
    expect((await request(app).post('/api/admin/admins').set(auth(6)).send({})).status).toBe(403);
    expect((await request(app).post('/api/submissions').set(auth(6))).status).toBe(403);
  });

  test('a booking list is always limited to its own branch', async () => {
    await get('/api/admin/schedules?locationId=9');
    const listing = db.calls.find((c) => c.sql.includes('FROM schedules sc') && c.sql.includes('sc.location_id = ?'));
    expect(listing.params).toContain(3);
    expect(listing.params).not.toContain(9);
  });

  test('a manager with no branch sees no bookings at all', async () => {
    await get('/api/admin/schedules', 7);
    const listing = db.calls.find((c) => c.sql.includes('FROM schedules sc') && c.sql.includes('sc.location_id = ?'));
    expect(listing.params).toContain(-1);
  });

  test('the other administrators can still see every branch', async () => {
    await get('/api/admin/schedules?locationId=9', 1);
    const listing = db.calls.find((c) => c.sql.includes('FROM schedules sc') && c.sql.includes('sc.location_id = ?'));
    expect(listing.params).toContain(9);
  });
});

describe('chat assistant', () => {
  test('signed-in residents get the options; administrators and branch managers do not', async () => {
    const ok = await request(app).get('/api/chat/options').set(auth(4));
    expect(ok.status).toBe(200);
    expect(ok.body.options).toHaveLength(6);
    expect((await request(app).get('/api/chat/options').set(auth(1))).status).toBe(403);
    expect((await request(app).get('/api/chat/options').set(auth(6))).status).toBe(403);
    expect((await request(app).get('/api/chat/options')).status).toBe(401);
  });

  test('an unknown option and an empty or too long message are refused', async () => {
    expect((await request(app).post('/api/chat/option').set(auth(4)).send({ optionId: 'hack' })).status).toBe(400);
    expect((await request(app).post('/api/chat/message').set(auth(4)).send({ message: '   ' })).status).toBe(400);
    expect((await request(app).post('/api/chat/message').set(auth(4)).send({ message: 'x'.repeat(501) })).status).toBe(400);
    expect((await request(app).post('/api/chat/message').set(auth(4)).send({ message: 'hi', history: [{ role: 'system', text: 'x' }] })).status).toBe(400);
  });
});

describe('assistant feedback and the admin FAQ', () => {
  test('thumbs: residents only, and a rating is required', async () => {
    expect((await request(app).post('/api/chat/feedback').set(auth(4)).send({ rating: 'up' })).status).toBe(200);
    expect((await request(app).post('/api/chat/feedback').set(auth(4)).send({ rating: 'maybe' })).status).toBe(400);
    expect((await request(app).post('/api/chat/feedback').set(auth(1)).send({ rating: 'up' })).status).toBe(403);
    expect((await request(app).post('/api/chat/feedback').send({ rating: 'up' })).status).toBe(401);
  });

  test('only a super administrator (Messages permission) can open or edit the FAQ', async () => {
    expect((await request(app).get('/api/admin/assistant').set(auth(1))).status).toBe(200);
    for (const id of [2, 3, 4, 6]) {
      expect([id, (await request(app).get('/api/admin/assistant').set(auth(id))).status]).toEqual([id, 403]);
    }
    const faq = { question: 'How do I use my voucher?', answer: 'Show the code.', keywords: ['voucher'] };
    expect((await request(app).post('/api/admin/assistant/faq').set(auth(2)).send(faq)).status).toBe(403);
    expect((await request(app).post('/api/admin/assistant/faq').set(auth(1)).send({ question: 'x', answer: 'y' })).status).toBe(400);
    expect((await request(app).post('/api/admin/assistant/faq').set(auth(1)).send(faq)).status).toBe(201);
  });
});

describe('residents only', () => {
  test('an administrator cannot use the resident rewards list', async () => {
    expect((await request(app).get('/api/rewards').set(auth(1))).status).toBe(403);
  });

  test('a resident cannot redeem without being signed in', async () => {
    expect((await request(app).post('/api/rewards/1/redeem')).status).toBe(401);
  });
});

describe('unknown routes', () => {
  test('return a JSON 404', async () => {
    const res = await request(app).get('/api/nope');
    expect(res.status).toBe(404);
    expect(res.body).toHaveProperty('error');
  });
});
