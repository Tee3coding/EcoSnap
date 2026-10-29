import 'dotenv/config';
import bcrypt from 'bcryptjs';
import crypto from 'node:crypto';
import { pool } from '../src/config/db.js';

// Usage:  node scripts/seed-demo.js            create demo data (replaces any earlier demo data)
//         node scripts/seed-demo.js --clean    remove all demo data
// Development only. Demo submissions have no real photos.

const DOMAIN = '@demo.ecosnap.test';
const PASSWORD = 'Demo@12345';
const NAMES = ['Aisha Rahman', 'Ben Tan', 'Chloe Lim', 'Daniel Wong', 'Eva Kumar', 'Farid Ismail', 'Grace Lee', 'Hafiz Omar'];
const SUBMISSIONS = 140;
const DAYS = 45;
const HOUR = 3600 * 1000;
const WEIGHTS = { plastic: 30, paper: 20, glass: 12, metal: 15, organic: 8, ewaste: 15 };
const AUTO_MESSAGES = [
  'This photo does not show a recyclable waste item.',
  'The photo is too blurry, dark or unclear. Please retake it in good light.',
  'Please take a real photo of the item. Drawings, screenshots and AI images are not accepted.',
];
const ADMIN_REASONS = ['Item was not received', 'Wrong item in the photo', 'Item is not recyclable'];
const CODE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

