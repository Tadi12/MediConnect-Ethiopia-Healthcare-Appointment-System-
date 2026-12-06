import { Pool } from 'pg';
import { OtpPurpose } from '../services/otp.service';
import { UserRole } from '../utils/crypto';

export interface UserRecord {
  userId: string;
  phoneE164: string;
  email: string;
  passwordHash: string;
  role: UserRole;
  preferredLang: 'en' | 'am';
  calendarPref: 'GC' | 'EC';
  isEmailVerified: boolean;
  isPhoneVerified: boolean;
  isActive: boolean;
}

export interface OtpRecord {
  otpId: string;
  userId: string;
  otpHash: string;
  purpose: OtpPurpose;
  expiresAt: Date;
  attempts: number;
  usedAt: Date | null;
  createdAt: Date;
}

export interface RefreshTokenRecord {
  tokenId: string;
  userId: string;
  tokenHash: string;
  expiresAt: Date;
  revokedAt: Date | null;
}

export interface CreatePatientInput {
  phoneE164: string;
  email: string;
  passwordHash: string;
  fullName: string;
  dateOfBirth?: string;
  gender?: string;
}

export interface AuthRepository {
  findUserByEmail(email: string): Promise<UserRecord | null>;
  findUserByPhone(phoneE164: string): Promise<UserRecord | null>;
  findUserById(userId: string): Promise<UserRecord | null>;
  createPatientUser(input: CreatePatientInput): Promise<UserRecord>;
  markEmailVerified(userId: string): Promise<void>;
  updatePasswordHash(userId: string, passwordHash: string): Promise<void>;

  createOtp(input: {
    userId: string;
    otpHash: string;
    purpose: OtpPurpose;
    expiresAt: Date;
  }): Promise<OtpRecord>;
  findLatestOtp(userId: string, purpose: OtpPurpose): Promise<OtpRecord | null>;
  incrementOtpAttempts(otpId: string): Promise<void>;
  markOtpUsed(otpId: string): Promise<void>;

  saveRefreshToken(input: {
    tokenId: string;
    userId: string;
    tokenHash: string;
    expiresAt: Date;
  }): Promise<void>;
  findRefreshToken(tokenHash: string): Promise<RefreshTokenRecord | null>;
  revokeRefreshToken(tokenHash: string): Promise<void>;
  revokeAllUserRefreshTokens(userId: string): Promise<void>;
}

export class PostgresAuthRepository implements AuthRepository {
  constructor(private readonly pool: Pool) {}

  private mapUser(row: Record<string, unknown>): UserRecord {
    return {
      userId: String(row.user_id),
      phoneE164: String(row.phone_e164),
      email: String(row.email),
      passwordHash: String(row.password_hash),
      role: row.role as UserRole,
      preferredLang: row.preferred_lang as 'en' | 'am',
      calendarPref: row.calendar_pref as 'GC' | 'EC',
      isEmailVerified: Boolean(row.is_email_verified),
      isPhoneVerified: Boolean(row.is_phone_verified),
      isActive: Boolean(row.is_active),
    };
  }

