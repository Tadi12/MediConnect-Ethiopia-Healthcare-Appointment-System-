/**
 * Normalizes Ethiopian mobile numbers (+2519..., +2517..., 09..., 07...)
 * into strict E.164 format (+2519XXXXXXXX or +2517XXXXXXXX).
 * Returns null if the input is not a valid Ethiopian mobile number.
 */
export function normalizeEthiopianPhone(raw: string): string | null {
  const cleaned = raw.replace(/[\s\-()]/g, '');

  if (/^\+251[79]\d{8}$/.test(cleaned)) {
    return cleaned;
  }
  if (/^251[79]\d{8}$/.test(cleaned)) {
    return `+${cleaned}`;
  }
  if (/^0[79]\d{8}$/.test(cleaned)) {
    return `+251${cleaned.slice(1)}`;
  }
  return null;
}
