import crypto from 'node:crypto';
import {
  AuthRepository,
  UserProfilePatch,
  UserRecord,
} from '../repositories/auth.repository';
import { avatarUrlFor, writeAvatarFile } from '../utils/avatar';
import { OtpProvider, OtpPurpose } from './otp.service';
import {
  generateNumericOtp,
  hashPassword,
  hashSha256,
  signAccessToken,
  signRefreshToken,
  UserRole,
  verifyPassword,
  verifyRefreshToken,
} from '../utils/crypto';
import { normalizeEthiopianPhone } from '../utils/phone';

export class AppError extends Error {
  constructor(
    public readonly statusCode: number,
    message: string,
    public readonly code?: string
  ) {
    super(message);
  }
}

const OTP_EXPIRY_MINUTES = 10;
const OTP_MAX_ATTEMPTS = 5;
const OTP_RESEND_COOLDOWN_MS = 60_000;
const REFRESH_EXPIRY_DAYS = 14;
// Patients stay signed in for at least a week; keep them signed in for 30 days.
const PATIENT_REFRESH_EXPIRY_DAYS = 30;

export class AuthService {
  constructor(
    private readonly repo: AuthRepository,
    private readonly otpProvider: OtpProvider
  ) {}

  async register(input: {
    fullName: string;
    phone?: string;
    email: string;
    password: string;
    role?: UserRole;
    dateOfBirth?: string;
    gender?: string;
  }) {
    let phoneE164: string | null = null;
    if (input.phone !== undefined && input.phone.trim() !== '') {
      phoneE164 = normalizeEthiopianPhone(input.phone);
      if (!phoneE164) {
        throw new AppError(
          400,
          'Invalid Ethiopian phone number. Use +2519..., +2517..., 09..., or 07...',
          'INVALID_PHONE'
        );
      }

      const existingPhone = await this.repo.findUserByPhone(phoneE164);
      if (existingPhone) {
        throw new AppError(409, 'Phone number is already registered', 'PHONE_EXISTS');
      }
    }

    const emailNormalized = input.email.trim().toLowerCase();

    const existingEmail = await this.repo.findUserByEmail(emailNormalized);
    if (existingEmail) {
      throw new AppError(409, 'Email address is already registered', 'EMAIL_EXISTS');
    }

    const passwordHash = await hashPassword(input.password);
    const user = await this.repo.createPatientUser({
      phoneE164,
      email: emailNormalized,
      passwordHash,
      role: input.role ?? 'PATIENT',
      fullName: input.fullName.trim(),
      dateOfBirth: input.dateOfBirth,
      gender: input.gender,
    });

    await this.issueAndSendOtp(user.userId, user.email, 'REGISTER', input.fullName);

    return {
      userId: user.userId,
      phoneE164: user.phoneE164,
      email: user.email,
      role: user.role,
      isEmailVerified: user.isEmailVerified,
      message: 'Registration successful. Please verify your email using the OTP sent.',
    };
  }

  async verifyEmailOtp(email: string, otpCode: string) {
    const user = await this.repo.findUserByEmail(email.trim().toLowerCase());
    if (!user) {
      throw new AppError(404, 'Account not found', 'USER_NOT_FOUND');
    }

    await this.consumeOtp(user.userId, otpCode, 'REGISTER');
    await this.repo.markEmailVerified(user.userId);

    return {
      verified: true,
      message: 'Email verified successfully. You may now log in.',
    };
  }

  async resendOtp(email: string, purpose: OtpPurpose = 'REGISTER') {
    const user = await this.repo.findUserByEmail(email.trim().toLowerCase());
    if (!user) {
      throw new AppError(404, 'Account not found', 'USER_NOT_FOUND');
    }
    if (purpose === 'REGISTER' && user.isEmailVerified) {
      throw new AppError(400, 'Email is already verified', 'ALREADY_VERIFIED');
    }

    const latest = await this.repo.findLatestOtp(user.userId, purpose);
    if (
      latest &&
      Date.now() - latest.createdAt.getTime() < OTP_RESEND_COOLDOWN_MS
    ) {
      throw new AppError(
        429,
        'Please wait 60 seconds before requesting another OTP',
        'OTP_COOLDOWN'
      );
    }

    await this.issueAndSendOtp(user.userId, user.email, purpose);
    return { message: 'OTP dispatched to your email address.' };
  }

  async login(identifier: string, password: string) {
    const trimmed = identifier.trim();
    const phoneE164 = normalizeEthiopianPhone(trimmed);
    const user = phoneE164
      ? await this.repo.findUserByPhone(phoneE164)
      : await this.repo.findUserByEmail(trimmed.toLowerCase());

    if (!user || !user.isActive) {
      throw new AppError(401, 'Invalid credentials', 'INVALID_CREDENTIALS');
    }

    const validPassword = await verifyPassword(password, user.passwordHash);
    if (!validPassword) {
      throw new AppError(401, 'Invalid credentials', 'INVALID_CREDENTIALS');
    }

    if (!user.isEmailVerified) {
      throw new AppError(
        403,
        'Email is not verified. Please verify your account with the OTP sent to your email.',
        'EMAIL_NOT_VERIFIED'
      );
    }

    return this.issueSessionTokens(user);
  }

