-- =====================================================================
-- EcoSnap: seed data
-- Run AFTER schema.sql:   mysql -u root -p < seed.sql
-- Safe to run more than once, even on a live database: categories and settings are
-- updated in place, and rewards and tips are only inserted while their tables are empty,
-- so rewards you edit in the admin screens are never overwritten.
-- The admin account is NOT here, because its password must be hashed with bcrypt:
--   node scripts/seed-admin.js admin@ecosnap.com "Admin@12345"
-- =====================================================================

USE ecosnap;

-- ---------------------------------------------------------------------
-- Waste categories (names must match the Gemini prompt exactly)
-- ---------------------------------------------------------------------
INSERT INTO waste_categories (category_name, points_per_unit, description, requires_review) VALUES
 ('plastic', 10, 'Bottles, containers, packaging',          0),
 ('paper',    5, 'Paper, cardboard, cartons',                0),
 ('glass',   15, 'Glass bottles and jars',                   0),
 ('metal',   20, 'Aluminium cans, tins, metal scrap',        0),
 ('organic',  3, 'Food and garden waste',                    0),
 ('ewaste',  30, 'Batteries, cables, small electronics',     1),
 ('unclear',  0, 'Not recognisable or not waste',            1)
ON DUPLICATE KEY UPDATE
  points_per_unit = VALUES(points_per_unit),
  description     = VALUES(description),
  requires_review = VALUES(requires_review);

-- ---------------------------------------------------------------------
-- App settings (tunable rules)
-- ---------------------------------------------------------------------
INSERT INTO app_settings (setting_key, setting_value, description) VALUES
 ('confidence_threshold',   '0.80', 'Below this, the admin list marks a submission as low confidence (nothing is approved automatically)'),
 ('daily_submission_cap',   '10',   'Max submissions per user per day'),
 ('daily_post_cap',         '10',   'Max community posts per resident per day'),
 ('daily_points_cap',       '100',  'Reserved: not used yet'),
 ('max_quantity',           '10',   'Max quantity per photo at upload (admins can approve up to 100)'),
 ('voucher_expiry_days',    '30',   'Days until a simulated voucher expires'),
 ('prompt_version',         'v3',   'Informational: the active prompt version is PROMPT_VERSION in src/prompts/classification.v1.js')
ON DUPLICATE KEY UPDATE
  setting_value = VALUES(setting_value),
  description   = VALUES(description);

-- ---------------------------------------------------------------------
-- Sample rewards (only if the table is empty)
-- ---------------------------------------------------------------------
INSERT INTO rewards (reward_name, description, point_cost, stock_quantity)
SELECT seed.reward_name, seed.description, seed.point_cost, seed.stock_quantity
FROM (
  SELECT 'Eco Voucher (Small)'   AS reward_name, 'Simulated discount voucher' AS description, 200 AS point_cost, 50 AS stock_quantity
  UNION ALL SELECT 'Eco Voucher (Large)',   'Simulated discount voucher', 500, 30
  UNION ALL SELECT 'Reusable Water Bottle', 'Simulated physical reward',  800, 15
  UNION ALL SELECT 'Canvas Tote Bag',       'Simulated physical reward',  400, 20
  UNION ALL SELECT 'Plant Seed Kit',        'Simulated physical reward',  300, 25
) AS seed
WHERE NOT EXISTS (SELECT 1 FROM rewards);

-- ---------------------------------------------------------------------
-- Recycling tips (only if the table is empty; a NULL category means a general tip)
-- ---------------------------------------------------------------------
INSERT INTO tips (category_id, tip_text)
SELECT c.category_id, t.tip_text
FROM (
  SELECT 'plastic' AS category_name, 'Rinse plastic bottles and containers before recycling.' AS tip_text
  UNION ALL SELECT 'paper',  'Keep paper dry and flatten cardboard boxes.'
  UNION ALL SELECT 'ewaste', 'Take batteries and old electronics to a proper e-waste drop-off point.'
  UNION ALL SELECT NULL,     'Take photos in good light with one item against a plain background.'
) AS t
LEFT JOIN waste_categories c ON c.category_name = t.category_name
WHERE NOT EXISTS (SELECT 1 FROM tips);
