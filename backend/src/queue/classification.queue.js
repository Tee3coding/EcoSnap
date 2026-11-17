import PQueue from 'p-queue';
import { GEMINI_REQUESTS_PER_MINUTE } from '../config/constants.js';

export const classificationQueue = new PQueue({
  concurrency: 2,
  interval: 60_000,
  intervalCap: GEMINI_REQUESTS_PER_MINUTE,
});