  async forgotPassword(email: string) {
    const user = await this.repo.findUserByEmail(email.trim().toLowerCase());
    if (user && user.isActive) {
      await this.issueAndSendOtp(user.userId, user.email, 'PASSWORD_RESET');
    }
    return {
      message: 'If an account exists for this email, a password reset OTP has been sent.',
    };
  }

  async resetPassword(email: string, otpCode: string, newPassword: string) {
    const user = await this.repo.findUserByEmail(email.trim().toLowerCase());
    if (!user) {
      throw new AppError(404, 'Account not found', 'USER_NOT_FOUND');
    }

    await this.consumeOtp(user.userId, otpCode, 'PASSWORD_RESET');
    const newHash = await hashPassword(newPassword);
    await this.repo.updatePasswordHash(user.userId, newHash);
    await this.repo.revokeAllUserRefreshTokens(user.userId);

    return { message: 'Password updated successfully.' };
  }

  async changePassword(
    userId: string,
    currentPassword: string,
    newPassword: string
  ) {
    const user = await this.repo.findUserById(userId);
    if (!user || !user.isActive) {
      throw new AppError(401, 'User account inactive', 'USER_INACTIVE');
    }

    const valid = await verifyPassword(currentPassword, user.passwordHash);
    if (!valid) {
      throw new AppError(
        400,
        'Current password is incorrect',
        'INVALID_CURRENT_PASSWORD'
      );
    }

    if (currentPassword === newPassword) {
      throw new AppError(
        400,
        'New password must be different from your current password',
        'SAME_PASSWORD'
      );
    }

    const newHash = await hashPassword(newPassword);
    await this.repo.updatePasswordHash(user.userId, newHash);

    return { message: 'Password updated successfully.' };
  }

  async refresh(refreshToken: string) {
    let payload;
    try {
      payload = verifyRefreshToken(refreshToken);
    } catch {
      throw new AppError(401, 'Invalid or expired refresh token', 'INVALID_REFRESH');
    }

    const tokenHash = hashSha256(refreshToken);
    const stored = await this.repo.findRefreshToken(tokenHash);
    if (!stored || stored.revokedAt || stored.expiresAt.getTime() <= Date.now()) {
      throw new AppError(401, 'Refresh token revoked or expired', 'INVALID_REFRESH');
    }

    const user = await this.repo.findUserById(payload.sub);
    if (!user || !user.isActive) {
      throw new AppError(401, 'User account inactive', 'USER_INACTIVE');
    }

    await this.repo.revokeRefreshToken(tokenHash);
    return this.issueSessionTokens(user);
  }

  async getSessionUser(userId: string) {
    const user = await this.repo.findUserById(userId);
    if (!user || !user.isActive) {
      throw new AppError(401, 'User account inactive', 'USER_INACTIVE');
    }
    return { user: sessionUserPayload(user) };
  }

  async logout(refreshToken: string) {
    const tokenHash = hashSha256(refreshToken);
    await this.repo.revokeRefreshToken(tokenHash);
    return { message: 'Logged out successfully.' };
  }

  private async issueAndSendOtp(
    userId: string,
    email: string,
    purpose: OtpPurpose,
    fullName?: string
  ) {
    const otpCode = generateNumericOtp(6);
    const otpHash = hashSha256(otpCode);
    const expiresAt = new Date(Date.now() + OTP_EXPIRY_MINUTES * 60_000);

    await this.repo.createOtp({ userId, otpHash, purpose, expiresAt });
    await this.otpProvider.sendOtp({
      toEmail: email,
      fullName,
      otpCode,
      purpose,
      expiresInMinutes: OTP_EXPIRY_MINUTES,
    });
  }

  async getMyProfile(userId: string) {
    if (!this.repo.getUserProfile) {
      throw new AppError(501, 'Profile is not supported', 'NOT_SUPPORTED');
    }
    const profile = await this.repo.getUserProfile(userId);
    if (!profile) {
      throw new AppError(404, 'Account not found', 'USER_NOT_FOUND');
    }
    return profile;
  }

