import PQueue from 'p-queue';
import { GEMINI_REQUESTS_PER_MINUTE } from '../config/constants.js';

// Limits how many Gemini calls start per minute, to stay inside the free tier
export const classificationQueue = new PQueue({
  concurrency: 2,
  interval: 60_000,
  intervalCap: GEMINI_REQUESTS_PER_MINUTE,
});