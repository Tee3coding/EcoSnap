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
};

beforeEach(async () => {
  db.calls.length = 0;
  const passwordHash = await bcrypt.hash('Correct1234', 4);
  db.setRules([
    [/SELECT role, admin_role, is_active FROM users/, (p) => (USERS[p[0]] ? [USERS[p[0]]] : [])],
    [/SELECT \* FROM users WHERE email/, (p) =>
      p[0] === 'ben@example.com'
        ? [{ user_id: 4, name: 'Ben', email: 'ben@example.com', role: 'user', points_balance: 10, is_active: 1, password_hash: passwordHash }]
        : []],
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
