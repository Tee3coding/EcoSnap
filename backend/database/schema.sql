-- =====================================================================
-- Smart Recycling Reward and Waste Classification System
-- MySQL 8.x schema + seed data
-- Run:  mysql -u root -p < schema.sql
-- =====================================================================

CREATE DATABASE IF NOT EXISTS smart_recycling
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE smart_recycling;

-- Drop in reverse dependency order so the script can be re-run in development.
SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS refresh_tokens, app_settings, tips, classification_logs, audit_logs,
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
  points_balance INT UNSIGNED  NOT NULL DEFAULT 0,
  is_active      TINYINT(1)    NOT NULL DEFAULT 1,
  last_login_at  DATETIME      NULL,
  created_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id),
  UNIQUE KEY uq_users_email (email)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 2. waste_categories  (categories and their point values)
-- ---------------------------------------------------------------------
CREATE TABLE waste_categories (
  category_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
  category_name   VARCHAR(50)  NOT NULL,
  points_per_unit INT UNSIGNED NOT NULL DEFAULT 0,
  description     VARCHAR(255) NULL,
  requires_review TINYINT(1)   NOT NULL DEFAULT 0,   -- 1 = always send to admin (e.g. e-waste)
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
  category_id       INT UNSIGNED NULL,                -- final category (after admin correction if any)
  ai_category_id    INT UNSIGNED NULL,                -- what Gemini predicted
  image_path        VARCHAR(500) NOT NULL,            -- local path or cloud URL
  image_hash        CHAR(64)     NULL,                -- SHA-256, duplicate detection
  confidence_score  DECIMAL(4,3) NULL,
  item_description  VARCHAR(255) NULL,
  ai_reason         VARCHAR(500) NULL,
  estimated_qty     TINYINT UNSIGNED NULL,            -- from Gemini
  quantity          TINYINT UNSIGNED NOT NULL DEFAULT 1,   -- used for points
  is_contaminated   TINYINT(1)   NOT NULL DEFAULT 0,
  image_quality     ENUM('good','blurry','dark','multiple_items') NULL,
  status            ENUM('processing','auto_approved','pending_review',
                         'approved','rejected','failed') NOT NULL DEFAULT 'processing',
  rejection_reason  VARCHAR(255) NULL,
  points_awarded    INT UNSIGNED NOT NULL DEFAULT 0,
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
  image_path     VARCHAR(500) NULL,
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
  status        ENUM('issued','used','expired','cancelled') NOT NULL DEFAULT 'issued',
  redeemed_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expires_at    DATETIME     NULL,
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
  type           ENUM('earn','redeem','adjustment','reversal') NOT NULL,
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
-- 7. device_tokens  (FCM push tokens)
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
-- 8. notifications  (in-app notification centre)
-- ---------------------------------------------------------------------
CREATE TABLE notifications (
  notification_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id         INT UNSIGNED NOT NULL,
  type            ENUM('points_earned','under_review','review_result',
                       'redemption','tip','system') NOT NULL,
  title           VARCHAR(120) NOT NULL,
  body            VARCHAR(500) NOT NULL,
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
-- 11. tips  (recycling tips for notifications)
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

-- ---------------------------------------------------------------------
-- 13. refresh_tokens  (optional: session renewal)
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

-- =====================================================================
-- SEED DATA
-- (The admin account is created by a Node script so the password is hashed with bcrypt.)
-- =====================================================================
INSERT INTO waste_categories (category_name, points_per_unit, description, requires_review) VALUES
 ('plastic', 10, 'Bottles, containers, packaging',          0),
 ('paper',    5, 'Paper, cardboard, cartons',                0),
 ('glass',   15, 'Glass bottles and jars',                   0),
 ('metal',   20, 'Aluminium cans, tins, metal scrap',        0),
 ('organic',  3, 'Food and garden waste',                    0),
 ('ewaste',  30, 'Batteries, cables, small electronics',     1),
 ('unclear',  0, 'Not recognisable or not waste',            1);

INSERT INTO app_settings (setting_key, setting_value, description) VALUES
 ('confidence_threshold',   '0.80', 'At or above this, auto-approve; below it, send to admin'),
 ('daily_submission_cap',   '10',   'Max submissions per user per day'),
 ('daily_points_cap',       '100',  'Max points a user can earn per day'),
 ('max_quantity',           '10',   'Max quantity a user can enter per submission'),
 ('voucher_expiry_days',    '30',   'Days until a simulated voucher expires'),
 ('prompt_version',         'v1',   'Active Gemini prompt version');

INSERT INTO rewards (reward_name, description, point_cost, stock_quantity) VALUES
 ('Eco Voucher (Small)',  'Simulated discount voucher',        200, 50),
 ('Eco Voucher (Large)',  'Simulated discount voucher',        500, 30),
 ('Reusable Water Bottle','Simulated physical reward',         800, 15),
 ('Canvas Tote Bag',      'Simulated physical reward',         400, 20),
 ('Plant Seed Kit',       'Simulated physical reward',         300, 25);

INSERT INTO tips (category_id, tip_text)
 SELECT category_id, 'Rinse plastic bottles and containers before recycling.' FROM waste_categories WHERE category_name='plastic';
INSERT INTO tips (category_id, tip_text)
 SELECT category_id, 'Keep paper dry and flatten cardboard boxes.' FROM waste_categories WHERE category_name='paper';
INSERT INTO tips (category_id, tip_text)
 SELECT category_id, 'Take batteries and old electronics to a proper e-waste drop-off point.' FROM waste_categories WHERE category_name='ewaste';
INSERT INTO tips (category_id, tip_text) VALUES
 (NULL, 'Take photos in good light with one item against a plain background.');
