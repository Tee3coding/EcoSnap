import { FAQS } from '../../scripts/faq-data.js';
import { matchFaqs, parseKeywords } from '../../src/utils/chat.js';

const asRows = FAQS.map((f, i) => ({ id: i, question: f.question, answer: f.answer, keywords: parseKeywords(f.keywords) }));

describe('the starter FAQ answers', () => {
  test('every entry fits the admin form limits, and no question repeats', () => {
    for (const f of FAQS) {
      expect(f.question.length).toBeGreaterThanOrEqual(3);
      expect(f.question.length).toBeLessThanOrEqual(200);
      expect(f.answer.length).toBeGreaterThanOrEqual(3);
      expect(f.answer.length).toBeLessThanOrEqual(1000);
      expect(parseKeywords(f.keywords).length).toBeGreaterThanOrEqual(3);
      expect(f.keywords.length).toBeLessThanOrEqual(12);
      for (const k of f.keywords) expect(k.length).toBeLessThanOrEqual(30);
    }
    expect(new Set(FAQS.map((f) => f.question)).size).toBe(FAQS.length);
  });

  test('each question finds its own answer first', () => {
    for (const f of FAQS) {
      const best = matchFaqs(f.question, asRows, 1)[0];
      expect([f.question, best?.question]).toEqual([f.question, f.question]);
    }
  });

  test.each([
    ['how to cancel my booking', 'Can I change or cancel my booking?'],
    ['i forgot my password', 'I forgot my password'],
    ['kenapa mata saya tertahan', 'Why are my points on hold?'],
    ['bagaimana nak guna baucar', 'How do I use my voucher?'],
    ['我忘记密码了', 'I forgot my password'],
    ['怎么预约投放', 'How do I book a drop-off?'],
    ['验证码没收到', 'I did not receive my verification code'],
    ['how do i block someone', 'How do I block or report someone?'],
  ])('"%s" finds the right answer', (question, expected) => {
    expect(matchFaqs(question, asRows, 1)[0]?.question).toBe(expected);
  });

  test('a question about something else finds nothing', () => {
    expect(matchFaqs('what is the weather today', asRows)).toEqual([]);
  });

  test('the answers do not state values an administrator can change', () => {
    const text = FAQS.map((f) => f.answer).join(' ').toLowerCase();
    expect(text).not.toMatch(/\b\d+ photos a day\b/);
    expect(text).not.toMatch(/\bvoucher.{0,30}\b\d+ days\b/);
  });
});
