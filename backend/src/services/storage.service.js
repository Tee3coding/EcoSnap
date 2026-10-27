import ImageKit, { toFile } from '@imagekit/nodejs';
import { env } from '../config/env.js';
import { IMAGE_FOLDER } from '../config/constants.js';

const client = new ImageKit({ privateKey: env.imagekit.privateKey });

// Uploads as a PRIVATE file named EcoSnap_<id>.jpg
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