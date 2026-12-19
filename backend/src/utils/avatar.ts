import fs from 'fs';
import path from 'path';

export function avatarExtension(mimeType: string): string {
  return mimeType === 'image/png'
    ? 'png'
    : mimeType === 'image/webp'
      ? 'webp'
      : 'jpg';
}

export function writeAvatarFile(
  userId: string,
  mimeType: string,
  buffer: Buffer
): string {
  const avatarsDir = path.resolve(process.cwd(), 'uploads', 'avatars');
  fs.mkdirSync(avatarsDir, { recursive: true });
  const filename = `${userId}-${Date.now()}.${avatarExtension(mimeType)}`;
  fs.writeFileSync(path.join(avatarsDir, filename), buffer);
  return filename;
}

export function avatarUrlFor(filename: string, originBase: string | null): string {
  return originBase
    ? `${originBase}/uploads/avatars/${filename}`
    : `/uploads/avatars/${filename}`;
}

export function writeFacilityImageFile(
  mimeType: string,
  buffer: Buffer
): string {
  const facilitiesDir = path.resolve(process.cwd(), 'uploads', 'facilities');
  fs.mkdirSync(facilitiesDir, { recursive: true });
  const filename = `facility-${Date.now()}-${Math.random().toString(36).slice(2, 8)}.${avatarExtension(mimeType)}`;
  fs.writeFileSync(path.join(facilitiesDir, filename), buffer);
  return `/uploads/facilities/${filename}`;
}
