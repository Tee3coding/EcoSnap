import { createFakeDb } from '../helpers/fakeDb.js';
import { calculatePoints, awardPoints, spendPoints } from '../../src/services/points.service.js';

describe('calculatePoints', () => {
  test('multiplies the category value by the quantity', () => {
    expect(calculatePoints(10, 3)).toBe(30);
    expect(calculatePoints(30, 1)).toBe(30);
    expect(calculatePoints(0, 5)).toBe(0);
  });
});

describe('awardPoints', () => {
  test('adds to the balance and writes an earn row in the ledger', async () => {
    const db = createFakeDb([[/SELECT points_balance/, [{ points_balance: 100 }]]]);

    const balance = await awardPoints(db.conn, { userId: 7, submissionId: 3, points: 25, adminId: 1, note: 'ok' });

    expect(balance).toBe(125);
    expect(db.conn.query.mock.calls[0][0]).toMatch(/FOR UPDATE/); // the user row is locked
    expect(db.paramsOf('UPDATE users SET points_balance')).toEqual([125, 7]);
    // user_id, submission_id, amount, balance_after, note, created_by
    expect(db.paramsOf('INSERT INTO point_transactions')).toEqual([7, 3, 25, 125, 'ok', 1]);
  });

  test('fails for a resident that does not exist', async () => {
    const db = createFakeDb([[/SELECT points_balance/, []]]);
    await expect(awardPoints(db.conn, { userId: 9, submissionId: 1, points: 5, adminId: 1, note: '' }))
      .rejects.toMatchObject({ status: 404 });
    expect(db.ran('UPDATE users')).toBe(false);
  });
});

describe('spendPoints', () => {
  test('subtracts points and records a negative redeem row', async () => {
    const db = createFakeDb([[/SELECT points_balance/, [{ points_balance: 500 }]]]);

    const balance = await spendPoints(db.conn, { userId: 7, redemptionId: 4, points: 200, note: 'Redeemed: Bag' });

    expect(balance).toBe(300);
    expect(db.paramsOf('UPDATE users SET points_balance')).toEqual([300, 7]);
    expect(db.paramsOf('INSERT INTO point_transactions')).toEqual([7, 4, -200, 300, 'Redeemed: Bag']);
  });

  test('can spend the exact balance', async () => {
    const db = createFakeDb([[/SELECT points_balance/, [{ points_balance: 200 }]]]);
    await expect(spendPoints(db.conn, { userId: 1, redemptionId: 1, points: 200, note: '' })).resolves.toBe(0);
  });

  test('refuses when the balance is too low and writes nothing', async () => {
    const db = createFakeDb([[/SELECT points_balance/, [{ points_balance: 150 }]]]);

    await expect(spendPoints(db.conn, { userId: 7, redemptionId: 4, points: 200, note: '' }))
      .rejects.toMatchObject({ status: 400, message: expect.stringContaining('50 more') });

    expect(db.ran('UPDATE users')).toBe(false);
    expect(db.ran('INSERT INTO point_transactions')).toBe(false);
  });
});
