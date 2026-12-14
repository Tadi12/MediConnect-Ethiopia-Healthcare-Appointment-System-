import { Pool } from 'pg';
import { OtpPurpose } from '../services/otp.service';
import { UserRole } from '../utils/crypto';

export interface UserRecord {
  userId: string;
  phoneE164: string | null;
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
  phoneE164: string | null;
  role?: UserRole;
  email: string;
  passwordHash: string;
  fullName: string;
  dateOfBirth?: string;
  gender?: string;
}

export interface UserProfileRecord {
  userId: string;
  role: UserRole;
  fullName: string | null;
  phoneE164: string | null;
  email: string;
  preferredLang: 'en' | 'am';
  calendarPref: 'GC' | 'EC';
  gender: string | null;
  dateOfBirth: string | null;
  address: string | null;
  emergencyContactName: string | null;
  emergencyContactPhone: string | null;
  jobTitle: string | null;
  specializationName: string | null;
  facilityName: string | null;
  facilityType: string | null;
  profilePictureUrl: string | null;
}

export interface UserProfilePatch {
  fullName?: string;
  phoneE164?: string;
  email?: string;
  preferredLang?: 'en' | 'am';
  gender?: string | null;
  dateOfBirth?: string | null;
  address?: string | null;
  emergencyContactName?: string | null;
  emergencyContactPhone?: string | null;
  jobTitle?: string | null;
  profilePictureUrl?: string | null;
}

export interface AuthRepository {
  findUserByEmail(email: string): Promise<UserRecord | null>;
  findUserByPhone(phoneE164: string): Promise<UserRecord | null>;
  findUserById(userId: string): Promise<UserRecord | null>;
  createPatientUser(input: CreatePatientInput): Promise<UserRecord>;
  markEmailVerified(userId: string): Promise<void>;
  updatePasswordHash(userId: string, passwordHash: string): Promise<void>;
  getUserProfile?(userId: string): Promise<UserProfileRecord | null>;
  updateUserProfile?(
    userId: string,
    patch: UserProfilePatch
  ): Promise<UserProfileRecord | null>;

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
      phoneE164: (row.phone_e164 as string | null) ?? null,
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
    const role: UserRole = input.role ?? 'PATIENT';
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const userRes = await client.query(
        `INSERT INTO users (phone_e164, email, password_hash, role, full_name)
         VALUES ($1, LOWER($2), $3, $4, $5)
         RETURNING *`,
        [input.phoneE164, input.email, input.passwordHash, role, input.fullName]
      );
      const user = this.mapUser(userRes.rows[0]);

      if (role === 'PATIENT') {
        await client.query(
          `INSERT INTO patients (user_id, full_name, date_of_birth, gender)
           VALUES ($1, $2, $3, $4)`,
          [user.userId, input.fullName, input.dateOfBirth || null, input.gender || null]
        );
      }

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

  private static readonly PROFILE_SELECT = `
    SELECT
      u.user_id, u.role, u.phone_e164, u.email, u.preferred_lang, u.calendar_pref,
      u.full_name AS user_full_name, u.job_title AS user_job_title,
      u.profile_picture_url AS user_photo,
      p.user_id AS has_patient, p.full_name AS patient_name,
      p.date_of_birth, p.gender, p.address, p.emergency_contact,
      p.emergency_contact_phone, p.profile_picture_url AS patient_photo,
      fs.user_id AS has_staff, fs.full_name AS staff_name,
      fs.job_title AS staff_job_title, fs.profile_picture_url AS staff_photo,
      d.full_name AS doctor_name, d.profile_picture_url AS doctor_photo,
      s.name_en AS specialization_name,
      f.name AS facility_name, f.facility_type
    FROM users u
    LEFT JOIN patients p ON p.user_id = u.user_id
    LEFT JOIN facility_staff fs ON fs.user_id = u.user_id
    LEFT JOIN doctors d ON d.user_id = u.user_id
    LEFT JOIN specializations s ON s.specialization_id = d.specialization_id
    LEFT JOIN healthcare_facilities f
      ON f.facility_id = COALESCE(fs.facility_id, d.facility_id)
    WHERE u.user_id = $1 AND u.deleted_at IS NULL
    LIMIT 1`;

  private mapProfile(row: Record<string, unknown>): {
    record: UserProfileRecord;
    hasPatientRow: boolean;
    hasStaffRow: boolean;
  } {
    const role = row.role as UserRole;
    const dob = row.date_of_birth;
    const record: UserProfileRecord = {
      userId: String(row.user_id),
      role,
      fullName: null,
      phoneE164: (row.phone_e164 as string | null) ?? null,
      email: String(row.email),
      preferredLang: row.preferred_lang as 'en' | 'am',
      calendarPref: row.calendar_pref as 'GC' | 'EC',
      gender: (row.gender as string | null) ?? null,
      dateOfBirth: dob
        ? dob instanceof Date
          ? dob.toISOString().slice(0, 10)
          : String(dob).slice(0, 10)
        : null,
      address: (row.address as string | null) ?? null,
      emergencyContactName: (row.emergency_contact as string | null) ?? null,
      emergencyContactPhone:
        (row.emergency_contact_phone as string | null) ?? null,
      jobTitle: null,
      specializationName: (row.specialization_name as string | null) ?? null,
      facilityName: (row.facility_name as string | null) ?? null,
      facilityType: (row.facility_type as string | null) ?? null,
      profilePictureUrl: null,
    };
    if (role === 'PATIENT') {
      record.fullName =
        (row.patient_name as string | null) ??
        (row.user_full_name as string | null);
      record.profilePictureUrl =
        (row.patient_photo as string | null) ??
        (row.user_photo as string | null);
    } else if (role === 'DOCTOR') {
      record.fullName =
        (row.doctor_name as string | null) ??
        (row.user_full_name as string | null);
      record.profilePictureUrl =
        (row.doctor_photo as string | null) ??
        (row.user_photo as string | null);
    } else if (role === 'FACILITY_ADMIN' || role === 'CHECK_IN_STAFF') {
      record.fullName =
        (row.staff_name as string | null) ??
        (row.user_full_name as string | null);
      record.jobTitle =
        (row.staff_job_title as string | null) ??
        (row.user_job_title as string | null);
      record.profilePictureUrl =
        (row.staff_photo as string | null) ??
        (row.user_photo as string | null);
    } else {
      record.fullName = (row.user_full_name as string | null) ?? null;
      record.jobTitle = (row.user_job_title as string | null) ?? null;
      record.profilePictureUrl = (row.user_photo as string | null) ?? null;
      record.facilityName = null;
      record.facilityType = null;
    }
    return {
      record,
      hasPatientRow: Boolean(row.has_patient),
      hasStaffRow: Boolean(row.has_staff),
    };
  }

