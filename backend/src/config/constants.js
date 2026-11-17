export const STATUS = {
  PROCESSING: 'processing',
  AUTO_APPROVED: 'auto_approved',
  PENDING_REVIEW: 'pending_review',
  APPROVED: 'approved',
  REJECTED: 'rejected',
  FAILED: 'failed',
  EXPIRED: 'expired',
};

// Drop-off bookings (see services/schedule.service.js)
export const BOOKING = {
  AUTO_APPROVE_CONFIDENCE: 0.85, // a clear photo at or above this is approved without an administrator
  HOLD_DAYS: 14,                 // held points are lost if no booking is completed within this many days
  SLOT_MINUTES: 30,
  SLOT_CAPACITY: 5,              // bookings per slot per location
  DAYS_AHEAD: 14,
  CHANGE_BEFORE_MINUTES: 120,    // cancel or reschedule up to 2 hours before the slot
  MISSED_AFTER_MINUTES: 60,      // a booking nobody completed becomes Missed an hour after its slot
  MISS_LIMIT: 3,                 // this many misses in MISS_WINDOW_DAYS stops new bookings
  MISS_WINDOW_DAYS: 30,
  REMIND_BEFORE_MINUTES: 180,
};

export const CATEGORIES = ['plastic', 'paper', 'glass', 'metal', 'organic', 'ewaste', 'unclear'];
export const IMAGE_QUALITIES = ['good', 'blurry', 'dark', 'multiple_items'];

export const IMAGE_FOLDER = '/ecosnap/submissions';
export const MAX_UPLOAD_BYTES = 8 * 1024 * 1024;

// Keep below the Gemini free-tier limit (check your own limit in AI Studio)
export const GEMINI_REQUESTS_PER_MINUTE = 8;

export const UNCLEAR_REASONS = [
  'not_waste', 'not_a_real_photo', 'poor_quality', 'multiple_items', 'too_many_items', 'other',
];

// Messages shown to the resident when a photo is rejected automatically
export const AUTO_REJECT_MESSAGES = {
  not_waste: 'This photo does not show a recyclable waste item.',
  not_a_real_photo: 'Please take a real photo of the item. Drawings, screenshots and AI images are not accepted.',
  poor_quality: 'The photo is too blurry, dark or unclear. Please retake it in good light.',
  multiple_items: 'Please photograph one type of item at a time.',
  other: 'We could not identify a recyclable item in this photo.',
};

export const COMMUNITY_FOLDER = '/ecosnap/community';
export const AVATAR_FOLDER = '/ecosnap/avatars';