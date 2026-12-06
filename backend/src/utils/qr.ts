import crypto from 'node:crypto';
import { env } from '../config/env';

export interface QrPayload {
  appointmentId: string;
  referenceCode: string;
  patientId: string;
  facilityId: string;
  exp: number; // Unix seconds
}

function canonicalString(p: QrPayload): string {
  return `${p.appointmentId}|${p.referenceCode}|${p.patientId}|${p.facilityId}|${p.exp}`;
}

export function signQrPayload(
  payload: QrPayload,
  secret = env.qrHmacSecret
): {
  hmac: string;
  tokenHash: string;
} {
  const hmac = crypto
    .createHmac('sha256', secret)
    .update(canonicalString(payload))
    .digest('hex');

  const tokenHash = crypto
    .createHash('sha256')
    .update(`${canonicalString(payload)}|${hmac}`)
    .digest('hex');

  return { hmac, tokenHash };
}

export function verifyQrSignature(
  payload: QrPayload,
  providedHmac: string,
  secret = env.qrHmacSecret
): boolean {
  const expected = crypto
    .createHmac('sha256', secret)
    .update(canonicalString(payload))
    .digest('hex');

  const a = Buffer.from(expected, 'utf8');
  const b = Buffer.from(providedHmac, 'utf8');
  if (a.length !== b.length) {
    return false;
  }
  return crypto.timingSafeEqual(a, b);
}
