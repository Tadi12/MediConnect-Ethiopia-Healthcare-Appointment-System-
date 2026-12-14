import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { describe, it } from 'node:test';
import request from 'supertest';
import { createApp } from '../src/app';
import {
  AuthRepository,
  CreatePatientInput,
  OtpRecord,
  RefreshTokenRecord,
  UserProfilePatch,
  UserProfileRecord,
  UserRecord,
} from '../src/repositories/auth.repository';
import { MockOtpProvider, OtpPurpose } from '../src/services/otp.service';
import { signAccessToken } from '../src/utils/crypto';

interface ProfileRow {
  fullName: string | null;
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

const emptyRow = (): ProfileRow => ({
  fullName: null,
  gender: null,
  dateOfBirth: null,
  address: null,
  emergencyContactName: null,
  emergencyContactPhone: null,
  jobTitle: null,
  specializationName: null,
  facilityName: null,
  facilityType: null,
  profilePictureUrl: null,
});

class InMemoryAuthRepository implements AuthRepository {
  private users: UserRecord[] = [];
  private otps: OtpRecord[] = [];
  private refreshTokens: RefreshTokenRecord[] = [];
  private profiles = new Map<string, ProfileRow>();

  seedUser(user: UserRecord, row: Partial<ProfileRow> = {}): UserRecord {
    this.users.push(user);
    this.profiles.set(user.userId, { ...emptyRow(), ...row });
    return user;
  }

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
    this.profiles.set(user.userId, {
      ...emptyRow(),
      fullName: input.fullName,
      gender: input.gender ?? null,
      dateOfBirth: input.dateOfBirth ?? null,
    });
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

  private compose(user: UserRecord): UserProfileRecord {
    const row = this.profiles.get(user.userId) ?? emptyRow();
    return {
      userId: user.userId,
      role: user.role,
      fullName: row.fullName,
      phoneE164: user.phoneE164,
      email: user.email,
      preferredLang: user.preferredLang,
      calendarPref: user.calendarPref,
      gender: row.gender,
      dateOfBirth: row.dateOfBirth,
      address: row.address,
      emergencyContactName: row.emergencyContactName,
      emergencyContactPhone: row.emergencyContactPhone,
      jobTitle: row.jobTitle,
      specializationName: row.specializationName,
      facilityName: row.facilityName,
      facilityType: row.facilityType,
      profilePictureUrl: row.profilePictureUrl,
    };
  }

  async getUserProfile(userId: string): Promise<UserProfileRecord | null> {
    const user = this.users.find((u) => u.userId === userId);
    return user ? this.compose(user) : null;
  }