  async findUserByEmail(email: string): Promise<UserRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM users WHERE LOWER(email) = LOWER($1) AND deleted_at IS NULL LIMIT 1`,
      [email]
    );
    return res.rowCount ? this.mapUser(res.rows[0]) : null;
  }

  async findUserByPhone(phoneE164: string): Promise<UserRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM users WHERE phone_e164 = $1 AND deleted_at IS NULL LIMIT 1`,
      [phoneE164]
    );
    return res.rowCount ? this.mapUser(res.rows[0]) : null;
  }

  async findUserById(userId: string): Promise<UserRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM users WHERE user_id = $1 AND deleted_at IS NULL LIMIT 1`,
      [userId]
    );
    return res.rowCount ? this.mapUser(res.rows[0]) : null;
  }

  async createPatientUser(input: CreatePatientInput): Promise<UserRecord> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const userRes = await client.query(
        `INSERT INTO users (phone_e164, email, password_hash, role)
         VALUES ($1, LOWER($2), $3, 'PATIENT')
         RETURNING *`,
        [input.phoneE164, input.email, input.passwordHash]
      );
      const user = this.mapUser(userRes.rows[0]);

      await client.query(
        `INSERT INTO patients (user_id, full_name, date_of_birth, gender)
         VALUES ($1, $2, $3, $4)`,
        [user.userId, input.fullName, input.dateOfBirth || null, input.gender || null]
      );

      await client.query('COMMIT');
      return user;
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async markEmailVerified(userId: string): Promise<void> {
    await this.pool.query(
      `UPDATE users SET is_email_verified = TRUE, updated_at = NOW() WHERE user_id = $1`,
      [userId]
    );
  }

  async updatePasswordHash(userId: string, passwordHash: string): Promise<void> {
    await this.pool.query(
      `UPDATE users SET password_hash = $2, updated_at = NOW() WHERE user_id = $1`,
      [userId, passwordHash]
    );
  }

  async createOtp(input: {
    userId: string;
    otpHash: string;
    purpose: OtpPurpose;
    expiresAt: Date;
  }): Promise<OtpRecord> {
    const res = await this.pool.query(
      `INSERT INTO email_otps (user_id, otp_hash, purpose, expires_at)
       VALUES ($1, $2, $3, $4)
       RETURNING *`,
      [input.userId, input.otpHash, input.purpose, input.expiresAt]
    );
    const row = res.rows[0];
    return {
      otpId: String(row.otp_id),
      userId: String(row.user_id),
      otpHash: String(row.otp_hash),
      purpose: row.purpose as OtpPurpose,
      expiresAt: new Date(row.expires_at),
      attempts: Number(row.attempts),
      usedAt: row.used_at ? new Date(row.used_at) : null,
      createdAt: new Date(row.created_at),
    };
  }

  async findLatestOtp(
    userId: string,
    purpose: OtpPurpose
  ): Promise<OtpRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM email_otps
       WHERE user_id = $1 AND purpose = $2
       ORDER BY created_at DESC
       LIMIT 1`,
      [userId, purpose]
    );
    if (!res.rowCount) return null;
    const row = res.rows[0];
    return {
      otpId: String(row.otp_id),
      userId: String(row.user_id),
      otpHash: String(row.otp_hash),
      purpose: row.purpose as OtpPurpose,
      expiresAt: new Date(row.expires_at),
      attempts: Number(row.attempts),
      usedAt: row.used_at ? new Date(row.used_at) : null,
      createdAt: new Date(row.created_at),
    };
  }

  async incrementOtpAttempts(otpId: string): Promise<void> {
    await this.pool.query(
      `UPDATE email_otps SET attempts = attempts + 1 WHERE otp_id = $1`,
      [otpId]
    );
  }

  async markOtpUsed(otpId: string): Promise<void> {
    await this.pool.query(
      `UPDATE email_otps SET used_at = NOW() WHERE otp_id = $1`,
      [otpId]
    );
  }

  async saveRefreshToken(input: {
    tokenId: string;
    userId: string;
    tokenHash: string;
    expiresAt: Date;
  }): Promise<void> {
    await this.pool.query(
      `INSERT INTO refresh_tokens (token_id, user_id, token_hash, expires_at)
       VALUES ($1, $2, $3, $4)`,
      [input.tokenId, input.userId, input.tokenHash, input.expiresAt]
    );
  }

  async findRefreshToken(tokenHash: string): Promise<RefreshTokenRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM refresh_tokens WHERE token_hash = $1 LIMIT 1`,
      [tokenHash]
    );
    if (!res.rowCount) return null;
    const row = res.rows[0];
    return {
      tokenId: String(row.token_id),
      userId: String(row.user_id),
      tokenHash: String(row.token_hash),
      expiresAt: new Date(row.expires_at),
      revokedAt: row.revoked_at ? new Date(row.revoked_at) : null,
    };
  }

  async revokeRefreshToken(tokenHash: string): Promise<void> {
    await this.pool.query(
      `UPDATE refresh_tokens SET revoked_at = NOW() WHERE token_hash = $1 AND revoked_at IS NULL`,
      [tokenHash]
    );
  }

  async revokeAllUserRefreshTokens(userId: string): Promise<void> {
    await this.pool.query(
      `UPDATE refresh_tokens SET revoked_at = NOW() WHERE user_id = $1 AND revoked_at IS NULL`,
      [userId]
    );
  }
}
