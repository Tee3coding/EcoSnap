import 'dotenv/config';
import { pool } from '../src/config/db.js';
import { runMigrations } from '../src/config/migrate.js';

// Usage:  node scripts/seed-locations.js            add the sample drop-off points (skips ones that exist)
//         node scripts/seed-locations.js --clean    remove the sample drop-off points
// These are DEMO entries named "(sample)" with made-up opening hours and accepted items.
// The coordinates are approximate; check them in Google Maps before a demo.

const SAMPLES = [
  ['Suria KLCC (sample)', 'Kuala Lumpur City Centre, Kuala Lumpur', 'Kuala Lumpur', 3.1579, 101.7116, '10:00 - 22:00', 'plastic,paper,glass', 'Next to the Customer Service counter'],
  ['Mid Valley Megamall (sample)', 'Lingkaran Syed Putra, Kuala Lumpur', 'Kuala Lumpur', 3.1180, 101.6770, '10:00 - 22:00', 'ewaste,metal', 'E-waste bin on the lower ground floor'],
  ['1 Utama Shopping Centre (sample)', 'Bandar Utama, Petaling Jaya', 'Petaling Jaya', 3.1503, 101.6150, '10:00 - 22:00', 'plastic,paper,metal,glass', null],
  ['Sunway Pyramid (sample)', 'Bandar Sunway, Subang Jaya', 'Subang Jaya', 3.0731, 101.6067, '10:00 - 22:00', 'plastic,paper', null],
  ['Gurney Plaza (sample)', 'Persiaran Gurney, George Town', 'Penang', 5.4375, 100.3092, '10:00 - 22:00', 'plastic,glass', null],
  ['JB City Square (sample)', 'Jalan Wong Ah Fook, Johor Bahru', 'Johor Bahru', 1.4616, 103.7640, '10:00 - 22:00', 'plastic,paper,metal', null],
  ['Imago Shopping Mall (sample)', 'KK Times Square, Kota Kinabalu', 'Kota Kinabalu', 5.9720, 116.0760, '10:00 - 22:00', 'plastic,glass,metal', null],
  ['The Spring (sample)', 'Jalan Simpang Tiga, Kuching', 'Kuching', 1.5560, 110.3440, '10:00 - 22:00', 'paper', 'Closed on Mondays'],
];

await runMigrations();
if (process.argv.includes('--clean')) {
  const [r] = await pool.query("DELETE FROM drop_off_locations WHERE name LIKE '% (sample)'");
  console.log(`Removed ${r.affectedRows} sample locations.`);
} else {
  let added = 0;
  for (const [name, address, area, lat, lng, hours, accepts, note] of SAMPLES) {
    const [exists] = await pool.query('SELECT 1 FROM drop_off_locations WHERE name = ?', [name]);
    if (exists.length) continue;
    await pool.query(
      'INSERT INTO drop_off_locations (name, address, area, latitude, longitude, hours, accepts, note) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [name, address, area, lat, lng, hours, accepts, note]
    );
    added++;
  }
  console.log(`Added ${added} sample locations (${SAMPLES.length - added} already existed).`);
}
await pool.end();
