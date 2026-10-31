import sharp from 'sharp';
import { AppError } from './error.js';

// Auto-rotates, shrinks to at most 1024 px, and converts anything to a real JPEG
export async function toJpeg(buffer) {
  try {
    return await sharp(buffer)
      .rotate()
      .resize({ width: 1024, height: 1024, fit: 'inside', withoutEnlargement: true })
      .jpeg({ quality: 85 })
      .toBuffer();
  } catch {
    throw new AppError('The uploaded file is not a valid image', 400);
  }
}

// Square profile picture, 512 x 512 px
export async function toAvatar(buffer) {
  try {
    return await sharp(buffer)
      .rotate()
      .resize(512, 512, { fit: 'cover' })
      .jpeg({ quality: 85 })
      .toBuffer();
  } catch {
    throw new AppError('The uploaded file is not a valid image', 400);
  }
}
