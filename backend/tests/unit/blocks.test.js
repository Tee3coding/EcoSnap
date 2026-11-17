import { jest } from '@jest/globals';
import { createFakeDb } from '../helpers/fakeDb.js';

const db = createFakeDb();
jest.unstable_mockModule('../../src/config/db.js', () => ({ pool: db.pool }));

const { block, unblock, notBlockedSql, isBlockedBetween } = await import('../../src/services/social.service.js');

beforeEach(() => {
  db.calls.length = 0;
});

describe('blocking and unblocking', () => {
  test('blocking stores one row and ends any follow between the two', async () => {
    db.setRules([[/SELECT role FROM users/, [{ role: 'user' }]]]);
    await block(1, 2);
    expect(db.paramsOf('INSERT IGNORE INTO user_blocks')).toEqual([1, 2]);
    expect(db.ran('DELETE FROM follows')).toBe(true);
  });

  test('unblocking only removes the block row, so everything they posted shows again', async () => {
    const res = await unblock(1, 2);
    expect(res).toEqual({ userId: 2, blocked: false });
    expect(db.paramsOf('DELETE FROM user_blocks')).toEqual([1, 2]);
    // nothing about their posts or comments was changed: hiding is worked out from the block row when a list loads
    expect(db.ran('UPDATE posts')).toBe(false);
    expect(db.ran('UPDATE comments')).toBe(false);
  });

  test('lists hide a person only while a block row exists, in either direction', () => {
    const sql = notBlockedSql('p.user_id');
    expect(sql).toContain('blocker_id = ?');
    expect(sql).toContain('blocked_id = ?');
    expect(sql).toContain('FROM user_blocks');
  });

  test('once the row is gone nobody counts as blocked', async () => {
    db.setRules([[/FROM user_blocks/, []]]);
    expect(await isBlockedBetween(1, 2)).toBe(false);
    db.setRules([[/FROM user_blocks/, [{ 1: 1 }]]]);
    expect(await isBlockedBetween(1, 2)).toBe(true);
  });

  test('you cannot block yourself or an administrator', async () => {
    await expect(block(1, 1)).rejects.toMatchObject({ status: 400 });
    db.setRules([[/SELECT role FROM users/, [{ role: 'admin' }]]]);
    await expect(block(1, 2)).rejects.toMatchObject({ status: 400 });
  });
});
