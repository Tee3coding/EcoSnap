import fs from 'node:fs';
import path from 'node:path';
import { initializeApp, cert } from 'firebase-admin/app';
import { getMessaging } from 'firebase-admin/messaging';
import { env } from './env.js';

let messaging = null;

if (!env.firebase.serviceAccountPath) {
  console.log('Push notifications are off (FIREBASE_SERVICE_ACCOUNT_PATH is not set). In-app notifications still work.');
} else {
  try {
    const file = path.resolve(env.firebase.serviceAccountPath);
    const key = JSON.parse(fs.readFileSync(file, 'utf8'));
    messaging = getMessaging(initializeApp({ credential: cert(key) }));
    console.log('Push notifications are on (Firebase connected).');
  } catch (err) {
    console.error('Firebase could not start, so push notifications are off:', err.message);
  }
}

export { messaging };