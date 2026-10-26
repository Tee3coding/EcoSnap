export const STATUS = {
  PROCESSING: 'processing',
  AUTO_APPROVED: 'auto_approved',
  PENDING_REVIEW: 'pending_review',
  APPROVED: 'approved',
  REJECTED: 'rejected',
  FAILED: 'failed',
};

export const CATEGORIES = ['plastic', 'paper', 'glass', 'metal', 'organic', 'ewaste', 'unclear'];
export const IMAGE_QUALITIES = ['good', 'blurry', 'dark', 'multiple_items'];

export const IMAGE_FOLDER = '/ecosnap/submissions';
export const MAX_UPLOAD_BYTES = 8 * 1024 * 1024;

// Keep below the Gemini free-tier limit (check your own limit in AI Studio)
export const GEMINI_REQUESTS_PER_MINUTE = 8;