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
  // Answers the EcoSnap team wrote for the recycling assistant (edited on the admin site)
  `CREATE TABLE IF NOT EXISTS chat_faq (
    faq_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
    question   VARCHAR(200) NOT NULL,
    answer     VARCHAR(1000) NOT NULL,
    keywords   VARCHAR(400) NOT NULL DEFAULT '',
    is_active  TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (faq_id)
  ) ENGINE=InnoDB`,
  // Thumbs on the assistant's typed answers: the rating and an optional comment. Deleted after one day.
  `CREATE TABLE IF NOT EXISTS chat_feedback (
    feedback_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id     INT UNSIGNED NOT NULL,
    rating      ENUM('up','down') NOT NULL,
    comment     VARCHAR(300) NULL,
    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (feedback_id),
    KEY idx_chat_feedback_created (created_at),
    CONSTRAINT fk_chat_feedback_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
  ) ENGINE=InnoDB`,
  // How many questions each resident has typed to the chat assistant today (nothing they wrote is stored)
  `CREATE TABLE IF NOT EXISTS chat_usage (
    user_id  INT UNSIGNED NOT NULL,
    day      DATE NOT NULL,
    messages INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (user_id, day),
    CONSTRAINT fk_chat_usage_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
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
  // Drop-off bookings: a resident brings an automatically approved item to a branch at a chosen time
  `CREATE TABLE IF NOT EXISTS schedules (
    schedule_id   INT UNSIGNED NOT NULL AUTO_INCREMENT,
    submission_id INT UNSIGNED NOT NULL,
    user_id       INT UNSIGNED NOT NULL,
    location_id   INT UNSIGNED NOT NULL,
    slot_start    DATETIME NOT NULL,
    slot_end      DATETIME NOT NULL,
    status        ENUM('scheduled','completed','missed','cancelled') NOT NULL DEFAULT 'scheduled',
    reminded      TINYINT(1) NOT NULL DEFAULT 0,
    completed_by  INT UNSIGNED NULL,
    completed_at  DATETIME NULL,
    created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (schedule_id),
    KEY idx_schedule_location_slot (location_id, slot_start),
    KEY idx_schedule_user (user_id, schedule_id),
    KEY idx_schedule_submission (submission_id, status),
    KEY idx_schedule_status_slot (status, slot_start),
    CONSTRAINT fk_schedule_submission FOREIGN KEY (submission_id) REFERENCES submissions(submission_id) ON DELETE CASCADE,
    CONSTRAINT fk_schedule_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
    CONSTRAINT fk_schedule_location FOREIGN KEY (location_id) REFERENCES drop_off_locations(location_id) ON DELETE CASCADE,
    CONSTRAINT fk_schedule_completed_by FOREIGN KEY (completed_by) REFERENCES users(user_id) ON DELETE SET NULL
  ) ENGINE=InnoDB`,
];

// Adds a value to the submission status list when it is not there yet
async function addStatusIfMissing(value) {
  const [rows] = await pool.query(
    `SELECT COLUMN_TYPE FROM information_schema.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'submissions' AND COLUMN_NAME = 'status'`
  );
  const type = rows[0]?.COLUMN_TYPE ?? '';
  if (!type || type.includes(`'${value}'`)) return;
  await pool.query(`ALTER TABLE submissions MODIFY COLUMN status ${type.replace(/\)$/, `,'${value}')`)} NOT NULL DEFAULT 'processing'`);
  console.log(`Migration: submissions.status can now be ${value}`);
}

async function addUniqueIfMissing(table, column, indexName) {
  const [rows] = await pool.query(
    `SELECT 1 FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND INDEX_NAME = ?`,
    [table, indexName]
  );
  if (!rows.length) await pool.query(`ALTER TABLE \`${table}\` ADD UNIQUE KEY \`${indexName}\` (\`${column}\`)`);
}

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
    // Branch managers sign in with a username and manage one drop-off location
    await addColumnIfMissing('users', 'username', 'VARCHAR(40) NULL');
    await addUniqueIfMissing('users', 'username', 'uq_users_username');
    await addColumnIfMissing('users', 'branch_location_id', 'INT UNSIGNED NULL');
    // Automatically approved photos: points are held until a branch confirms the drop-off
    await addColumnIfMissing('submissions', 'points_held', 'INT UNSIGNED NOT NULL DEFAULT 0');
    await addColumnIfMissing('submissions', 'hold_expires_at', 'DATETIME NULL');
    await addStatusIfMissing('expired');
    for (const sql of TABLES) await pool.query(sql);
  } catch (err) {
    console.error('Migration failed:', err.message);
  }
}
