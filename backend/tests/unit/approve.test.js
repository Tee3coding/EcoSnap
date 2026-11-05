import { jest } from '@jest/globals';
import { createFakeDb } from '../helpers/fakeDb.js';

const db = createFakeDb();
const notifyUser = jest.fn();
const renameSubmissionImage = jest.fn(async () => '/ecosnap/submissions/plastic_5.jpg');

jest.unstable_mockModule('../../src/config/db.js', () => ({ pool: db.pool }));
jest.unstable_mockModule('../../src/services/settings.service.js', () => ({
  getSettings: async () => ({ confidenceThreshold: 0.8 }),
}));
jest.unstable_mockModule('../../src/services/notification.service.js', () => ({
  notifyUser,
  prettyCategory: (c) => c,
}));
jest.unstable_mockModule('../../src/services/storage.service.js', () => ({
  renameSubmissionImage,
  fetchImage: jest.fn(),
  publicUrl: () => null,
}));

const { approveSubmission, rejectSubmission, bulkReview } = await import('../../src/services/review.service.js');

const plastic = { category_id: 1, category_name: 'plastic', points_per_unit: 10 };
const unclear = { category_id: 7, category_name: 'unclear', points_per_unit: 0 };

const submission = (over = {}) => ({
  submission_id: 5, user_id: 7, status: 'pending_review', reviewed_by: null,
  ai_category_id: 1, quantity: 3, image_path: '/ecosnap/submissions/EcoSnap_5.jpg', ...over,
});

function rules({ sub = submission(), cat = plastic, balance = 50 } = {}) {
  return [
    [/FROM submissions WHERE submission_id = \? FOR UPDATE/, sub ? [sub] : []],
    [/FROM waste_categories/, [cat]],
    [/SELECT points_balance/, [{ points_balance: balance }]],
  ];
}

beforeEach(() => {
  db.calls.length = 0;
  jest.clearAllMocks();
});

describe('approveSubmission', () => {
  test('uses the AI category and stored quantity, and credits points x quantity', async () => {
    db.setRules(rules());

    const res = await approveSubmission(1, 5, {});

    expect(res).toMatchObject({ status: 'approved', category: 'plastic', quantity: 3, pointsAwarded: 30, newBalance: 80 });
    expect(db.paramsOf('UPDATE users SET points_balance')).toEqual([80, 7]);
    // user_id, submission_id, amount, balance_after, note, created_by
    expect(db.paramsOf('INSERT INTO point_transactions').slice(0, 4)).toEqual([7, 5, 30, 80]);
    expect(db.ran("'approve_submission'")).toBe(true); // audit log
    expect(db.conn.commit).toHaveBeenCalledTimes(1);
    expect(notifyUser).toHaveBeenCalledWith(7, expect.objectContaining({ type: 'points_earned' }));
  });

  test('lets the admin change the quantity', async () => {
    db.setRules(rules());
    const res = await approveSubmission(1, 5, { quantity: 5 });
    expect(res.pointsAwarded).toBe(50);
  });

  test('renames the photo after the commit, and a failed rename does not undo the approval', async () => {
    db.setRules(rules());
    renameSubmissionImage.mockRejectedValueOnce(new Error('ImageKit down'));
    const spy = jest.spyOn(console, 'error').mockImplementation(() => {});

    const res = await approveSubmission(1, 5, {});

    expect(res.status).toBe('approved');
    expect(db.conn.commit).toHaveBeenCalled();
    expect(db.conn.rollback).not.toHaveBeenCalled();
    spy.mockRestore();
  });

  test('refuses a submission that was already reviewed (409) and writes nothing', async () => {
    db.setRules(rules({ sub: submission({ status: 'approved', reviewed_by: 1 }) }));

    await expect(approveSubmission(1, 5, {})).rejects.toMatchObject({ status: 409 });

    expect(db.conn.rollback).toHaveBeenCalledTimes(1);
    expect(db.ran('UPDATE users')).toBe(false);
  });

  test('refuses an admin-rejected submission but reopens one the AI rejected automatically', async () => {
    db.setRules(rules({ sub: submission({ status: 'rejected', reviewed_by: 1 }) }));
    await expect(approveSubmission(1, 5, {})).rejects.toMatchObject({ status: 409 });

    db.calls.length = 0;
    db.setRules(rules({ sub: submission({ status: 'rejected', reviewed_by: null }) }));
    const res = await approveSubmission(1, 5, {});
    expect(res).toMatchObject({ status: 'approved', reopened: true });
  });

  test('refuses a category that gives no points', async () => {
    db.setRules(rules({ cat: unclear }));
    await expect(approveSubmission(1, 5, {})).rejects.toMatchObject({ status: 400 });
    expect(db.ran('UPDATE users')).toBe(false);
  });

  test('refuses a quantity outside 1 to 100', async () => {
    db.setRules(rules());
    await expect(approveSubmission(1, 5, { quantity: 101 })).rejects.toMatchObject({ status: 400 });
    await expect(approveSubmission(1, 5, { quantity: 0 })).rejects.toMatchObject({ status: 400 });
  });

  test('changing the points by hand needs a reason', async () => {
    db.setRules(rules());
    await expect(approveSubmission(1, 5, { points: 99 })).rejects.toMatchObject({ status: 400 });

    db.setRules(rules());
    const res = await approveSubmission(1, 5, { points: 99, pointsReason: 'Heavy bag' });
    expect(res).toMatchObject({ pointsAwarded: 99, formulaPoints: 30, adjusted: true });
  });

  test('reports a missing submission as 404', async () => {
    db.setRules(rules({ sub: null }));
    await expect(approveSubmission(1, 404, {})).rejects.toMatchObject({ status: 404 });
  });
});

