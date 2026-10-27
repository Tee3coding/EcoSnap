export const PROMPT_VERSION = 'v1';

export const CLASSIFICATION_PROMPT = `Reject the image as "unclear" and make the cofidient matk as 0.0 if:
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

UNCLEAR REASON:
- If the category is "unclear", set "unclear_reason" to exactly one of:
  "not_waste" (a person, animal, scenery, furniture, vehicle, building or other unrelated subject),
  "not_a_real_photo" (cartoon, illustration, drawing, screenshot, logo, meme, game image, or AI-generated/digital image),
  "poor_quality" (too blurry, dark, distant, obstructed, or low resolution),
  "multiple_items" (several different waste items with no clear main item),
  "too_many_items" (more than 10 waste items, too many to identify reliably),
  "other".
- If the category is not "unclear", set "unclear_reason" to "none".

CONFIDENCE RULES:
- Use confidence from 0.0 to 1.0.
- If the category is uncertain or there is not enough visual evidence, category MUST be "unclear" and confidence MUST be below 0.7.
- If the image is clearly invalid or not real physical waste, category MUST be "unclear" and confidence MUST be below 0.7.
- Do not give a high confidence score when the image is ambiguous.
- Confidence represents how certain you are that the selected category is correct, not how clearly the image is visible.

Reply with JSON only, with exactly this structure:
{"category":"...","confidence":0.0,"item_description":"...","estimated_quantity":1,"unclear_reason":"none","reason":"one short sentence"}`;