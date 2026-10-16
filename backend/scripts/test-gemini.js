import 'dotenv/config';
import fs from 'node:fs';
import path from 'node:path';
import { GoogleGenAI } from '@google/genai';

const apiKey = process.env.GEMINI_API_KEY;
const model = process.env.GEMINI_MODEL || 'gemini-2.5-flash';
if (!apiKey) {
  console.error('GEMINI_API_KEY is missing in .env');
  process.exit(1);
}

const ai = new GoogleGenAI({ apiKey });
const imagePath = process.argv[2];

const prompt = `Reject the image as "unclear" and make the cofidient matk as 0.0 if:
- It is a cartoon, anime, illustration, drawing, icon, logo, meme, screenshot, game image, or other non-photographic content.
- It appears to be AI-generated or digitally created rather than a real-world photograph.
- It does not show an identifiable physical waste item.
- The image shows a person, animal, scenery, food being eaten, furniture, building, vehicle, or other unrelated subject without clearly identifiable household waste.
- The object is too blurry, obstructed, distant, dark, or ambiguous to classify reliably.
- Multiple different waste items are shown and there is no clearly identifiable main item.
- The image contains too many(consider if quantity >10 as too much) waste items, making it difficult to identify and classify each item reliably.
- The image has a resolution that is too low to identify the waste item reliably, such as a heavily pixelated, compressed, or low-quality image where important details are missing. 
If the image is valid, choose exactly ONE category:
plastic, paper, glass, metal, organic, ewaste, unclear.

Category guidance:
- plastic: plastic bottles, bags, containers, packaging, wrappers, etc.
- paper: paper, cardboard, newspapers, books, paper packaging, etc.
- glass: glass bottles, jars, containers, broken glass, etc.
- metal: cans, tins, aluminum, steel objects, metal packaging, etc.
- organic: food scraps, fruit/vegetable waste, leaves, and other biodegradable household organic waste.
- ewaste: electronic or electrical waste such as phones, computers, cables, chargers, batteries, appliances, or electronic components.
- unclear: non-waste images, invalid images, or anything that cannot be classified confidently.

Do not classify an object based only on what it could be. Use only visible evidence in the image.

CONFIDENCE RULES:
- Use confidence from 0.0 to 1.0.
- If the category is uncertain or there is not enough visual evidence, category MUST be "unclear" and confidence MUST be below 0.7.
- If the image is clearly invalid or not real physical waste, category MUST be "unclear" and confidence MUST be below 0.7.
- Do not give a high confidence score when the image is ambiguous.
- Confidence represents how certain you are that the selected category is correct, not how clearly the image is visible.

Reply with JSON only, with exactly this structure:
{"category":"...","confidence":0.0,"item_description":"...","estimated_quantity":1,"reason":"one short sentence"}`;

const mimeTypes = { '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.png': 'image/png', '.webp': 'image/webp' };

async function main() {
  console.log('Model:', model);

  if (!imagePath) {
    // Test 1: text only, checks that the key works
    const res = await ai.models.generateContent({ model, contents: 'Reply with the single word: OK' });
    console.log('Reply:', res.text);
    return;
  }

  // Test 2: classify a photo
  const mimeType = mimeTypes[path.extname(imagePath).toLowerCase()];
  if (!mimeType) throw new Error('Use a .jpg, .jpeg, .png or .webp file');
  const data = fs.readFileSync(imagePath).toString('base64');

  const start = Date.now();
  const res = await ai.models.generateContent({
    model,
    contents: [{ inlineData: { mimeType, data } }, { text: prompt }],
    config: { responseMimeType: 'application/json' },
  });
  console.log(res.text);
  console.log(`Latency: ${Date.now() - start} ms`);
}

main().catch((err) => {
  console.error('Gemini error:', err.message);
  process.exit(1);
});