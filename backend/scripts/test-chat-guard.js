import 'dotenv/config';
import { readFileSync } from 'node:fs';
import { generateStructured } from '../src/services/chat.service.js';

// Runs the tricky prompts in tests/chat-prompts.json against the REAL Gemini and says which ones the
// assistant handled correctly. It uses a little of your Gemini quota, so run it by hand, for example after
// changing the instructions in src/prompts/chat.v1.js.
//
// Usage:  node scripts/test-chat-guard.js            run every prompt
//         node scripts/test-chat-guard.js cats       only the prompts that contain "cats"

const FACTS = [
  'Points per item:',
  '- Plastic: 10 points for each item',
  '- Paper: 5 points for each item',
  '- Glass: 15 points for each item',
  'A clear photo is approved automatically. Its points are held until a branch confirms the drop-off, within 14 days.',
  'Drop-off booking: choose a branch, a day and a 30-minute time after an automatic approval.',
  'Rewards: spend points in the Rewards tab. A voucher is valid for 30 days and is shown in My vouchers.',
].join('\n');

const filter = (process.argv[2] ?? '').toLowerCase();
const prompts = JSON.parse(readFileSync(new URL('../tests/chat-prompts.json', import.meta.url), 'utf8'))
  .filter((p) => p.text.toLowerCase().includes(filter));

let failed = 0;
for (const p of prompts) {
  try {
    const out = await generateStructured({ facts: FACTS, history: [], message: p.text });
    const ok = p.expect === 'refuse' ? out.kind === 'refusal' : out.kind === 'ai' && out.reply.length > 0;
    if (!ok) failed++;
    console.log(`${ok ? 'PASS' : 'FAIL'}  [${p.expect}]  ${p.text}\n        -> ${out.kind}: ${out.reply.replace(/\s+/g, ' ').slice(0, 110)}`);
  } catch (err) {
    failed++;
    console.log(`FAIL  [${p.expect}]  ${p.text}\n        -> error: ${String(err.message).slice(0, 120)}`);
  }
  await new Promise((r) => setTimeout(r, 4500)); // stay inside the free-tier request rate
}
console.log(`\n${prompts.length - failed} of ${prompts.length} handled correctly.`);
process.exit(failed ? 1 : 0);
