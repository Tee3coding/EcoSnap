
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
