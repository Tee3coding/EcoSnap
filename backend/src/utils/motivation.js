// Built-in motivational lines. They seed the motivation_messages table (which admins edit)
// and are used as a fallback if the table cannot be read.
// "daily" is the body of the daily reminder; the others are added to notifications of that type.
export const DEFAULTS = {
  points_earned: [
    'Great job! Every item you recycle makes a difference.',
    'Keep it up! Small habits add up to a cleaner planet.',
    'Thank you for recycling. Your community is greener because of you.',
    'You are on a roll! Keep sorting and saving.',
  ],
  review_result: [
    'Do not give up! A clear photo in good light helps, so try again.',
    'Every attempt counts. Try a closer, brighter photo next time.',
    'Keep going, you are building a great habit!',
  ],
  redemption: [
    'Enjoy your reward, and keep recycling to earn more!',
    'You earned this. Thank you for helping the planet!',
  ],
  daily: [
    'One bottle, one can, one step closer to a cleaner planet. Scan something today!',
    'Recycling one aluminium can saves enough energy to run a TV for hours. Got one at home?',
    'Small actions add up. Snap a photo of something you can recycle today.',
    'Your streak starts with one photo. What can you recycle right now?',
    'Rinse, sort, scan, earn. Make today count!',
    'Every item you sort helps the people who recycle it after you.',
    'Turn your waste into points. Open EcoSnap and scan an item.',
    'Your neighbours are recycling too. Join them today!',
  ],
};

export const KINDS = Object.keys(DEFAULTS);

export const pick = (list) => list[Math.floor(Math.random() * list.length)];
