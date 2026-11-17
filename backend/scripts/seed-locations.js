import 'dotenv/config';
import { pool } from '../src/config/db.js';
import { runMigrations } from '../src/config/migrate.js';

// Usage:  node scripts/seed-locations.js            add the demo drop-off points (and correct ones added earlier)
//         node scripts/seed-locations.js --clean    remove the demo drop-off points (matched by name)
// These are real malls, but the opening hours and accepted items are made up for the demo.
// Coordinates were checked against OpenStreetMap (2026-11-12).

const SAMPLES = [
  ['Suria KLCC', 'Kuala Lumpur City Centre, Kuala Lumpur', 'Kuala Lumpur', 3.1574, 101.7124, '10:00 - 22:00', 'plastic,paper,glass', 'Next to the Customer Service counter'],
  ['Mid Valley Megamall', 'Lingkaran Syed Putra, Kuala Lumpur', 'Kuala Lumpur', 3.1177, 101.6774, '10:00 - 22:00', 'ewaste,metal', 'E-waste bin on the lower ground floor'],
  ['1 Utama Shopping Centre', 'Bandar Utama, Petaling Jaya', 'Petaling Jaya', 3.1495, 101.6153, '10:00 - 22:00', 'plastic,paper,metal,glass', null],
  ['Sunway Pyramid', 'Bandar Sunway, Subang Jaya', 'Subang Jaya', 3.0725, 101.6066, '10:00 - 22:00', 'plastic,paper', null],
  ['Gurney Plaza', 'Persiaran Gurney, George Town', 'Penang', 5.4373, 100.3094, '10:00 - 22:00', 'plastic,glass', null],
  ['JB City Square', 'Jalan Wong Ah Fook, Johor Bahru', 'Johor Bahru', 1.4617, 103.7644, '10:00 - 22:00', 'plastic,paper,metal', null],
  ['Imago Shopping Mall', 'KK Times Square, Kota Kinabalu', 'Kota Kinabalu', 5.9709, 116.0664, '10:00 - 22:00', 'plastic,glass,metal', null],
  ['The Spring', 'Persiaran Spring, Kuching', 'Kuching', 1.5355, 110.3582, '10:00 - 22:00', 'paper', 'Closed on Mondays'],
];

await runMigrations();
if (process.argv.includes('--clean')) {
  const names = SAMPLES.flatMap((s) => [s[0], `${s[0]} (sample)`]);
  const [r] = await pool.query('DELETE FROM drop_off_locations WHERE name IN (?)', [names]);
  console.log(`Removed ${r.affectedRows} demo locations.`);
} else {
  let added = 0;
  for (const [name, address, area, lat, lng, hours, accepts, note] of SAMPLES) {
    // places added earlier were called "... (sample)"; drop that ending
    await pool.query('UPDATE drop_off_locations SET name = ? WHERE name = ?', [name, `${name} (sample)`]);
    const [exists] = await pool.query('SELECT 1 FROM drop_off_locations WHERE name = ?', [name]);
    if (exists.length) {
      // a place added earlier: bring its details up to date
      await pool.query('UPDATE drop_off_locations SET address = ?, area = ?, latitude = ?, longitude = ? WHERE name = ?', [address, area, lat, lng, name]);
      continue;
    }
    await pool.query(
      'INSERT INTO drop_off_locations (name, address, area, latitude, longitude, hours, accepts, note) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [name, address, area, lat, lng, hours, accepts, note]
    );
    added++;
  }
  console.log(`Added ${added} demo locations; the other ${SAMPLES.length - added} were already there and were updated.`);
}
await pool.end();
