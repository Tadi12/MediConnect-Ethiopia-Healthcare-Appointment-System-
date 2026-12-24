import crypto from 'node:crypto';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { env } from '../config/env';

export type UserRole =
  | 'PATIENT'
  | 'APPLIER'
  | 'DOCTOR'
  | 'FACILITY_ADMIN'
  | 'CHECK_IN_STAFF'
  | 'SYSTEM_ADMIN';

export interface AccessTokenPayload {
  sub: string;
  role: UserRole;
  email: string;
}

export interface RefreshTokenPayload {
  sub: string;
  jti: string;
}

const BCRYPT_COST = 12;

export async function hashPassword(plain: string): Promise<string> {
  return bcrypt.hash(plain, BCRYPT_COST);
}

export async function verifyPassword(
  plain: string,
  hash: string
): Promise<boolean> {
  return bcrypt.compare(plain, hash);
}

export function hashSha256(value: string): string {
  return crypto.createHash('sha256').update(value).digest('hex');
}

export function generateNumericOtp(digits = 6): string {
  const min = 10 ** (digits - 1);
  const max = 10 ** digits;
  return String(crypto.randomInt(min, max));
}

export function signAccessToken(payload: AccessTokenPayload): string {
  return jwt.sign(payload, env.jwtAccessSecret, { expiresIn: '15m' });
}

export function verifyAccessToken(token: string): AccessTokenPayload {
  return jwt.verify(token, env.jwtAccessSecret) as AccessTokenPayload;
}

export const DEFAULT_REFRESH_TTL_SECONDS = 14 * 24 * 60 * 60;

export function signRefreshToken(
  payload: RefreshTokenPayload,
  ttlSeconds: number = DEFAULT_REFRESH_TTL_SECONDS
): string {
  return jwt.sign(payload, env.jwtRefreshSecret, { expiresIn: ttlSeconds });
}

export function verifyRefreshToken(token: string): RefreshTokenPayload {
  return jwt.verify(token, env.jwtRefreshSecret) as RefreshTokenPayload;
}