const pad = (n) => String(n).padStart(2, '0');
const fmt = (d) =>
  `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
const rnd = (a, b) => Math.floor(Math.random() * (b - a + 1)) + a;
const pick = (arr) => arr[rnd(0, arr.length - 1)];
const sha = () => crypto.randomBytes(32).toString('hex');
const usedCodes = new Set();
function voucherCode() {
  let code;
  do {
    const s = Array.from({ length: 8 }, () => CODE_CHARS[rnd(0, CODE_CHARS.length - 1)]).join('');
    code = `ECO-${s.slice(0, 4)}-${s.slice(4)}`;
  } while (usedCodes.has(code));
  usedCodes.add(code);
  return code;
}

function weightedCategory(cats) {
  const bag = [];
  for (const c of cats) for (let i = 0; i < (WEIGHTS[c.category_name] ?? 5); i++) bag.push(c);
  return pick(bag);
}

async function removeDemo(conn) {
  const [users] = await conn.query('SELECT user_id FROM users WHERE email LIKE ?', [`%${DOMAIN}`]);
  const ids = users.map((u) => u.user_id);
  if (!ids.length) return 0;
  await conn.query('DELETE FROM point_transactions WHERE user_id IN (?)', [ids]);
  await conn.query('DELETE FROM redemptions WHERE user_id IN (?)', [ids]);
  await conn.query('DELETE FROM submissions WHERE user_id IN (?)', [ids]); // classification_logs go with them
  await conn.query('DELETE FROM users WHERE user_id IN (?)', [ids]);     // notifications go with them
  return ids.length;
}

async function main() {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const removed = await removeDemo(conn);
    if (process.argv.includes('--clean')) {
      await conn.commit();
      console.log(`Removed ${removed} demo residents and all their data.`);
      return;
    }

    const [admins] = await conn.query("SELECT user_id FROM users WHERE role = 'admin' ORDER BY user_id LIMIT 1");
    if (!admins.length) throw new Error('Create an admin first: node scripts/seed-admin.js <email> <password>');
    const adminId = admins[0].user_id;
    const [cats] = await conn.query(
      'SELECT category_id, category_name, points_per_unit FROM waste_categories WHERE is_active = 1 AND points_per_unit > 0');
    const [unclear] = await conn.query("SELECT category_id FROM waste_categories WHERE category_name = 'unclear'");
    const [rewards] = await conn.query(
      'SELECT reward_id, reward_name, point_cost FROM rewards WHERE is_active = 1 ORDER BY point_cost');
    if (cats.length < 2 || !rewards.length) throw new Error('Run seed.sql first (categories and rewards are missing)');
    const unclearId = unclear[0]?.category_id ?? null;

    const now = Date.now();
    const hash = await bcrypt.hash(PASSWORD, 10);
    const users = [];
    for (let i = 0; i < NAMES.length; i++) {
      const [r] = await conn.query(
        'INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, ?)',
        [NAMES[i], `demo${i + 1}${DOMAIN}`, hash, 'user']);
      users.push({ id: r.insertId, earns: [], first: Infinity, balance: 0 });
    }

    const stats = { approved: 0, auto: 0, rejected: 0, pending: 0 };
    for (let n = 0; n < SUBMISSIONS; n++) {
      const user = pick(users);
      const ageDays = Math.floor(Math.pow(Math.random(), 1.4) * DAYS); // recent days are busier
      const submitted = new Date(now - ageDays * 24 * HOUR - rnd(0, 23) * HOUR - rnd(0, 59) * 60000);
      user.first = Math.min(user.first, submitted.getTime());

      const roll = Math.random();
      let outcome = roll < 0.70 ? 'approved' : roll < 0.82 ? 'auto' : roll < 0.90 ? 'rejected' : 'pending';
      if (outcome === 'pending' && ageDays >= 2) outcome = 'approved'; // old items are not still waiting

      const cat = weightedCategory(cats);
      const qty = rnd(1, 4);
      const reviewedAt = new Date(Math.min(now, submitted.getTime() + rnd(1, 30) * HOUR));
      let ai = cat, confidence, status, finalCat = null, points = 0, reviewedBy = null, reviewed = null;
      let rejection = null, desc, reason;

      if (outcome === 'auto') {
        status = 'rejected';
        ai = { category_id: unclearId, category_name: 'unclear' };
        confidence = rnd(0, 30) / 100;
        rejection = pick(AUTO_MESSAGES);
        reviewed = new Date(Math.min(now, submitted.getTime() + rnd(2, 20) * 1000));
        desc = 'Not a recyclable item';
        reason = 'No identifiable waste item is visible.';
        stats.auto++;
      } else {
        const agreed = Math.random() < 0.85;
        if (!agreed && outcome === 'approved') ai = pick(cats.filter((c) => c.category_id !== cat.category_id));
        confidence = agreed ? rnd(78, 99) / 100 : rnd(50, 85) / 100;
        desc = `${ai.category_name} item`;
        reason = 'Demo data';
        if (outcome === 'approved') {
          status = 'approved'; finalCat = cat; points = cat.points_per_unit * qty;
          reviewedBy = adminId; reviewed = reviewedAt; stats.approved++;
        } else if (outcome === 'rejected') {
          status = 'rejected'; rejection = pick(ADMIN_REASONS);
          reviewedBy = adminId; reviewed = reviewedAt; stats.rejected++;
        } else {
          status = 'pending_review'; stats.pending++;
        }
      }

      const [res] = await conn.query(
        `INSERT INTO submissions
           (user_id, category_id, ai_category_id, image_path, image_hash, confidence_score, item_description,
            ai_reason, estimated_qty, quantity, is_contaminated, image_quality, status, rejection_reason,
            points_awarded, prompt_version, reviewed_by, reviewed_at, submitted_at)
         VALUES (?, ?, ?, '/demo/placeholder.jpg', ?, ?, ?, ?, ?, ?, 0, 'good', ?, ?, ?, 'v3', ?, ?, ?)`,
        [user.id, finalCat ? finalCat.category_id : null, ai.category_id, sha(), confidence, desc, reason,
          qty, qty, status, rejection, points, reviewedBy, reviewed ? fmt(reviewed) : null, fmt(submitted)]);

      const ok = Math.random() > 0.04;
      await conn.query(
        `INSERT INTO classification_logs
           (submission_id, prompt_version, model_name, raw_response, latency_ms, success, error_message, created_at)
         VALUES (?, 'v3', 'demo', ?, ?, ?, ?, ?)`,
        [res.insertId, ok ? JSON.stringify({ category: ai.category_name, confidence }) : null, rnd(1200, 4800),
          ok ? 1 : 0, ok ? null : 'demo: temporary error', fmt(submitted)]);

      if (outcome === 'approved') {
        user.earns.push({ subId: res.insertId, points, qty, name: cat.category_name, at: reviewedAt });
      }
    }

    // Consistent points ledger and some redemptions, in time order for each resident
    let redeemed = 0;
    for (const u of users) {
      u.earns.sort((a, b) => a.at - b.at);
      let balance = 0;
      for (const e of u.earns) {
        balance += e.points;
        await conn.query(
          `INSERT INTO point_transactions (user_id, submission_id, type, amount, balance_after, note, created_by, created_at)
           VALUES (?, ?, 'earn', ?, ?, ?, ?, ?)`,
          [u.id, e.subId, e.points, balance, `${e.qty} x ${e.name} confirmed by administrator`, adminId, fmt(e.at)]);

        const affordable = rewards.filter((w) => w.point_cost <= balance);
        if (affordable.length && Math.random() < 0.2) {
          const w = pick(affordable);
          const when = new Date(Math.min(now, e.at.getTime() + rnd(1, 10) * 60000));
          const used = now - when.getTime() > 5 * 24 * HOUR && Math.random() < 0.6;
          const [red] = await conn.query(
            `INSERT INTO redemptions (user_id, reward_id, points_spent, voucher_code, status, redeemed_at, expires_at)
             VALUES (?, ?, ?, ?, ?, ?, ?)`,
            [u.id, w.reward_id, w.point_cost, voucherCode(), used ? 'used' : 'issued', fmt(when),
              fmt(new Date(when.getTime() + 30 * 24 * HOUR))]);
          balance -= w.point_cost;
          await conn.query(
            `INSERT INTO point_transactions (user_id, redemption_id, type, amount, balance_after, note, created_at)
             VALUES (?, ?, 'redeem', ?, ?, ?, ?)`,
            [u.id, red.insertId, -w.point_cost, balance, `Redeemed: ${w.reward_name}`, fmt(when)]);
          redeemed++;
        }
      }
      const joined = new Date((Number.isFinite(u.first) ? u.first : now) - 24 * HOUR);
      await conn.query('UPDATE users SET points_balance = ?, created_at = ?, last_login_at = ? WHERE user_id = ?',
        [balance, fmt(joined), fmt(new Date(now - rnd(0, 4) * 24 * HOUR)), u.id]);
    }

    await conn.commit();
    console.log(`Demo data created: ${NAMES.length} residents, ${SUBMISSIONS} submissions`);
    console.log(`  approved ${stats.approved}, auto-rejected ${stats.auto}, rejected by admin ${stats.rejected}, waiting ${stats.pending}`);
    console.log(`  ${redeemed} redemptions`);
    console.log(`Log in as demo1${DOMAIN} / ${PASSWORD}. Remove it all with: node scripts/seed-demo.js --clean`);
  } catch (err) {
    await conn.rollback();
    console.error('Demo seed failed:', err.message);
    process.exitCode = 1;
  } finally {
    conn.release();
    await pool.end();
  }
}

main();