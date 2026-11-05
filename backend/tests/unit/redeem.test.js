import { jest } from '@jest/globals';
import { createFakeDb } from '../helpers/fakeDb.js';

const db = createFakeDb();
const notifyUser = jest.fn();

jest.unstable_mockModule('../../src/config/db.js', () => ({ pool: db.pool }));
jest.unstable_mockModule('../../src/services/settings.service.js', () => ({
  getSettings: async () => ({ voucherExpiryDays: 30 }),
}));
jest.unstable_mockModule('../../src/services/notification.service.js', () => ({ notifyUser }));
jest.unstable_mockModule('../../src/services/storage.service.js', () => ({ publicUrl: () => null }));

const { redeemReward } = await import('../../src/services/reward.service.js');

const reward = { reward_id: 2, reward_name: 'Tote Bag', point_cost: 400, stock_quantity: 3, image_path: null };

function rules({ stock = 3, balance = 1000, dupCodes = 0 } = {}) {
  let dups = dupCodes;
  return [
    [/FROM rewards WHERE reward_id/, [{ ...reward, stock_quantity: stock }]],
    [/INSERT INTO redemptions/, () => {
      if (dups-- > 0) throw Object.assign(new Error('dup'), { code: 'ER_DUP_ENTRY' });
      return { insertId: 11 };
    }],
    [/SELECT points_balance/, [{ points_balance: balance }]],
    [/SELECT expires_at/, [{ expires_at: '2026-12-01 00:00:00' }]],
  ];
}

beforeEach(() => {
  db.calls.length = 0;
  jest.clearAllMocks();
});

describe('redeemReward', () => {
  test('spends the points, lowers stock once, and returns a voucher', async () => {
    db.setRules(rules({ stock: 3, balance: 1000 }));

    const res = await redeemReward(5, 2);

    expect(res.pointsSpent).toBe(400);
    expect(res.newBalance).toBe(600);
    expect(res.voucherCode).toMatch(/^ECO-[A-Z2-9]{4}-[A-Z2-9]{4}$/);
    expect(db.paramsOf('UPDATE users SET points_balance')).toEqual([600, 5]);
    expect(db.paramsOf('INSERT INTO point_transactions')).toEqual([5, 11, -400, 600, 'Redeemed: Tote Bag']);
    expect(db.ran('stock_quantity = stock_quantity - 1')).toBe(true);
    expect(db.conn.commit).toHaveBeenCalledTimes(1);
    expect(db.conn.rollback).not.toHaveBeenCalled();
    expect(db.conn.release).toHaveBeenCalledTimes(1);
    expect(notifyUser).toHaveBeenCalledWith(5, expect.objectContaining({ type: 'redemption' }));
  });

  test('locks the reward row so the last item cannot be taken twice', async () => {
    db.setRules(rules());
    await redeemReward(5, 2);
    expect(db.calls[0].sql).toMatch(/FROM rewards WHERE reward_id = \? AND is_active = 1 FOR UPDATE/);
  });

  test('retries when a voucher code is already taken', async () => {
    db.setRules(rules({ dupCodes: 2 }));
    const res = await redeemReward(5, 2);
    expect(res.id).toBe(11);
    expect(db.calls.filter((c) => c.sql.includes('INSERT INTO redemptions'))).toHaveLength(3);
  });

  test('refuses an out-of-stock reward and rolls back', async () => {
    db.setRules(rules({ stock: 0 }));

    await expect(redeemReward(5, 2)).rejects.toMatchObject({ status: 409 });

    expect(db.conn.rollback).toHaveBeenCalledTimes(1);
    expect(db.conn.commit).not.toHaveBeenCalled();
    expect(db.ran('INSERT INTO redemptions')).toBe(false);
    expect(notifyUser).not.toHaveBeenCalled();
  });

  test('refuses when the resident cannot afford it: no stock change, nothing committed', async () => {
    db.setRules(rules({ balance: 100 }));

    await expect(redeemReward(5, 2)).rejects.toMatchObject({ status: 400 });

    expect(db.conn.rollback).toHaveBeenCalledTimes(1);
    expect(db.conn.commit).not.toHaveBeenCalled();
    expect(db.ran('stock_quantity = stock_quantity - 1')).toBe(false);
    expect(notifyUser).not.toHaveBeenCalled();
  });

  test('reports an unknown or hidden reward as 404', async () => {
    db.setRules([[/FROM rewards WHERE reward_id/, []]]);
    await expect(redeemReward(5, 99)).rejects.toMatchObject({ status: 404 });
    expect(db.conn.rollback).toHaveBeenCalled();
  });
});
