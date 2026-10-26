import multer from 'multer';
import { MAX_UPLOAD_BYTES } from '../config/constants.js';
import { AppError } from '../utils/error.js';

const upload = multer({
  storage: multer.memoryStorage(), // nothing is written to disk
  limits: { fileSize: MAX_UPLOAD_BYTES, files: 1 },
  fileFilter: (req, file, cb) => {
    if (['image/jpeg', 'image/png', 'image/webp'].includes(file.mimetype)) cb(null, true);
    else cb(new AppError('Only JPEG, PNG or WebP images are allowed', 400));
  },
});

// Wraps multer so its errors become clean JSON responses. Form field name: "photo".
export const uploadPhoto = (req, res, next) =>
  upload.single('photo')(req, res, (err) => {
    if (!err) return next();
    if (err.code === 'LIMIT_FILE_SIZE') return next(new AppError('Photo is too large (max 8 MB)', 413));
    next(err.status ? err : new AppError(err.message, 400));
  });