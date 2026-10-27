import { GoogleGenAI } from '@google/genai';
import { z } from 'zod';
import { env } from '../config/env.js';
import { pool } from '../config/db.js';
import { CATEGORIES, IMAGE_QUALITIES, UNCLEAR_REASONS } from '../config/constants.js';
import { CLASSIFICATION_PROMPT, PROMPT_VERSION } from '../prompts/classification.v1.js';
import { classificationQueue } from '../queue/classification.queue.js';

const ai = new GoogleGenAI({ apiKey: env.gemini.apiKey });

const resultSchema = z.object({
  category: z.string().transform((v) => v.trim().toLowerCase()),
  confidence: z.coerce.number(),
  item_description: z.string().optional().default(''),
  estimated_quantity: z.coerce.number().optional().default(1),
  contaminated: z.boolean().optional().default(false),
  image_quality: z.string().optional().default('good'),
  reason: z.string().optional().default(''),
    unclear_reason: z.string().optional().default('none'),
});

const clamp = (n, min, max) => Math.min(max, Math.max(min, n));
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const RETRY_DELAYS = [2000, 6000]; // up to 3 attempts in total

function unclearReasonOf(p) {
  const category = CATEGORIES.includes(p.category) ? p.category : 'unclear';
  if (category !== 'unclear') return 'none';
  const r = String(p.unclear_reason).trim().toLowerCase();
  return UNCLEAR_REASONS.includes(r) ? r : 'other';
}

function normalise(p) {
  let confidence = p.confidence;
  if (confidence > 1 && confidence <= 100) confidence /= 100; // in case it answers 0-100
  confidence = Math.round(clamp(confidence, 0, 1) * 1000) / 1000;
  return {
    category: CATEGORIES.includes(p.category) ? p.category : 'unclear',
    confidence,
    itemDescription: p.item_description.slice(0, 255),
    estimatedQuantity: clamp(Math.round(p.estimated_quantity) || 1, 1, 10),
    contaminated: p.contaminated,
    imageQuality: IMAGE_QUALITIES.includes(p.image_quality) ? p.image_quality : 'good',
    reason: p.reason.slice(0, 500),
  };
}

function isRetryable(err) {
  const status = err.status ?? err.code;
  return status === 429 || status === 500 || status === 503 ||
    err.name === 'SyntaxError' || err.name === 'ZodError';
}

async function log(submissionId, success, latencyMs, rawText, errorMessage) {
  try {
    let raw = null;
    if (rawText) {
      try { raw = JSON.stringify(JSON.parse(rawText)); } catch { raw = JSON.stringify({ text: rawText }); }
    }
    await pool.query(
      `INSERT INTO classification_logs
         (submission_id, prompt_version, model_name, raw_response, latency_ms, success, error_message)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      [submissionId, PROMPT_VERSION, env.gemini.model, raw, latencyMs, success ? 1 : 0,
        errorMessage ? String(errorMessage).slice(0, 255) : null]
    );
  } catch (e) {
    console.error('Could not write classification log:', e.message);
  }
}

async function callGemini(jpegBuffer) {
  const res = await ai.models.generateContent({
    model: env.gemini.model,
    contents: [
      { inlineData: { mimeType: 'image/jpeg', data: jpegBuffer.toString('base64') } },
      { text: CLASSIFICATION_PROMPT },
    ],
    config: { responseMimeType: 'application/json' },
  });
  return res.text;
}

// Returns the normalised result, or null if Gemini could not classify the photo
export async function classifyImage(jpegBuffer, submissionId) {
  for (let attempt = 0; attempt <= RETRY_DELAYS.length; attempt++) {
    const start = Date.now();
    let rawText = null;
    try {
      rawText = await classificationQueue.add(() => callGemini(jpegBuffer));
      const result = normalise(resultSchema.parse(JSON.parse(rawText)));
      await log(submissionId, true, Date.now() - start, rawText, null);
      return result;
    } catch (err) {
      await log(submissionId, false, Date.now() - start, rawText, err.message);
      console.error(`Gemini attempt ${attempt + 1} failed:`, String(err.message).slice(0, 200));
      if (!isRetryable(err) || attempt === RETRY_DELAYS.length) return null;
      await sleep(RETRY_DELAYS[attempt]);
    }
  }
  return null;
}