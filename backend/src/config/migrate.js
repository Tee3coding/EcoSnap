import { pool } from './db.js';

// Small automatic migrations for existing databases, run once when the server starts.
// (A fresh database built from schema.sql already has these columns.)
async function addColumnIfMissing(table, column, definition) {
  const [rows] = await pool.query(
    `SELECT 1 FROM information_schema.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?`,
    [table, column]
  );
  if (!rows.length) {
    await pool.query(`ALTER TABLE \`${table}\` ADD COLUMN \`${column}\` ${definition}`);
    console.log(`Migration: added ${table}.${column}`);
  }
}

export async function runMigrations() {
  try {
    // Set when the author edits a post or comment, so the app can show "(edited)"
    await addColumnIfMissing('posts', 'edited_at', 'DATETIME NULL');
    await addColumnIfMissing('comments', 'edited_at', 'DATETIME NULL');
  } catch (err) {
    console.error('Migration failed:', err.message);
  }
}
