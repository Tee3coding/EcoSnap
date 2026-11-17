-- =====================================================================
-- EcoSnap: Smart Recycling Reward and Waste Classification System
-- MySQL 8.x schema, structure only (17 tables)
-- Last reviewed: 2026-10-28. Community feature added: posts, comments, follows,
-- profile columns on users, and related_type/related_id on notifications.
-- Admin features added: reward images, comment moderation (status), user warnings.
-- Run:  mysql -u root -p < schema.sql
-- WARNING: this DROPS and recreates every table. Use it on a development
-- database only. It creates the structure only. Afterwards, run:
--   mysql -u root -p < seed.sql          (categories, settings, rewards, tips)
--   node scripts/seed-admin.js admin@ecosnap.com "Admin@12345"   (admin account)
-- =====================================================================

CREATE DATABASE IF NOT EXISTS ecosnap
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE ecosnap;

-- Drop in reverse dependency order so the script can be re-run in development.
SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS schedules, email_verifications,password_resets,reports, user_blocks, comment_likes, post_likes, user_notification_prefs, motivation_messages, user_warnings, comments, posts, follows, refresh_tokens, app_settings, tips, classification_logs, audit_logs,
  notifications, device_tokens, point_transactions, redemptions, rewards,
  submissions, waste_categories, users;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------
-- 1. users  (residents and administrators)
-- ---------------------------------------------------------------------
CREATE TABLE users (
  user_id        INT UNSIGNED NOT NULL AUTO_INCREMENT,
  name           VARCHAR(100)  NOT NULL,
  email          VARCHAR(255)  NOT NULL,
  password_hash  VARCHAR(255)  NOT NULL,
  role           ENUM('user','admin') NOT NULL DEFAULT 'user',
  admin_role     VARCHAR(20)   NULL,                  -- administrators only: super, reviewer or moderator
  username       VARCHAR(40)   NULL,                  -- branch managers sign in with this instead of an email
  branch_location_id INT UNSIGNED NULL,               -- branch managers only: the one drop-off location they manage
  email_verified TINYINT(1)    NOT NULL DEFAULT 1,    -- new registrations start at 0 until the emailed code is entered
  avatar_path    VARCHAR(500)  NULL,                  -- profile picture: ImageKit path, public file
  avatar_file_id VARCHAR(64)   NULL,
  bio            VARCHAR(150)  NULL,
  location       VARCHAR(100)  NULL,
  gender         ENUM('male','female','other','prefer_not_to_say') NULL,   -- private: only the owner and admins see it
  age            TINYINT UNSIGNED NULL,                                    -- private, 13 to 120
  points_balance INT UNSIGNED  NOT NULL DEFAULT 0,
  is_active      TINYINT(1)    NOT NULL DEFAULT 1,
  last_login_at  DATETIME      NULL,
  created_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id),
  UNIQUE KEY uq_users_email (email),
  UNIQUE KEY uq_users_username (username),
  CONSTRAINT chk_user_age CHECK (age IS NULL OR age BETWEEN 13 AND 120)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 2. waste_categories  (categories and their point values)
