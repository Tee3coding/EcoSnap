import 'dotenv/config';
import { pool } from '../src/config/db.js';
import { runMigrations } from '../src/config/migrate.js';
import { parseKeywords } from '../src/utils/chat.js';
import { FAQS } from './faq-data.js';

// Usage:  node scripts/seed-faq.js            add the starter FAQ answers (and refresh ones added earlier by this script)
//         node scripts/seed-faq.js --clean    remove them again (matched by question)
// Entries you added yourself on the admin site are never touched. After running it, edit or hide any answer on
// the admin site, Assistant page.

await runMigrations();
if (process.argv.includes('--clean')) {
  const [r] = await pool.query('DELETE FROM chat_faq WHERE question IN (?)', [FAQS.map((f) => f.question)]);
  console.log(`Removed ${r.affectedRows} starter FAQ answers.`);
} else {
  let added = 0;
  let updated = 0;
  for (const f of FAQS) {
    const keywords = parseKeywords(f.keywords).join(',');
    const [exists] = await pool.query('SELECT faq_id FROM chat_faq WHERE question = ?', [f.question]);
    if (exists.length) {
      await pool.query('UPDATE chat_faq SET answer = ?, keywords = ? WHERE faq_id = ?', [f.answer, keywords, exists[0].faq_id]);
      updated++;
    } else {
      await pool.query('INSERT INTO chat_faq (question, answer, keywords, is_active) VALUES (?, ?, ?, 1)', [f.question, f.answer, keywords]);
      added++;
    }
  }
  console.log(`Added ${added} FAQ answers, refreshed ${updated} that were already there.`);
}
await pool.end();
