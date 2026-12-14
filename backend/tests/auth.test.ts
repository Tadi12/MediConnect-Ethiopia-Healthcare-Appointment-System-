import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { describe, it } from 'node:test';
import request from 'supertest';
import { createApp } from '../src/app';
import {
  AuthRepository,
  CreatePatientInput,
  OtpRecord,
  RefreshTokenRecord,
  UserRecord,
} from '../src/repositories/auth.repository';
import { MockOtpProvider, OtpPurpose } from '../src/services/otp.service';
import { normalizeEthiopianPhone } from '../src/utils/phone';

class InMemoryAuthRepository implements AuthRepository {
  private users: UserRecord[] = [];
  private otps: OtpRecord[] = [];
  private refreshTokens: RefreshTokenRecord[] = [];

  async findUserByEmail(email: string): Promise<UserRecord | null> {
    return (
      this.users.find((u) => u.email.toLowerCase() === email.toLowerCase()) ||
      null
    );
  }

  async findUserByPhone(phoneE164: string): Promise<UserRecord | null> {
    return this.users.find((u) => u.phoneE164 === phoneE164) || null;
  }

  async findUserById(userId: string): Promise<UserRecord | null> {
    return this.users.find((u) => u.userId === userId) || null;
  }

  async createPatientUser(input: CreatePatientInput): Promise<UserRecord> {
    const user: UserRecord = {
      userId: crypto.randomUUID(),
      phoneE164: input.phoneE164,
      email: input.email.toLowerCase(),
      passwordHash: input.passwordHash,
      role: input.role ?? 'PATIENT',
      preferredLang: 'en',
      calendarPref: 'GC',
      isEmailVerified: false,
      isPhoneVerified: false,
      isActive: true,
    };
    this.users.push(user);
    return user;
  }

  async markEmailVerified(userId: string): Promise<void> {
    const user = this.users.find((u) => u.userId === userId);
    if (user) user.isEmailVerified = true;
  }

  async updatePasswordHash(userId: string, passwordHash: string): Promise<void> {
    const user = this.users.find((u) => u.userId === userId);
    if (user) user.passwordHash = passwordHash;
  }

  async createOtp(input: {
    userId: string;
    otpHash: string;
    purpose: OtpPurpose;
    expiresAt: Date;
  }): Promise<OtpRecord> {
    const otp: OtpRecord = {
      otpId: crypto.randomUUID(),
      userId: input.userId,
      otpHash: input.otpHash,
      purpose: input.purpose,
      expiresAt: input.expiresAt,
      attempts: 0,
      usedAt: null,
      createdAt: new Date(),
    };
    this.otps.push(otp);
    return otp;
  }

  async findLatestOtp(
    userId: string,
    purpose: OtpPurpose
  ): Promise<OtpRecord | null> {
    const matches = this.otps.filter(
      (o) => o.userId === userId && o.purpose === purpose
    );
    return matches.length ? matches[matches.length - 1] : null;
  }

  async incrementOtpAttempts(otpId: string): Promise<void> {
    const otp = this.otps.find((o) => o.otpId === otpId);
    if (otp) otp.attempts += 1;
  }

  async markOtpUsed(otpId: string): Promise<void> {
    const otp = this.otps.find((o) => o.otpId === otpId);
    if (otp) otp.usedAt = new Date();
  }

  async saveRefreshToken(input: {
    tokenId: string;
    userId: string;
    tokenHash: string;
    expiresAt: Date;
  }): Promise<void> {
    this.refreshTokens.push({
      ...input,
      revokedAt: null,
    });
  }

  async findRefreshToken(tokenHash: string): Promise<RefreshTokenRecord | null> {
    return (
      this.refreshTokens.find((t) => t.tokenHash === tokenHash) || null
    );
  }

  async revokeRefreshToken(tokenHash: string): Promise<void> {
    const token = this.refreshTokens.find((t) => t.tokenHash === tokenHash);
    if (token && !token.revokedAt) token.revokedAt = new Date();
  }

  async revokeAllUserRefreshTokens(userId: string): Promise<void> {
    for (const token of this.refreshTokens) {
      if (token.userId === userId && !token.revokedAt) {
        token.revokedAt = new Date();
      }
    }
  }
}