-- ---------------------------------------------------------------------
CREATE TABLE waste_categories (
  category_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
  category_name   VARCHAR(50)  NOT NULL,
  points_per_unit INT UNSIGNED NOT NULL DEFAULT 0,
  description     VARCHAR(255) NULL,
  requires_review TINYINT(1)   NOT NULL DEFAULT 0,   -- legacy flag: not used for routing now, every submission waits for an admin
  is_active       TINYINT(1)   NOT NULL DEFAULT 1,
  created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (category_id),
  UNIQUE KEY uq_category_name (category_name)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 3. submissions  (one row per photo a resident submits)
-- ---------------------------------------------------------------------
CREATE TABLE submissions (
  submission_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id           INT UNSIGNED NOT NULL,
  category_id       INT UNSIGNED NULL,                -- final category: NULL until an admin approves, then the confirmed one
  ai_category_id    INT UNSIGNED NULL,                -- what Gemini predicted
  image_path        VARCHAR(500) NOT NULL,            -- ImageKit path, e.g. /ecosnap/submissions/plastic_57.jpg
  image_file_id     VARCHAR(64)  NULL,                -- ImageKit file ID (needed to rename/delete)
  image_hash        CHAR(64)     NULL,                -- SHA-256 of the JPEG, duplicate detection
  confidence_score  DECIMAL(4,3) NULL,
  item_description  VARCHAR(255) NULL,
  ai_reason         VARCHAR(500) NULL,
  estimated_qty     TINYINT UNSIGNED NULL,            -- from Gemini
  quantity          TINYINT UNSIGNED NOT NULL DEFAULT 1,   -- used for points
  is_contaminated   TINYINT(1)   NOT NULL DEFAULT 0,
  image_quality     ENUM('good','blurry','dark','multiple_items') NULL,
  status            ENUM('processing','auto_approved','pending_review',
                         'approved','rejected','failed','expired') NOT NULL DEFAULT 'processing',
                                                    -- in use: processing, pending_review, approved, rejected
                                                    -- reserved (not set by the code): auto_approved, failed
  rejection_reason  VARCHAR(255) NULL,
  points_awarded    INT UNSIGNED NOT NULL DEFAULT 0,
  points_held       INT UNSIGNED NOT NULL DEFAULT 0,  -- automatic approval: given when a branch confirms the drop-off
  hold_expires_at   DATETIME     NULL,                -- after this the held points are lost
  prompt_version    VARCHAR(20)  NULL,
  reviewed_by       INT UNSIGNED NULL,
  reviewed_at       DATETIME     NULL,
  submitted_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (submission_id),
  UNIQUE KEY uq_user_image (user_id, image_hash),
  KEY idx_sub_user_date (user_id, submitted_at),
  KEY idx_sub_status_date (status, submitted_at),
  KEY idx_sub_category (category_id),
  CONSTRAINT fk_sub_user      FOREIGN KEY (user_id)        REFERENCES users(user_id),
  CONSTRAINT fk_sub_category  FOREIGN KEY (category_id)    REFERENCES waste_categories(category_id),
  CONSTRAINT fk_sub_ai_cat    FOREIGN KEY (ai_category_id) REFERENCES waste_categories(category_id),
  CONSTRAINT fk_sub_reviewer  FOREIGN KEY (reviewed_by)    REFERENCES users(user_id) ON DELETE SET NULL,
  CONSTRAINT chk_confidence   CHECK (confidence_score IS NULL OR confidence_score BETWEEN 0 AND 1),
  CONSTRAINT chk_quantity     CHECK (quantity >= 1)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 4. rewards  (catalogue)
-- ---------------------------------------------------------------------
CREATE TABLE rewards (
  reward_id      INT UNSIGNED NOT NULL AUTO_INCREMENT,
  reward_name    VARCHAR(120) NOT NULL,
  description    VARCHAR(500) NULL,
  image_path     VARCHAR(500) NULL,                   -- ImageKit path of the reward picture (public file)
  image_file_id  VARCHAR(64)  NULL,
  point_cost     INT UNSIGNED NOT NULL,
  stock_quantity INT UNSIGNED NOT NULL DEFAULT 0,
  is_active      TINYINT(1)   NOT NULL DEFAULT 1,     -- soft delete
  created_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (reward_id),
  CONSTRAINT chk_point_cost CHECK (point_cost > 0)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 5. redemptions  (a user spends points on a reward)
-- ---------------------------------------------------------------------
CREATE TABLE redemptions (
  redemption_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id       INT UNSIGNED NOT NULL,
  reward_id     INT UNSIGNED NOT NULL,
  points_spent  INT UNSIGNED NOT NULL,
  voucher_code  VARCHAR(32)  NOT NULL,                -- simulated voucher
  status        ENUM('issued','used','expired','cancelled') NOT NULL DEFAULT 'issued',  -- used = set by an admin; expired is computed from expires_at; cancelled is reserved
  redeemed_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expires_at    DATETIME     NULL,
  expiry_reminded TINYINT(1)  NOT NULL DEFAULT 0,      -- 1 once the "expires soon" reminder was sent
  PRIMARY KEY (redemption_id),
  UNIQUE KEY uq_voucher_code (voucher_code),
  KEY idx_red_user_date (user_id, redeemed_at),
  CONSTRAINT fk_red_user   FOREIGN KEY (user_id)   REFERENCES users(user_id),
  CONSTRAINT fk_red_reward FOREIGN KEY (reward_id) REFERENCES rewards(reward_id)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 6. point_transactions  (ledger: every change to a balance)
-- ---------------------------------------------------------------------
CREATE TABLE point_transactions (
  transaction_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id        INT UNSIGNED NOT NULL,
  submission_id  INT UNSIGNED NULL,
  redemption_id  INT UNSIGNED NULL,
  type           ENUM('earn','redeem','adjustment','reversal') NOT NULL,  -- earn = admin-approved photo, redeem = reward, adjustment = admin correction, reversal is reserved
  amount         INT NOT NULL,                        -- +earn, -redeem
  balance_after  INT UNSIGNED NOT NULL,
  note           VARCHAR(255) NULL,
  created_by     INT UNSIGNED NULL,                   -- admin for adjustments
  created_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (transaction_id),
  UNIQUE KEY uq_tx_submission_type (submission_id, type),   -- a submission can only be credited once
  UNIQUE KEY uq_tx_redemption_type (redemption_id, type),
  KEY idx_tx_user_date (user_id, created_at),
  CONSTRAINT fk_tx_user       FOREIGN KEY (user_id)       REFERENCES users(user_id),
  CONSTRAINT fk_tx_submission FOREIGN KEY (submission_id) REFERENCES submissions(submission_id),
  CONSTRAINT fk_tx_redemption FOREIGN KEY (redemption_id) REFERENCES redemptions(redemption_id),
  CONSTRAINT fk_tx_creator    FOREIGN KEY (created_by)    REFERENCES users(user_id) ON DELETE SET NULL,
  CONSTRAINT chk_tx_amount    CHECK (amount <> 0)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 7. device_tokens  (FCM push tokens, one row per phone; in use)
-- ---------------------------------------------------------------------
CREATE TABLE device_tokens (
  token_id   INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id    INT UNSIGNED NOT NULL,
  fcm_token  VARCHAR(512) NOT NULL,
  platform   ENUM('android','web') NOT NULL DEFAULT 'android',
  updated_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (token_id),
  UNIQUE KEY uq_fcm_token (fcm_token),
  KEY idx_dev_user (user_id),
  CONSTRAINT fk_dev_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 8. notifications  (in-app notification list and log of pushes; in use)
-- ---------------------------------------------------------------------
CREATE TABLE notifications (
  notification_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id         INT UNSIGNED NOT NULL,
  type            ENUM('points_earned','under_review','review_result',
                       'redemption','tip','system',
                       'new_follower','new_post','post_comment','comment_reply') NOT NULL,
  title           VARCHAR(120) NOT NULL,
  body            VARCHAR(500) NOT NULL,
  related_type    VARCHAR(20)  NULL,                  -- 'post' or 'user': what to open when the notification is tapped
  related_id      INT UNSIGNED NULL,
  is_read         TINYINT(1)   NOT NULL DEFAULT 0,
  created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (notification_id),
  KEY idx_notif_user (user_id, is_read, created_at),
  CONSTRAINT fk_notif_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 9. audit_logs  (admin actions)
-- ---------------------------------------------------------------------
CREATE TABLE audit_logs (
  log_id      INT UNSIGNED NOT NULL AUTO_INCREMENT,
  actor_id    INT UNSIGNED NULL,
  action      VARCHAR(50)  NOT NULL,                  -- e.g. approve_submission, adjust_points
  target_type VARCHAR(50)  NOT NULL,                  -- submission, reward, user
  target_id   INT UNSIGNED NULL,
  details     JSON         NULL,
  created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (log_id),
  KEY idx_audit_actor (actor_id, created_at),
  KEY idx_audit_target (target_type, target_id),
  CONSTRAINT fk_audit_actor FOREIGN KEY (actor_id) REFERENCES users(user_id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 10. classification_logs  (raw Gemini responses for evaluation)
-- ---------------------------------------------------------------------
CREATE TABLE classification_logs (
  log_id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  submission_id  INT UNSIGNED NOT NULL,
  prompt_version VARCHAR(20)  NULL,
  model_name     VARCHAR(60)  NULL,
  raw_response   JSON         NULL,
  latency_ms     INT UNSIGNED NULL,
  success        TINYINT(1)   NOT NULL DEFAULT 1,
  error_message  VARCHAR(255) NULL,
  created_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (log_id),
  KEY idx_cls_submission (submission_id),
  CONSTRAINT fk_cls_submission FOREIGN KEY (submission_id) REFERENCES submissions(submission_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 11. tips  (recycling tips for notifications; not used yet)
-- ---------------------------------------------------------------------
CREATE TABLE tips (
  tip_id      INT UNSIGNED NOT NULL AUTO_INCREMENT,
  category_id INT UNSIGNED NULL,
  tip_text    VARCHAR(500) NOT NULL,
  is_active   TINYINT(1)   NOT NULL DEFAULT 1,
  PRIMARY KEY (tip_id),
  CONSTRAINT fk_tip_category FOREIGN KEY (category_id) REFERENCES waste_categories(category_id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 12. app_settings  (tunable rules without code changes)
-- ---------------------------------------------------------------------
CREATE TABLE app_settings (
  setting_key   VARCHAR(60)  NOT NULL,
  setting_value VARCHAR(255) NOT NULL,
  description   VARCHAR(255) NULL,
  updated_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (setting_key)
) ENGINE=InnoDB;

-- motivation_messages  (editable motivational lines; the backend also creates this table on first use)
CREATE TABLE IF NOT EXISTS motivation_messages (
  message_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  kind       VARCHAR(30)  NOT NULL,
  message    VARCHAR(255) NOT NULL,
  is_active  TINYINT(1)   NOT NULL DEFAULT 1,
  created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (message_id),
  KEY idx_motivation_kind (kind, is_active)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 13. refresh_tokens  (optional: session renewal; not used yet)
-- ---------------------------------------------------------------------
CREATE TABLE refresh_tokens (
  token_id   INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id    INT UNSIGNED NOT NULL,
  token_hash CHAR(64)     NOT NULL,
  expires_at DATETIME     NOT NULL,
  revoked    TINYINT(1)   NOT NULL DEFAULT 0,
  created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (token_id),
  UNIQUE KEY uq_refresh_hash (token_hash),
  CONSTRAINT fk_refresh_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 14. posts  (community posts, with an optional public image)
-- ---------------------------------------------------------------------
CREATE TABLE posts (
  post_id       INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id       INT UNSIGNED NOT NULL,
  content       VARCHAR(1000) NULL,
  image_path    VARCHAR(500)  NULL,                   -- ImageKit path, public file
  image_file_id VARCHAR(64)   NULL,
  status        ENUM('visible','hidden') NOT NULL DEFAULT 'visible',   -- hidden = moderated by an admin
  hidden_reason VARCHAR(255)  NULL,
  created_at    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  edited_at     DATETIME      NULL,                   -- set when the author edits the post
  PRIMARY KEY (post_id),
  KEY idx_post_user (user_id, post_id),
  KEY idx_post_status (status, post_id),
  CONSTRAINT fk_post_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 15. comments  (comments on posts and replies, one level deep)
-- ---------------------------------------------------------------------
CREATE TABLE comments (
  comment_id       INT UNSIGNED NOT NULL AUTO_INCREMENT,
  post_id          INT UNSIGNED NOT NULL,
  user_id          INT UNSIGNED NOT NULL,
  parent_id        INT UNSIGNED NULL,                 -- the top-level comment of the thread; NULL for a top-level comment
  reply_to_user_id INT UNSIGNED NULL,                 -- who is being replied to (shown as @name)
  content          VARCHAR(1000) NOT NULL,
  status           ENUM('visible','hidden') NOT NULL DEFAULT 'visible',   -- hidden = moderated by an admin
  hidden_reason    VARCHAR(255) NULL,
  created_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  edited_at        DATETIME NULL,                     -- set when the author edits the comment
  PRIMARY KEY (comment_id),
  KEY idx_comment_post (post_id, comment_id),
  KEY idx_comment_parent (parent_id),
  CONSTRAINT fk_comment_post   FOREIGN KEY (post_id)          REFERENCES posts(post_id)       ON DELETE CASCADE,
  CONSTRAINT fk_comment_user   FOREIGN KEY (user_id)          REFERENCES users(user_id)       ON DELETE CASCADE,
  CONSTRAINT fk_comment_parent FOREIGN KEY (parent_id)        REFERENCES comments(comment_id) ON DELETE CASCADE,
  CONSTRAINT fk_comment_reply  FOREIGN KEY (reply_to_user_id) REFERENCES users(user_id)       ON DELETE SET NULL
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 16. follows  (who follows whom; a user cannot follow themselves, enforced by the API)
-- ---------------------------------------------------------------------
CREATE TABLE follows (
  follower_id  INT UNSIGNED NOT NULL,
  following_id INT UNSIGNED NOT NULL,
  created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (follower_id, following_id),
  KEY idx_follow_following (following_id, created_at),
  CONSTRAINT fk_follow_follower  FOREIGN KEY (follower_id)  REFERENCES users(user_id) ON DELETE CASCADE,
  CONSTRAINT fk_follow_following FOREIGN KEY (following_id) REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 17. user_warnings  (warnings an administrator sends to a resident)
-- ---------------------------------------------------------------------
CREATE TABLE user_warnings (
  warning_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id    INT UNSIGNED NOT NULL,
  admin_id   INT UNSIGNED NULL,
  reason     VARCHAR(255) NOT NULL,
  created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (warning_id),
  KEY idx_warning_user (user_id, warning_id),
  CONSTRAINT fk_warning_user  FOREIGN KEY (user_id)  REFERENCES users(user_id) ON DELETE CASCADE,
  CONSTRAINT fk_warning_admin FOREIGN KEY (admin_id) REFERENCES users(user_id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 18. likes, blocks, reports, notification preferences, password resets
--     (the backend also creates these automatically on startup for older databases)
-- ---------------------------------------------------------------------
CREATE TABLE user_notification_prefs (
  user_id       INT UNSIGNED NOT NULL,
  reminders     TINYINT(1) NOT NULL DEFAULT 1,
  community     TINYINT(1) NOT NULL DEFAULT 1,
  announcements TINYINT(1) NOT NULL DEFAULT 1,
  updated_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id),
  CONSTRAINT fk_prefs_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE post_likes (
  post_id    INT UNSIGNED NOT NULL,
  user_id    INT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (post_id, user_id),
  KEY idx_post_likes_user (user_id),
  CONSTRAINT fk_plike_post FOREIGN KEY (post_id) REFERENCES posts(post_id) ON DELETE CASCADE,
  CONSTRAINT fk_plike_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE comment_likes (
  comment_id INT UNSIGNED NOT NULL,
  user_id    INT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (comment_id, user_id),
  KEY idx_comment_likes_user (user_id),
  CONSTRAINT fk_clike_comment FOREIGN KEY (comment_id) REFERENCES comments(comment_id) ON DELETE CASCADE,
  CONSTRAINT fk_clike_user    FOREIGN KEY (user_id)    REFERENCES users(user_id)       ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE user_blocks (
  blocker_id INT UNSIGNED NOT NULL,
  blocked_id INT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (blocker_id, blocked_id),
  KEY idx_blocks_blocked (blocked_id),
  CONSTRAINT fk_block_blocker FOREIGN KEY (blocker_id) REFERENCES users(user_id) ON DELETE CASCADE,
  CONSTRAINT fk_block_blocked FOREIGN KEY (blocked_id) REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE reports (
  report_id   INT UNSIGNED NOT NULL AUTO_INCREMENT,
  reporter_id INT UNSIGNED NOT NULL,
  target_type ENUM(post,comment,user) NOT NULL,
  target_id   INT UNSIGNED NOT NULL,
  reason      VARCHAR(255) NOT NULL,
  status      ENUM(open,resolved,dismissed) NOT NULL DEFAULT open,
  handled_by  INT UNSIGNED NULL,
  handled_at  DATETIME NULL,
  note        VARCHAR(255) NULL,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (report_id),
  UNIQUE KEY uq_report_once (reporter_id, target_type, target_id),
  KEY idx_report_status (status, report_id),
  CONSTRAINT fk_report_reporter FOREIGN KEY (reporter_id) REFERENCES users(user_id) ON DELETE CASCADE,
  CONSTRAINT fk_report_handler  FOREIGN KEY (handled_by)  REFERENCES users(user_id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE password_resets (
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
) ENGINE=InnoDB;

CREATE TABLE email_verifications (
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
) ENGINE=InnoDB;
