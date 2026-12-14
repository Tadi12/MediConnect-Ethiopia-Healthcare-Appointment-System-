import fs from 'fs';
import path from 'path';

/**
 * Facility registration documents are private: they are stored outside the
 * publicly served `uploads/` directory and are only ever returned through an
 * authenticated, authorized download endpoint.
 */
const PRIVATE_ROOT = path.resolve(process.cwd(), 'private-uploads', 'facility-documents');
const MAX_DOCUMENT_BYTES = 8 * 1024 * 1024;

export const MAX_FACILITY_DOCUMENT_BYTES = MAX_DOCUMENT_BYTES;

export function facilityDocumentExtension(mimeType: string): string | null {
  switch (mimeType) {
    case 'application/pdf':
      return 'pdf';
    case 'image/jpeg':
      return 'jpg';
    case 'image/png':
      return 'png';
    case 'image/webp':
      return 'webp';
    default:
      return null;
  }
}

/** Detect the real content type from magic bytes; never trust the declared type alone. */
export function detectFacilityDocumentMime(buffer: Buffer): string | null {
  if (buffer.length >= 5 && buffer.subarray(0, 5).toString('latin1') === '%PDF-') {
    return 'application/pdf';
  }
  if (buffer.length >= 3 && buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
    return 'image/jpeg';
  }
  if (
    buffer.length >= 8 &&
    buffer[0] === 0x89 &&
    buffer[1] === 0x50 &&
    buffer[2] === 0x4e &&
    buffer[3] === 0x47
  ) {
    return 'image/png';
  }
  if (
    buffer.length >= 12 &&
    buffer.subarray(0, 4).toString('latin1') === 'RIFF' &&
    buffer.subarray(8, 12).toString('latin1') === 'WEBP'
  ) {
    return 'image/webp';
  }
  return null;
}

export function validateFacilityDocumentBuffer(
  declaredMimeType: string,
  buffer: Buffer
): { mimeType: string; extension: string } | null {
  if (buffer.length === 0 || buffer.length > MAX_DOCUMENT_BYTES) return null;
  const detected = detectFacilityDocumentMime(buffer);
  if (!detected || detected !== declaredMimeType) return null;
  const extension = facilityDocumentExtension(detected);
  if (!extension) return null;
  return { mimeType: detected, extension };
}

/** Writes the file and returns the storage path relative to the private root. */
export function writeFacilityDocument(
  applicationId: string,
  documentId: string,
  extension: string,
  buffer: Buffer
): string {
  const dir = path.join(PRIVATE_ROOT, applicationId);
  fs.mkdirSync(dir, { recursive: true });
  const filename = `${documentId}.${extension}`;
  fs.writeFileSync(path.join(dir, filename), buffer);
  return `facility-documents/${applicationId}/${filename}`;
}

export function readFacilityDocument(storagePath: string): Buffer {
  const resolved = path.resolve(process.cwd(), 'private-uploads', storagePath);
  const root = path.resolve(process.cwd(), 'private-uploads');
  if (resolved !== root && !resolved.startsWith(root + path.sep)) {
    throw new Error('Invalid document path');
  }
  return fs.readFileSync(resolved);
}