describe('rejectSubmission', () => {
  test('rejects a waiting submission, logs it, and tells the resident', async () => {
    db.setRules([
      [/UPDATE submissions/, { affectedRows: 1 }],
      [/SELECT user_id FROM submissions/, [{ user_id: 7 }]],
    ]);

    const res = await rejectSubmission(1, 5, 'Photo is blurry');

    expect(res).toMatchObject({ status: 'rejected', rejectionReason: 'Photo is blurry' });
    expect(db.ran("'reject_submission'")).toBe(true);
    expect(notifyUser).toHaveBeenCalledWith(7, expect.objectContaining({ type: 'review_result' }));
  });

  test('gives 409 when it was already reviewed and 404 when it does not exist', async () => {
    db.setRules([[/UPDATE submissions/, { affectedRows: 0 }], [/SELECT status FROM submissions/, [{ status: 'approved' }]]]);
    await expect(rejectSubmission(1, 5, 'x y z')).rejects.toMatchObject({ status: 409 });

    db.setRules([[/UPDATE submissions/, { affectedRows: 0 }], [/SELECT status FROM submissions/, []]]);
    await expect(rejectSubmission(1, 5, 'x y z')).rejects.toMatchObject({ status: 404 });
  });
});

describe('bulkReview', () => {
  test('continues after one submission fails and reports it', async () => {
    db.setRules([
      [/FROM submissions WHERE submission_id = \? FOR UPDATE/, (p) =>
        [p[0] === 6 ? submission({ submission_id: 6, status: 'approved', reviewed_by: 1 }) : submission({ submission_id: p[0] })]],
      [/FROM waste_categories/, [plastic]],
      [/SELECT points_balance/, [{ points_balance: 0 }]],
    ]);

    const res = await bulkReview(1, { ids: [5, 6, 8], action: 'approve' });

    expect(res.done).toEqual([5, 8]);
    expect(res.failed).toEqual([{ id: 6, error: expect.stringContaining('already been reviewed') }]);
  });

  test('needs at least one id, at most 50, and a reason to reject', async () => {
    await expect(bulkReview(1, { ids: [], action: 'approve' })).rejects.toMatchObject({ status: 400 });
    await expect(bulkReview(1, { ids: Array.from({ length: 51 }, (_, i) => i + 1), action: 'approve' }))
      .rejects.toMatchObject({ status: 400 });
    await expect(bulkReview(1, { ids: [1], action: 'reject' })).rejects.toMatchObject({ status: 400 });
  });
});
