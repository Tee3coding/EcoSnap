import { pool } from './db.js';

// Small automatic migrations for existing databases, run once when the server starts.
// (A fresh database built from schema.sql already has all of this.)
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

const TABLES = [
  // Which optional notifications a resident wants (no row = everything on)
  `CREATE TABLE IF NOT EXISTS user_notification_prefs (
    user_id       INT UNSIGNED NOT NULL,
    reminders     TINYINT(1) NOT NULL DEFAULT 1,
    community     TINYINT(1) NOT NULL DEFAULT 1,
    announcements TINYINT(1) NOT NULL DEFAULT 1,
    updated_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id),
    CONSTRAINT fk_prefs_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
  ) ENGINE=InnoDB`,
  `CREATE TABLE IF NOT EXISTS post_likes (
    post_id    INT UNSIGNED NOT NULL,
    user_id    INT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (post_id, user_id),
    KEY idx_post_likes_user (user_id),
    CONSTRAINT fk_plike_post FOREIGN KEY (post_id) REFERENCES posts(post_id) ON DELETE CASCADE,
    CONSTRAINT fk_plike_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
  ) ENGINE=InnoDB`,
  `CREATE TABLE IF NOT EXISTS comment_likes (
    comment_id INT UNSIGNED NOT NULL,
    user_id    INT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (comment_id, user_id),
    KEY idx_comment_likes_user (user_id),
    CONSTRAINT fk_clike_comment FOREIGN KEY (comment_id) REFERENCES comments(comment_id) ON DELETE CASCADE,
    CONSTRAINT fk_clike_user    FOREIGN KEY (user_id)    REFERENCES users(user_id)       ON DELETE CASCADE
  ) ENGINE=InnoDB`,
  `CREATE TABLE IF NOT EXISTS user_blocks (
    blocker_id INT UNSIGNED NOT NULL,
    blocked_id INT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (blocker_id, blocked_id),
    KEY idx_blocks_blocked (blocked_id),
    CONSTRAINT fk_block_blocker FOREIGN KEY (blocker_id) REFERENCES users(user_id) ON DELETE CASCADE,
    CONSTRAINT fk_block_blocked FOREIGN KEY (blocked_id) REFERENCES users(user_id) ON DELETE CASCADE
  ) ENGINE=InnoDB`,
  // A resident's report about a post, comment or user. One report per person per target.
  `CREATE TABLE IF NOT EXISTS reports (
    report_id   INT UNSIGNED NOT NULL AUTO_INCREMENT,
    reporter_id INT UNSIGNED NOT NULL,
    target_type ENUM('post','comment','user') NOT NULL,
    target_id   INT UNSIGNED NOT NULL,
    reason      VARCHAR(255) NOT NULL,
    status      ENUM('open','resolved','dismissed') NOT NULL DEFAULT 'open',
    handled_by  INT UNSIGNED NULL,
    handled_at  DATETIME NULL,
    note        VARCHAR(255) NULL,
    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (report_id),
    UNIQUE KEY uq_report_once (reporter_id, target_type, target_id),
    KEY idx_report_status (status, report_id),
    CONSTRAINT fk_report_reporter FOREIGN KEY (reporter_id) REFERENCES users(user_id) ON DELETE CASCADE,
    CONSTRAINT fk_report_handler  FOREIGN KEY (handled_by)  REFERENCES users(user_id) ON DELETE SET NULL
  ) ENGINE=InnoDB`,
  // One-time codes for "forgot password" (only a hash is stored)
  `CREATE TABLE IF NOT EXISTS password_resets (
    reset_id   INT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id    INT UNSIGNED NOT NULL,
    code_hash  CHAR(64) NOT NULL,
    expires_at DATETIME NOT NULL,
    attempts   TINYINT UNSIGNED NOT NULL DEFAULT 0,
    used       TINYINT(1) NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (reset_id),
    KEY idx_reset_user (user_id, reset_id),
    CONSTRAINT fk_reset_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
  ) ENGINE=InnoDB`,
  // One-time codes that prove an email address belongs to the person who registered (only a hash is stored)
  `CREATE TABLE IF NOT EXISTS email_verifications (
    verification_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id    INT UNSIGNED NOT NULL,
    code_hash  CHAR(64) NOT NULL,
    expires_at DATETIME NOT NULL,
    attempts   TINYINT UNSIGNED NOT NULL DEFAULT 0,
    used       TINYINT(1) NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (verification_id),
    KEY idx_verification_user (user_id, verification_id),
    CONSTRAINT fk_verification_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
  ) ENGINE=InnoDB`,
  // Places where residents can take their recycling (managed by administrators)
  `CREATE TABLE IF NOT EXISTS drop_off_locations (
    location_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
    name        VARCHAR(120) NOT NULL,
    address     VARCHAR(255) NOT NULL,
    area        VARCHAR(100) NOT NULL,
    latitude    DECIMAL(9,6) NOT NULL,
    longitude   DECIMAL(9,6) NOT NULL,
    hours       VARCHAR(120) NULL,
    accepts     VARCHAR(100) NOT NULL DEFAULT '',
    note        VARCHAR(255) NULL,
    is_active   TINYINT(1) NOT NULL DEFAULT 1,
    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (location_id),
    KEY idx_location_area (area)
  ) ENGINE=InnoDB`,
];

export async function runMigrations() {
  try {
    // Set when the author edits a post or comment, so the app can show "(edited)"
    await addColumnIfMissing('posts', 'edited_at', 'DATETIME NULL');
    await addColumnIfMissing('comments', 'edited_at', 'DATETIME NULL');
    // Administrator level: super, reviewer or moderator (NULL for residents)
    await addColumnIfMissing('users', 'admin_role', 'VARCHAR(20) NULL');
    await pool.query("UPDATE users SET admin_role = 'super' WHERE role = 'admin' AND admin_role IS NULL");
    // Existing accounts count as verified; only new registrations have to confirm their email
    await addColumnIfMissing('users', 'email_verified', 'TINYINT(1) NOT NULL DEFAULT 1');
    // Set once the "your voucher expires soon" reminder has been sent
    await addColumnIfMissing('redemptions', 'expiry_reminded', 'TINYINT(1) NOT NULL DEFAULT 0');
    for (const sql of TABLES) await pool.query(sql);
  } catch (err) {
    console.error('Migration failed:', err.message);
  }
}
