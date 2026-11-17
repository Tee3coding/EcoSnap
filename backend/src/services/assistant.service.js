import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { parseKeywords } from '../utils/chat.js';

// Admin side of the recycling assistant: the FAQ entries it uses, and a look at today's feedback.
// Feedback is deleted after one day, so the counts and comments are always the last 24 hours.

const toDto = (r) => ({
  id: r.faq_id,
  question: r.question,
  answer: r.answer,
  keywords: parseKeywords(r.keywords),
  isActive: Boolean(r.is_active),
  updatedAt: r.updated_at,
});

const audit = (actorId, action, targetId, details) =>
  pool.query(
    `INSERT INTO audit_logs (actor_id, action, target_type, target_id, details) VALUES (?, ?, 'faq', ?, ?)`,
    [actorId, action, targetId, JSON.stringify(details)]
  );

export async function overview() {
  const [faqs] = await pool.query('SELECT * FROM chat_faq ORDER BY is_active DESC, updated_at DESC, faq_id DESC');
  const [[q]] = await pool.query('SELECT COALESCE(SUM(messages), 0) AS n FROM chat_usage WHERE day = CURDATE()');
  const [[f]] = await pool.query(
    `SELECT COALESCE(SUM(rating = 'up'), 0) AS up, COALESCE(SUM(rating = 'down'), 0) AS down FROM chat_feedback
     WHERE created_at >= DATE_SUB(NOW(), INTERVAL 1 DAY)`);
  const [comments] = await pool.query(
    `SELECT comment, created_at FROM chat_feedback WHERE rating = 'down' AND comment IS NOT NULL
     AND created_at >= DATE_SUB(NOW(), INTERVAL 1 DAY) ORDER BY feedback_id DESC LIMIT 20`);
  return {
    faqs: faqs.map(toDto),
    stats: { questionsToday: Number(q.n), helpful: Number(f.up), notHelpful: Number(f.down) },
    comments: comments.map((c) => ({ comment: c.comment, createdAt: c.created_at })),
  };
}

const fields = (d) => [d.question, d.answer, parseKeywords(d.keywords).join(','), d.isActive === false ? 0 : 1];

export async function createFaq(adminId, d) {
  const [r] = await pool.query('INSERT INTO chat_faq (question, answer, keywords, is_active) VALUES (?, ?, ?, ?)', fields(d));
  await audit(adminId, 'create_faq', r.insertId, { question: d.question });
  const [rows] = await pool.query('SELECT * FROM chat_faq WHERE faq_id = ?', [r.insertId]);
  return toDto(rows[0]);
}

export async function updateFaq(adminId, id, d) {
  const [rows] = await pool.query('SELECT * FROM chat_faq WHERE faq_id = ?', [id]);
  if (!rows.length) throw new AppError('FAQ not found', 404);
  const cur = rows[0];
  const next = {
    question: d.question ?? cur.question,
    answer: d.answer ?? cur.answer,
    keywords: d.keywords ?? cur.keywords,
    isActive: d.isActive === undefined ? Boolean(cur.is_active) : d.isActive,
  };
  await pool.query('UPDATE chat_faq SET question = ?, answer = ?, keywords = ?, is_active = ? WHERE faq_id = ?', [...fields(next), id]);
  await audit(adminId, 'update_faq', id, { changed: Object.keys(d) });
  const [after] = await pool.query('SELECT * FROM chat_faq WHERE faq_id = ?', [id]);
  return toDto(after[0]);
}

export async function deleteFaq(adminId, id) {
  const [rows] = await pool.query('SELECT question FROM chat_faq WHERE faq_id = ?', [id]);
  if (!rows.length) throw new AppError('FAQ not found', 404);
  await pool.query('DELETE FROM chat_faq WHERE faq_id = ?', [id]);
  await audit(adminId, 'delete_faq', id, { question: rows[0].question });
  return { id };
}
