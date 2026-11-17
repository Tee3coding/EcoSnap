import { jest } from '@jest/globals';
import { createFakeDb } from '../helpers/fakeDb.js';

const db = createFakeDb();
jest.unstable_mockModule('../../src/config/db.js', () => ({ pool: db.pool }));
const assistant = await import('../../src/services/assistant.service.js');

beforeEach(() => db.calls.length = 0);

const row = (over = {}) => ({ faq_id: 3, question: 'How do I use my voucher?', answer: 'Show the code.', keywords: 'voucher,redeem', is_active: 1, updated_at: '2026-11-17', ...over });

describe('assistant admin', () => {
  test('the overview has the FAQ list, the numbers and the last 24 hours of comments', async () => {
    db.setRules([
      [/FROM chat_faq/, [row()]],
      [/SUM\(messages\)/, [{ n: 42 }]],
      [/SUM\(rating = 'up'\)/, [{ up: 18, down: 3 }]],
      [/FROM chat_feedback WHERE rating = 'down'/, [{ comment: 'Wrong answer', created_at: '2026-11-17' }]],
    ]);
    const o = await assistant.overview();
    expect(o.faqs[0]).toMatchObject({ id: 3, keywords: ['voucher', 'redeem'], isActive: true });
    expect(o.stats).toEqual({ questionsToday: 42, helpful: 18, notHelpful: 3 });
    expect(o.comments).toEqual([{ comment: 'Wrong answer', createdAt: '2026-11-17' }]);
    expect(db.ran('INTERVAL 1 DAY')).toBe(true);
  });

  test('adding an entry cleans the keywords and writes to the audit log', async () => {
    db.setRules([[/INSERT INTO chat_faq/, { insertId: 3 }], [/SELECT \* FROM chat_faq WHERE faq_id/, [row()]]]);
    await assistant.createFaq(1, { question: 'How do I use my voucher?', answer: 'Show the code.', keywords: [' Voucher ', 'REDEEM', 'voucher', '兑换'] });
    expect(db.paramsOf('INSERT INTO chat_faq')).toEqual(['How do I use my voucher?', 'Show the code.', 'voucher,redeem,兑换', 1]);
    expect(db.paramsOf('INSERT INTO audit_logs')).toEqual([1, 'create_faq', 3, expect.any(String)]);
  });

  test('editing keeps what is not sent, and an unknown entry is 404', async () => {
    db.setRules([[/SELECT \* FROM chat_faq WHERE faq_id/, [row()]]]);
    await assistant.updateFaq(1, 3, { isActive: false });
    expect(db.paramsOf('UPDATE chat_faq SET')).toEqual(['How do I use my voucher?', 'Show the code.', 'voucher,redeem', 0, 3]);
    db.setRules([[/SELECT \* FROM chat_faq WHERE faq_id/, []]]);
    await expect(assistant.updateFaq(1, 9, { answer: 'x' })).rejects.toMatchObject({ status: 404 });
  });

  test('deleting is recorded, and an unknown entry is 404', async () => {
    db.setRules([[/SELECT question FROM chat_faq/, [{ question: 'Q?' }]]]);
    await assistant.deleteFaq(1, 3);
    expect(db.ran('DELETE FROM chat_faq')).toBe(true);
    expect(db.paramsOf('INSERT INTO audit_logs')[1]).toBe('delete_faq');
    db.setRules([[/SELECT question FROM chat_faq/, []]]);
    await expect(assistant.deleteFaq(1, 9)).rejects.toMatchObject({ status: 404 });
  });
});