  async getUserProfile(userId: string): Promise<UserProfileRecord | null> {
    const res = await this.pool.query(
      PostgresAuthRepository.PROFILE_SELECT,
      [userId]
    );
    return res.rowCount ? this.mapProfile(res.rows[0]).record : null;
  }

  async updateUserProfile(
    userId: string,
    patch: UserProfilePatch
  ): Promise<UserProfileRecord | null> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const found = await client.query(
        PostgresAuthRepository.PROFILE_SELECT,
        [userId]
      );
      if (!found.rowCount) {
        await client.query('ROLLBACK');
        return null;
      }
      const { record: current, hasPatientRow, hasStaffRow } =
        this.mapProfile(found.rows[0]);

      const sets: string[] = [];
      const params: unknown[] = [];
      const push = (assignment: string, value: unknown) => {
        params.push(value);
        sets.push(assignment.replace('?', `$${params.length}`));
      };
      if (patch.phoneE164 !== undefined) {
        push('phone_e164 = ?', patch.phoneE164);
      }
      if (patch.email !== undefined) {
        push('email = ?', patch.email);
        sets.push(
          `is_email_verified = CASE WHEN email = $${params.length} THEN is_email_verified ELSE FALSE END`
        );
      }
      if (patch.preferredLang !== undefined) {
        push('preferred_lang = ?', patch.preferredLang);
      }
      if (patch.fullName !== undefined) {
        push('full_name = ?', patch.fullName);
      }
      if (patch.jobTitle !== undefined) {
        push('job_title = ?', patch.jobTitle);
      }
      if (patch.profilePictureUrl !== undefined) {
        push('profile_picture_url = ?', patch.profilePictureUrl);
      }
      if (sets.length > 0) {
        params.push(userId);
        await client.query(
          `UPDATE users SET ${sets.join(', ')}, updated_at = NOW() WHERE user_id = $${params.length}`,
          params
        );
      }

      if (current.role === 'PATIENT') {
        const patientPatch: Record<string, unknown> = {};
        if (patch.fullName !== undefined) patientPatch.full_name = patch.fullName;
        if (patch.dateOfBirth !== undefined) {
          patientPatch.date_of_birth = patch.dateOfBirth;
        }
        if (patch.gender !== undefined) patientPatch.gender = patch.gender;
        if (patch.address !== undefined) patientPatch.address = patch.address;
        if (patch.emergencyContactName !== undefined) {
          patientPatch.emergency_contact = patch.emergencyContactName;
        }
        if (patch.emergencyContactPhone !== undefined) {
          patientPatch.emergency_contact_phone = patch.emergencyContactPhone;
        }
        if (patch.profilePictureUrl !== undefined) {
          patientPatch.profile_picture_url = patch.profilePictureUrl;
        }
        if (Object.keys(patientPatch).length > 0) {
          if (hasPatientRow) {
            const cols = Object.keys(patientPatch);
            const values = cols.map((c) => patientPatch[c]);
            await client.query(
              `UPDATE patients SET ${cols
                .map((c, idx) => `${c} = $${idx + 1}`)
                .join(', ')}, updated_at = NOW() WHERE user_id = $${cols.length + 1}`,
              [...values, userId]
            );
          } else {
            await client.query(
              `INSERT INTO patients (user_id, full_name, date_of_birth, gender, address, emergency_contact, emergency_contact_phone, profile_picture_url)
               VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
              [
                userId,
                patch.fullName ?? '',
                patch.dateOfBirth ?? null,
                patch.gender ?? null,
                patch.address ?? null,
                patch.emergencyContactName ?? null,
                patch.emergencyContactPhone ?? null,
                patch.profilePictureUrl ?? null,
              ]
            );
          }
        }
      } else if (current.role === 'FACILITY_ADMIN' || current.role === 'CHECK_IN_STAFF') {
        if (hasStaffRow) {
          const staffPatch: Record<string, unknown> = {};
          if (patch.fullName !== undefined) staffPatch.full_name = patch.fullName;
          if (patch.jobTitle !== undefined) staffPatch.job_title = patch.jobTitle;
          if (patch.profilePictureUrl !== undefined) {
            staffPatch.profile_picture_url = patch.profilePictureUrl;
          }
          const cols = Object.keys(staffPatch);
          if (cols.length > 0) {
            const values = cols.map((c) => staffPatch[c]);
            await client.query(
              `UPDATE facility_staff SET ${cols
                .map((c, idx) => `${c} = $${idx + 1}`)
                .join(', ')}, updated_at = NOW() WHERE user_id = $${cols.length + 1}`,
              [...values, userId]
            );
          }
        }
      }

      await client.query('COMMIT');
      return this.getUserProfile(userId);
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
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