  async updateUserProfile(
    userId: string,
    patch: UserProfilePatch
  ): Promise<UserProfileRecord | null> {
    const user = this.users.find((u) => u.userId === userId);
    if (!user) return null;
    if (patch.phoneE164 !== undefined) user.phoneE164 = patch.phoneE164;
    if (patch.email !== undefined) user.email = patch.email;
    if (patch.preferredLang !== undefined) {
      user.preferredLang = patch.preferredLang;
    }
    const row = this.profiles.get(userId) ?? emptyRow();
    if (patch.fullName !== undefined) row.fullName = patch.fullName;
    if (patch.gender !== undefined) row.gender = patch.gender;
    if (patch.dateOfBirth !== undefined) row.dateOfBirth = patch.dateOfBirth;
    if (patch.address !== undefined) row.address = patch.address;
    if (patch.emergencyContactName !== undefined) {
      row.emergencyContactName = patch.emergencyContactName;
    }
    if (patch.emergencyContactPhone !== undefined) {
      row.emergencyContactPhone = patch.emergencyContactPhone;
    }
    if (patch.jobTitle !== undefined) row.jobTitle = patch.jobTitle;
    if (patch.profilePictureUrl !== undefined) {
      row.profilePictureUrl = patch.profilePictureUrl;
    }
    this.profiles.set(userId, row);
    return this.compose(user);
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
    this.refreshTokens.push({ ...input, revokedAt: null });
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

function baseUser(
  overrides: Partial<UserRecord> & { userId: string }
): UserRecord {
  return {
    phoneE164: '+251911223344',
    email: 'user@example.et',
    passwordHash: 'hash',
    role: 'PATIENT',
    preferredLang: 'en',
    calendarPref: 'GC',
    isEmailVerified: true,
    isPhoneVerified: false,
    isActive: true,
    ...overrides,
  };
}

describe('User profile (role-specific edit profile)', () => {
  it('patient can read and update profile, with uniqueness and validation', async () => {
    const repo = new InMemoryAuthRepository();
    const otpProvider = new MockOtpProvider();
    const app = createApp({
      authRepo: repo,
      otpProvider,
      authRateLimitMax: 50,
    });

    const reg = await request(app).post('/api/v1/auth/register').send({
      fullName: 'Abebe Kebede',
      phone: '0911223344',
      email: 'abebe@example.et',
      password: 'StrongPassword123!',
    });
    assert.equal(reg.status, 201);
    await request(app)
      .post('/api/v1/auth/verify-otp')
      .send({ email: 'abebe@example.et', otpCode: otpProvider.sent[0].otpCode })
      .expect(200);
    const login = await request(app).post('/api/v1/auth/login').send({
      identifier: 'abebe@example.et',
      password: 'StrongPassword123!',
    });
    assert.equal(login.status, 200);
    const auth = { Authorization: `Bearer ${login.body.accessToken}` };

    const before = await request(app).get('/api/v1/auth/me/profile').set(auth);
    assert.equal(before.status, 200);
    assert.equal(before.body.role, 'PATIENT');
    assert.equal(before.body.fullName, 'Abebe Kebede');
    assert.equal(before.body.preferredLang, 'en');

    const patched = await request(app)
      .patch('/api/v1/auth/me/profile')
      .set(auth)
      .send({
        fullName: 'Abebe Tadesse',
        gender: 'Male',
        dateOfBirth: '1990-05-01',
        address: 'Addis Ababa, Lideta',
        emergencyContactName: 'Sara Kebede',
        emergencyContactPhone: '+251911000000',
        preferredLang: 'am',
        role: 'SYSTEM_ADMIN',
        isActive: false,
      });
    assert.equal(patched.status, 200);
    assert.equal(patched.body.fullName, 'Abebe Tadesse');
    assert.equal(patched.body.gender, 'Male');
    assert.equal(patched.body.dateOfBirth, '1990-05-01');
    assert.equal(patched.body.address, 'Addis Ababa, Lideta');
    assert.equal(patched.body.emergencyContactName, 'Sara Kebede');
    assert.equal(patched.body.emergencyContactPhone, '+251911000000');
    assert.equal(patched.body.preferredLang, 'am');
    assert.equal(patched.body.role, 'PATIENT');

    const after = await request(app).get('/api/v1/auth/me/profile').set(auth);
    assert.equal(after.body.fullName, 'Abebe Tadesse');
    assert.equal(after.body.preferredLang, 'am');

    // Invalid Ethiopian phone rejected by the service normalizer.
    const badPhone = await request(app)
      .patch('/api/v1/auth/me/profile')
      .set(auth)
      .send({ phone: '0811223344' });
    assert.equal(badPhone.status, 400);

    // Duplicate phone owned by another account conflicts.
    repo.seedUser(
      baseUser({
        userId: crypto.randomUUID(),
        phoneE164: '+251711000000',
        email: 'other@example.et',
      }),
      { fullName: 'Other User' }
    );
    const dup = await request(app)
      .patch('/api/v1/auth/me/profile')
      .set(auth)
      .send({ phone: '0711000000' });
    assert.equal(dup.status, 409);

    // Unauthenticated reads are rejected.
    const anon = await request(app).get('/api/v1/auth/me/profile');
    assert.equal(anon.status, 401);
  });

  it('facility admin and check-in staff update name and job title; affiliation is read-only context', async () => {
    const repo = new InMemoryAuthRepository();
    const app = createApp({ authRepo: repo, authRateLimitMax: 50 });

    const admin = repo.seedUser(
      baseUser({
        userId: crypto.randomUUID(),
        email: 'admin@example.et',
        role: 'FACILITY_ADMIN',
      }),
      {
        fullName: 'Hanna Girma',
        facilityName: 'Black Lion Specialized Hospital',
        facilityType: 'Public Referral Hospital',
      }
    );
    const adminToken = signAccessToken({
      sub: admin.userId,
      role: admin.role,
      email: admin.email,
    });
    const got = await request(app)
      .get('/api/v1/auth/me/profile')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(got.status, 200);
    assert.equal(got.body.facilityName, 'Black Lion Specialized Hospital');

    const patched = await request(app)
      .patch('/api/v1/auth/me/profile')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        fullName: 'Hanna Tesfaye',
        jobTitle: 'Hospital Administrator',
        facilityName: 'Other Facility',
      });
    assert.equal(patched.status, 200);
    assert.equal(patched.body.fullName, 'Hanna Tesfaye');
    assert.equal(patched.body.jobTitle, 'Hospital Administrator');
    assert.equal(patched.body.facilityName, 'Black Lion Specialized Hospital');

    const staff = repo.seedUser(
      baseUser({
        userId: crypto.randomUUID(),
        email: 'staff@example.et',
        phoneE164: '+251722000000',
        role: 'CHECK_IN_STAFF',
      }),
      { fullName: 'Meron Alemu', facilityName: 'Tikur Anbessa Clinic' }
    );
    const staffToken = signAccessToken({
      sub: staff.userId,
      role: staff.role,
      email: staff.email,
    });
    const staffPatched = await request(app)
      .patch('/api/v1/auth/me/profile')
      .set('Authorization', `Bearer ${staffToken}`)
      .send({ jobTitle: 'Reception Lead' });
    assert.equal(staffPatched.status, 200);
    assert.equal(staffPatched.body.jobTitle, 'Reception Lead');
    assert.equal(staffPatched.body.fullName, 'Meron Alemu');
  });

  it('system admin without a role row can set name and job title', async () => {
    const repo = new InMemoryAuthRepository();
    const app = createApp({ authRepo: repo, authRateLimitMax: 50 });
    const sys = repo.seedUser(
      baseUser({
        userId: crypto.randomUUID(),
        email: 'sys@example.et',
        role: 'SYSTEM_ADMIN',
      })
    );
    const token = signAccessToken({
      sub: sys.userId,
      role: sys.role,
      email: sys.email,
    });
    const before = await request(app)
      .get('/api/v1/auth/me/profile')
      .set('Authorization', `Bearer ${token}`);
    assert.equal(before.status, 200);
    assert.equal(before.body.fullName, null);

    const patched = await request(app)
      .patch('/api/v1/auth/me/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ fullName: 'Dawit Bekele', jobTitle: 'System Administrator' });
    assert.equal(patched.status, 200);
    assert.equal(patched.body.fullName, 'Dawit Bekele');
    assert.equal(patched.body.jobTitle, 'System Administrator');
  });

  it('doctor profile is read-only through the unified endpoint', async () => {
    const repo = new InMemoryAuthRepository();
    const app = createApp({ authRepo: repo, authRateLimitMax: 50 });
    const doc = repo.seedUser(
      baseUser({
        userId: crypto.randomUUID(),
        email: 'doc@example.et',
        role: 'DOCTOR',
      }),
      {
        fullName: 'Dr. Selamawit Tadesse',
        specializationName: 'Cardiology',
        facilityName: 'Black Lion Specialized Hospital',
      }
    );
    const token = signAccessToken({
      sub: doc.userId,
      role: doc.role,
      email: doc.email,
    });
    const got = await request(app)
      .get('/api/v1/auth/me/profile')
      .set('Authorization', `Bearer ${token}`);
    assert.equal(got.status, 200);
    assert.equal(got.body.fullName, 'Dr. Selamawit Tadesse');
    assert.equal(got.body.specializationName, 'Cardiology');

    const patched = await request(app)
      .patch('/api/v1/auth/me/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ fullName: 'Someone Else' });
    assert.equal(patched.status, 403);

    const avatar = await request(app)
      .post('/api/v1/auth/me/avatar')
      .set('Authorization', `Bearer ${token}`)
      .send({
        mimeType: 'image/png',
        dataBase64: Buffer.from('fake-png-bytes').toString('base64'),
      });
    assert.equal(avatar.status, 403);
  });

  it('patient avatar upload stores the photo and updates the profile', async () => {
    const repo = new InMemoryAuthRepository();
    const app = createApp({ authRepo: repo, authRateLimitMax: 50 });
    const patient = repo.seedUser(
      baseUser({ userId: crypto.randomUUID(), email: 'p@example.et' }),
      { fullName: 'Abebe Kebede' }
    );
    const token = signAccessToken({
      sub: patient.userId,
      role: patient.role,
      email: patient.email,
    });
    const res = await request(app)
      .post('/api/v1/auth/me/avatar')
      .set('Authorization', `Bearer ${token}`)
      .send({
        mimeType: 'image/png',
        dataBase64: Buffer.from('fake-png-bytes').toString('base64'),
      });
    assert.equal(res.status, 200);
    assert.ok(res.body.profilePictureUrl.includes('/uploads/avatars/'));
    assert.ok(res.body.profilePictureUrl.endsWith('.png'));

    const filename = path.basename(res.body.profilePictureUrl);
    const filePath = path.join(process.cwd(), 'uploads', 'avatars', filename);
    try {
      assert.ok(fs.existsSync(filePath));
    } finally {
      if (fs.existsSync(filePath)) fs.unlinkSync(filePath);
    }
  });
});
