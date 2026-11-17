import ImageKit, { toFile } from '@imagekit/nodejs';
import { env } from '../config/env.js';
import { IMAGE_FOLDER } from '../config/constants.js';

const client = new ImageKit({ privateKey: env.imagekit.privateKey });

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

export async function renameSubmissionImage(filePath, newFileName) {
  await client.files.rename({ filePath, newFileName });
  const folder = filePath.substring(0, filePath.lastIndexOf('/'));
  return `${folder}/${newFileName}`;
}

export async function deleteImage(fileId) {
  await client.files.delete(fileId);
}

export function getSignedUrl(filePath, expiresIn = 300) {
  return client.helper.buildSrc({
    urlEndpoint: env.imagekit.urlEndpoint,
    src: filePath,
    signed: true,
    expiresIn,
  });
}

export async function fetchImage(filePath) {
  const res = await fetch(getSignedUrl(filePath));
  if (!res.ok) throw new Error(`ImageKit returned ${res.status}`);
  return Buffer.from(await res.arrayBuffer());
}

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

export function publicUrl(filePath, width) {
  if (!filePath) return null;
  const base = `${env.imagekit.urlEndpoint.replace(/\/$/, '')}${filePath}`;
  return width ? `${base}?tr=w-${width}` : base;
}