  async updateMyProfile(
    userId: string,
    patch: {
      fullName?: string;
      phone?: string;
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
  ) {
    if (!this.repo.updateUserProfile) {
      throw new AppError(501, 'Profile is not supported', 'NOT_SUPPORTED');
    }
    const existing = await this.repo.findUserById(userId);
    if (!existing) {
      throw new AppError(404, 'Account not found', 'USER_NOT_FOUND');
    }
    if (existing.role === 'DOCTOR') {
      throw new AppError(
        403,
        'Use the doctor profile endpoints to update a doctor profile',
        'DOCTOR_PROFILE_READ_ONLY'
      );
    }

    const normalized: UserProfilePatch = {};
    if (patch.fullName !== undefined) {
      normalized.fullName = patch.fullName.trim();
    }
    if (patch.phone !== undefined) {
      const phoneE164 = normalizeEthiopianPhone(patch.phone);
      if (!phoneE164) {
        throw new AppError(
          400,
          'Invalid Ethiopian phone number. Use +2519..., +2517..., 09..., or 07...',
          'INVALID_PHONE'
        );
      }
      const clash = await this.repo.findUserByPhone(phoneE164);
      if (clash && clash.userId !== userId) {
        throw new AppError(409, 'Phone number is already registered', 'PHONE_EXISTS');
      }
      normalized.phoneE164 = phoneE164;
    }
    if (patch.email !== undefined) {
      const email = patch.email.trim().toLowerCase();
      const clash = await this.repo.findUserByEmail(email);
      if (clash && clash.userId !== userId) {
        throw new AppError(409, 'Email address is already registered', 'EMAIL_EXISTS');
      }
      normalized.email = email;
    }
    if (patch.preferredLang !== undefined) {
      normalized.preferredLang = patch.preferredLang;
    }
    if (patch.gender !== undefined) normalized.gender = patch.gender;
    if (patch.dateOfBirth !== undefined) {
      normalized.dateOfBirth = patch.dateOfBirth;
    }
    if (patch.address !== undefined) normalized.address = patch.address;
    if (patch.emergencyContactName !== undefined) {
      normalized.emergencyContactName = patch.emergencyContactName;
    }
    if (patch.emergencyContactPhone !== undefined) {
      normalized.emergencyContactPhone = patch.emergencyContactPhone;
    }
    if (patch.jobTitle !== undefined) normalized.jobTitle = patch.jobTitle;
    if (patch.profilePictureUrl !== undefined) {
      normalized.profilePictureUrl = patch.profilePictureUrl;
    }

    const updated = await this.repo.updateUserProfile(userId, normalized);
    if (!updated) {
      throw new AppError(404, 'Account not found', 'USER_NOT_FOUND');
    }
    return updated;
  }

  async uploadMyAvatar(
    userId: string,
    mimeType: string,
    buffer: Buffer,
    originBase: string | null
  ) {
    const existing = await this.repo.findUserById(userId);
    if (!existing) {
      throw new AppError(404, 'Account not found', 'USER_NOT_FOUND');
    }
    if (existing.role === 'DOCTOR') {
      throw new AppError(
        403,
        'Use the doctor profile endpoints to update a doctor profile',
        'DOCTOR_PROFILE_READ_ONLY'
      );
    }
    const filename = writeAvatarFile(userId, mimeType, buffer);
    return this.updateMyProfile(userId, {
      profilePictureUrl: avatarUrlFor(filename, originBase),
    });
  }

  private async consumeOtp(
    userId: string,
    otpCode: string,
    purpose: OtpPurpose
  ) {
    const otp = await this.repo.findLatestOtp(userId, purpose);
    if (!otp || otp.usedAt) {
      throw new AppError(400, 'No active OTP found. Please request a new one.', 'OTP_INVALID');
    }
    if (otp.expiresAt.getTime() <= Date.now()) {
      throw new AppError(400, 'OTP has expired. Please request a new one.', 'OTP_EXPIRED');
    }
    if (otp.attempts >= OTP_MAX_ATTEMPTS) {
      throw new AppError(429, 'Maximum OTP verification attempts exceeded', 'OTP_LOCKED');
    }

    const candidateHash = hashSha256(otpCode.trim());
    if (candidateHash !== otp.otpHash) {
      await this.repo.incrementOtpAttempts(otp.otpId);
      throw new AppError(400, 'Invalid OTP code', 'OTP_MISMATCH');
    }

    await this.repo.markOtpUsed(otp.otpId);
  }

  private async issueSessionTokens(user: UserRecord) {
    const accessToken = signAccessToken({
      sub: user.userId,
      role: user.role,
      email: user.email,
    });

    const tokenId = crypto.randomUUID();
    const refreshExpiryDays =
      user.role === 'PATIENT'
        ? PATIENT_REFRESH_EXPIRY_DAYS
        : REFRESH_EXPIRY_DAYS;
    const refreshToken = signRefreshToken(
      { sub: user.userId, jti: tokenId },
      refreshExpiryDays * 24 * 60 * 60
    );
    const refreshHash = hashSha256(refreshToken);
    const expiresAt = new Date(
      Date.now() + refreshExpiryDays * 24 * 60 * 60_000
    );

    await this.repo.saveRefreshToken({
      tokenId,
      userId: user.userId,
      tokenHash: refreshHash,
      expiresAt,
    });

    return {
      accessToken,
      refreshToken,
      user: sessionUserPayload(user),
    };
  }
}

function sessionUserPayload(user: UserRecord) {
  return {
    userId: user.userId,
    phoneE164: user.phoneE164,
    email: user.email,
    role: user.role,
    preferredLang: user.preferredLang,
    calendarPref: user.calendarPref,
  };
}
