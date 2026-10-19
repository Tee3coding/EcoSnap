import 'dotenv/config';
import fs from 'node:fs';
import sharp from 'sharp';
import ImageKit, { toFile } from '@imagekit/nodejs';

const imagePath = process.argv[2];
const keep = process.argv.includes('--keep');

if (!imagePath) {
  console.error('Usage: node scripts/test-imagekit.js <path-to-photo> [--keep]');
  process.exit(1);
}
if (!process.env.IMAGEKIT_PRIVATE_KEY) {
  console.error('IMAGEKIT_PRIVATE_KEY is missing in backend/.env');
  process.exit(1);
}

const client = new ImageKit({ privateKey: process.env.IMAGEKIT_PRIVATE_KEY });

// 1. Convert any photo to a real JPEG, resized (this is what the app will do on every upload)
const jpeg = await sharp(fs.readFileSync(imagePath))
  .rotate()
  .resize({ width: 1024, height: 1024, fit: 'inside', withoutEnlargement: true })
  .jpeg({ quality: 85 })
  .toBuffer();
console.log(`Converted to JPEG: ${(jpeg.length / 1024).toFixed(0)} KB`);

// 2. Upload with the standard name (useUniqueFileName:false keeps the exact name)
const uploaded = await client.files.upload({
  file: await toFile(jpeg, 'EcoSnap_test.jpg'),
  fileName: 'EcoSnap_test.jpg',
  folder: '/ecosnap/test',
  useUniqueFileName: false,
});
console.log('Uploaded:', uploaded.filePath);
console.log('URL:', uploaded.url);
console.log('File ID:', uploaded.fileId);

// 3. Rename it, as will happen after the category is confirmed
await client.files.rename({ filePath: uploaded.filePath, newFileName: 'plastic_test.jpg' });
console.log('Renamed to: /ecosnap/test/plastic_test.jpg');

// 4. Clean up
if (!keep) {
  await client.files.delete(uploaded.fileId);
  console.log('Deleted test file.');
}