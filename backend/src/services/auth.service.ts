import crypto from 'node:crypto';
import { AuthRepository, UserRecord } from '../repositories/auth.repository';
import { OtpProvider, OtpPurpose } from './otp.service';
import {
  generateNumericOtp,
  hashPassword,
  hashSha256,
  signAccessToken,
  signRefreshToken,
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

export class AuthService {
  constructor(
    private readonly repo: AuthRepository,
    private readonly otpProvider: OtpProvider
  ) {}

  async register(input: {
    fullName: string;
    phone: string;
    email: string;
    password: string;
    dateOfBirth?: string;
    gender?: string;
  }) {
    const phoneE164 = normalizeEthiopianPhone(input.phone);
    if (!phoneE164) {
      throw new AppError(
        400,
        'Invalid Ethiopian phone number. Use +2519..., +2517..., 09..., or 07...',
        'INVALID_PHONE'
      );
    }

    const emailNormalized = input.email.trim().toLowerCase();

    const existingPhone = await this.repo.findUserByPhone(phoneE164);
    if (existingPhone) {
      throw new AppError(409, 'Phone number is already registered', 'PHONE_EXISTS');
    }

    const existingEmail = await this.repo.findUserByEmail(emailNormalized);
    if (existingEmail) {
      throw new AppError(409, 'Email address is already registered', 'EMAIL_EXISTS');
    }

    const passwordHash = await hashPassword(input.password);
    const user = await this.repo.createPatientUser({
      phoneE164,
      email: emailNormalized,
      passwordHash,
      fullName: input.fullName.trim(),
      dateOfBirth: input.dateOfBirth,
      gender: input.gender,
    });

    await this.issueAndSendOtp(user.userId, user.email, 'REGISTER', input.fullName);

    return {
      userId: user.userId,
      phoneE164: user.phoneE164,
      email: user.email,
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
    const refreshToken = signRefreshToken({ sub: user.userId, jti: tokenId });
    const refreshHash = hashSha256(refreshToken);
    const expiresAt = new Date(
      Date.now() + REFRESH_EXPIRY_DAYS * 24 * 60 * 60_000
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
      user: {
        userId: user.userId,
        phoneE164: user.phoneE164,
        email: user.email,
        role: user.role,
        preferredLang: user.preferredLang,
        calendarPref: user.calendarPref,
      },
    };
  }
}