describe('Ethiopian Phone Normalizer', () => {
  it('normalizes 09, 07, +2519, +2517 formats to E.164', () => {
    assert.equal(normalizeEthiopianPhone('0911223344'), '+251911223344');
    assert.equal(normalizeEthiopianPhone('0711223344'), '+251711223344');
    assert.equal(normalizeEthiopianPhone('+251 911-223-344'), '+251911223344');
    assert.equal(normalizeEthiopianPhone('251711223344'), '+251711223344');
  });

  it('rejects invalid phone formats', () => {
    assert.equal(normalizeEthiopianPhone('0811223344'), null);
    assert.equal(normalizeEthiopianPhone('12345'), null);
    assert.equal(normalizeEthiopianPhone('+14155552671'), null);
  });
});

describe('Auth, Brevo OTP & RBAC Integration', () => {
  it('registers, verifies OTP, logs in, rotates refresh token, resets password, and enforces RBAC', async () => {
    const repo = new InMemoryAuthRepository();
    const otpProvider = new MockOtpProvider();
    const app = createApp({
      authRepo: repo,
      otpProvider,
      authRateLimitMax: 50,
    });

    // 1. Register Patient
    const regRes = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Abebe Kebede',
      phone: '0911223344',
      email: 'abebe@example.et',
      password: 'StrongPassword123!',
    });
    assert.equal(regRes.status, 201);
    assert.equal(regRes.body.phoneE164, '+251911223344');
    assert.equal(otpProvider.sent.length, 1);

    // 2. Reject duplicate phone or email with 409 Conflict
    const dupPhoneRes = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Another User',
      phone: '+251911223344',
      email: 'other@example.et',
      password: 'StrongPassword123!',
    });
    assert.equal(dupPhoneRes.status, 409);

    const dupEmailRes = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Another User',
      phone: '0711223344',
      email: 'abebe@example.et',
      password: 'StrongPassword123!',
    });
    assert.equal(dupEmailRes.status, 409);

    // 3. Block login before email OTP verification
    const unverifiedLogin = await request(app).post('/api/v1/auth/login').send({
      identifier: 'abebe@example.et',
      password: 'StrongPassword123!',
    });
    assert.equal(unverifiedLogin.status, 403);

    // 4. Verify OTP
    const sentOtp = otpProvider.sent[0].otpCode;
    const verifyRes = await request(app).post('/api/v1/auth/verify-otp').send({
      email: 'abebe@example.et',
      otpCode: sentOtp,
    });
    assert.equal(verifyRes.status, 200);
    assert.equal(verifyRes.body.verified, true);

    // 5. Login with email
    const loginRes = await request(app).post('/api/v1/auth/login').send({
      identifier: 'abebe@example.et',
      password: 'StrongPassword123!',
    });
    assert.equal(loginRes.status, 200);
    assert.ok(loginRes.body.accessToken);
    assert.ok(loginRes.body.refreshToken);

    // 6. Access protected /me and verify RBAC 403 on admin-only route
    const meRes = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${loginRes.body.accessToken}`);
    assert.equal(meRes.status, 200);
    assert.equal(meRes.body.user.role, 'PATIENT');

    const adminRes = await request(app)
      .get('/api/v1/auth/admin-ping')
      .set('Authorization', `Bearer ${loginRes.body.accessToken}`);
    assert.equal(adminRes.status, 403);

    // 7. Refresh token rotation
    const refreshRes = await request(app).post('/api/v1/auth/refresh').send({
      refreshToken: loginRes.body.refreshToken,
    });
    assert.equal(refreshRes.status, 200);
    assert.ok(refreshRes.body.refreshToken !== loginRes.body.refreshToken);

    // Reusing old refresh token fails
    const replayRes = await request(app).post('/api/v1/auth/refresh').send({
      refreshToken: loginRes.body.refreshToken,
    });
    assert.equal(replayRes.status, 401);

    // 8. Logout revokes current refresh token
    const logoutRes = await request(app)
      .post('/api/v1/auth/logout')
      .set('Authorization', `Bearer ${refreshRes.body.accessToken}`)
      .send({ refreshToken: refreshRes.body.refreshToken });
    assert.equal(logoutRes.status, 200);

    const postLogoutRefresh = await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: refreshRes.body.refreshToken });
    assert.equal(postLogoutRefresh.status, 401);

    // 9. Forgot & Reset Password via OTP
    const forgotRes = await request(app)
      .post('/api/v1/auth/forgot-password')
      .send({ email: 'abebe@example.et' });
    assert.equal(forgotRes.status, 200);
    assert.equal(otpProvider.sent.length, 2);

    const resetOtp = otpProvider.sent[1].otpCode;
    const resetRes = await request(app)
      .post('/api/v1/auth/reset-password')
      .send({
        email: 'abebe@example.et',
        otpCode: resetOtp,
        newPassword: 'NewStrongPassword456!',
      });
    assert.equal(resetRes.status, 200);

    const newLoginRes = await request(app).post('/api/v1/auth/login').send({
      identifier: 'abebe@example.et',
      password: 'NewStrongPassword456!',
    });
    assert.equal(newLoginRes.status, 200);
  });
});

describe('Applicant registration without phone', () => {
  it('registers with email only, verifies OTP, and logs in by email', async () => {
    const repo = new InMemoryAuthRepository();
    const otpProvider = new MockOtpProvider();
    const app = createApp({
      authRepo: repo,
      otpProvider,
      authRateLimitMax: 50,
    });

    const regRes = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Selam Applicant',
      email: 'applicant@example.et',
      password: 'StrongPassword123!',
    });
    assert.equal(regRes.status, 201);
    assert.equal(regRes.body.phoneE164, null);
    assert.equal(otpProvider.sent.length, 1);

    const verifyRes = await request(app).post('/api/v1/auth/verify-otp').send({
      email: 'applicant@example.et',
      otpCode: otpProvider.sent[0].otpCode,
    });
    assert.equal(verifyRes.status, 200);

    const loginRes = await request(app).post('/api/v1/auth/login').send({
      identifier: 'applicant@example.et',
      password: 'StrongPassword123!',
    });
    assert.equal(loginRes.status, 200);
    assert.equal(loginRes.body.user.phoneE164, null);
    assert.equal(loginRes.body.user.email, 'applicant@example.et');
  });

  it('still rejects an invalid phone when one is provided', async () => {
    const repo = new InMemoryAuthRepository();
    const otpProvider = new MockOtpProvider();
    const app = createApp({
      authRepo: repo,
      otpProvider,
      authRateLimitMax: 50,
    });

    const regRes = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Bad Phone',
      phone: '0811223344',
      email: 'badphone@example.et',
      password: 'StrongPassword123!',
    });
    assert.equal(regRes.status, 400);
  });

  it('persists the APPLIER role and returns it on login and /me', async () => {
    const repo = new InMemoryAuthRepository();
    const otpProvider = new MockOtpProvider();
    const app = createApp({
      authRepo: repo,
      otpProvider,
      authRateLimitMax: 50,
    });

    const regRes = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Selam Applier',
      email: 'applier@example.et',
      password: 'StrongPassword123!',
      role: 'APPLIER',
    });
    assert.equal(regRes.status, 201);
    assert.equal(regRes.body.role, 'APPLIER');
    assert.equal(repo.users[0].role, 'APPLIER');

    const verifyRes = await request(app).post('/api/v1/auth/verify-otp').send({
      email: 'applier@example.et',
      otpCode: otpProvider.sent[0].otpCode,
    });
    assert.equal(verifyRes.status, 200);

    const loginRes = await request(app).post('/api/v1/auth/login').send({
      identifier: 'applier@example.et',
      password: 'StrongPassword123!',
    });
    assert.equal(loginRes.status, 200);
    assert.equal(loginRes.body.user.role, 'APPLIER');

    const meRes = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${loginRes.body.accessToken}`);
    assert.equal(meRes.status, 200);
    assert.equal(meRes.body.user.role, 'APPLIER');
    assert.equal(meRes.body.user.email, 'applier@example.et');
  });

  it('rejects privileged self-registration roles', async () => {
    const repo = new InMemoryAuthRepository();
    const otpProvider = new MockOtpProvider();
    const app = createApp({
      authRepo: repo,
      otpProvider,
      authRateLimitMax: 50,
    });

    const regRes = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Wannabe Admin',
      email: 'wannabe@example.et',
      password: 'StrongPassword123!',
      role: 'SYSTEM_ADMIN',
    });
    assert.equal(regRes.status, 400);
    assert.equal(repo.users.length, 0);
  });
});
