import { pool } from '../config/db.js';
import { AppError } from '../utils/error.js';
import { DEFAULTS, KINDS, pick } from '../utils/motivation.js';

// Motivational lines that admins can edit. The table is created on first use and
// filled with the built-in lines, so no manual migration is needed.
let ready = null;

function ensureTable() {
  ready ??= (async () => {
    await pool.query(`
      CREATE TABLE IF NOT EXISTS motivation_messages (
        message_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
        kind       VARCHAR(30)  NOT NULL,
        message    VARCHAR(255) NOT NULL,
        is_active  TINYINT(1)   NOT NULL DEFAULT 1,
        created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (message_id),
        KEY idx_motivation_kind (kind, is_active)
      ) ENGINE=InnoDB`);
    const [[{ n }]] = await pool.query('SELECT COUNT(*) AS n FROM motivation_messages');
    if (Number(n) === 0) {
      const rows = KINDS.flatMap((k) => DEFAULTS[k].map((m) => [k, m]));
      await pool.query('INSERT INTO motivation_messages (kind, message) VALUES ?', [rows]);
    }
  })().catch((err) => {
    ready = null; // try again next time
    throw err;
  });
  return ready;
}

const toDto = (r) => ({ id: r.message_id, kind: r.kind, message: r.message, isActive: Boolean(r.is_active) });

const checkKind = (kind) => {
  if (!KINDS.includes(kind)) throw new AppError(`kind must be one of: ${KINDS.join(', ')}`, 400);
};

export async function listMessages() {
  await ensureTable();
  const [rows] = await pool.query('SELECT * FROM motivation_messages ORDER BY kind, message_id');
  return rows.map(toDto);
}

export async function createMessage({ kind, message }) {
  checkKind(kind);
  await ensureTable();
  const [r] = await pool.query('INSERT INTO motivation_messages (kind, message) VALUES (?, ?)', [kind, message]);
  const [rows] = await pool.query('SELECT * FROM motivation_messages WHERE message_id = ?', [r.insertId]);
  return toDto(rows[0]);
}

export async function updateMessage(id, { message, isActive }) {
  await ensureTable();
  const fields = [];
  const params = [];
  if (message !== undefined) { fields.push('message = ?'); params.push(message); }
  if (isActive !== undefined) { fields.push('is_active = ?'); params.push(isActive ? 1 : 0); }
  if (!fields.length) throw new AppError('Nothing to update', 400);
  const [r] = await pool.query(`UPDATE motivation_messages SET ${fields.join(', ')} WHERE message_id = ?`, [...params, id]);
  if (r.affectedRows === 0) throw new AppError('Message not found', 404);
  const [rows] = await pool.query('SELECT * FROM motivation_messages WHERE message_id = ?', [id]);
  return toDto(rows[0]);
}

export async function deleteMessage(id) {
  await ensureTable();
  const [r] = await pool.query('DELETE FROM motivation_messages WHERE message_id = ?', [id]);
  if (r.affectedRows === 0) throw new AppError('Message not found', 404);
  return { id };
}

// One random active line for this kind (falls back to the built-in lines). Never throws.
export async function randomMessage(kind) {
  try {
    await ensureTable();
    const [rows] = await pool.query(
      'SELECT message FROM motivation_messages WHERE kind = ? AND is_active = 1', [kind]);
    if (rows.length) return pick(rows).message;
    // Admin switched every line of this kind off: send nothing extra for notifications,
    // but the daily reminder still needs a body, so it falls back below.
    return kind === 'daily' ? pick(DEFAULTS.daily) : null;
  } catch (err) {
    console.error('Could not load motivation messages:', err.message);
    return DEFAULTS[kind] ? pick(DEFAULTS[kind]) : null;
  }
}
