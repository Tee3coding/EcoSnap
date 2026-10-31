import ImageKit, { toFile } from '@imagekit/nodejs';
import { env } from '../config/env.js';
import { IMAGE_FOLDER } from '../config/constants.js';

const client = new ImageKit({ privateKey: env.imagekit.privateKey });

// ---------- Waste photos: PRIVATE files named EcoSnap_<id>.jpg ----------
export async function uploadSubmissionImage(buffer, submissionId) {
  const fileName = `EcoSnap_${submissionId}.jpg`;
  const res = await client.files.upload({
    file: await toFile(buffer, fileName),
    fileName,
    folder: IMAGE_FOLDER,
    useUniqueFileName: false,
    isPrivateFile: true,
  });
  return { filePath: res.filePath, fileId: res.fileId };
}

// Renames inside the same folder and returns the new path
export async function renameSubmissionImage(filePath, newFileName) {
  await client.files.rename({ filePath, newFileName });
  const folder = filePath.substring(0, filePath.lastIndexOf('/'));
  return `${folder}/${newFileName}`;
}

export async function deleteImage(fileId) {
  await client.files.delete(fileId);
}

// Private files need a signed link; this one is valid for 5 minutes
export function getSignedUrl(filePath, expiresIn = 300) {
  return client.helper.buildSrc({
    urlEndpoint: env.imagekit.urlEndpoint,
    src: filePath,
    signed: true,
    expiresIn,
  });
}

// Downloads a private image so the backend can pass it to an admin
export async function fetchImage(filePath) {
  const res = await fetch(getSignedUrl(filePath));
  if (!res.ok) throw new Error(`ImageKit returned ${res.status}`);
  return Buffer.from(await res.arrayBuffer());
}

// ---------- Community images and profile pictures: PUBLIC files ----------
// ImageKit adds a random suffix to the name, so links cannot be guessed and a new
// picture always gets a new link (no stale cache).
export async function uploadPublicImage(buffer, { folder, fileName }) {
  const res = await client.files.upload({
    file: await toFile(buffer, fileName),
    fileName,
    folder,
    useUniqueFileName: true,
    isPrivateFile: false,
  });
  return { filePath: res.filePath, fileId: res.fileId };
}

// Public link; width asks ImageKit for a smaller copy to save bandwidth
export function publicUrl(filePath, width) {
  if (!filePath) return null;
  const base = `${env.imagekit.urlEndpoint.replace(/\/$/, '')}${filePath}`;
  return width ? `${base}?tr=w-${width}` : base;
}
