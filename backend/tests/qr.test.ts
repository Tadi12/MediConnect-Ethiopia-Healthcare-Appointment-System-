import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { describe, it } from 'node:test';
import request from 'supertest';
import { createApp } from '../src/app';
import { AppointmentRecord } from '../src/repositories/appointment.repository';
import {
  CheckInMethod,
  CheckInRecord,
  QrRepository,
  QrVerificationRecord,
} from '../src/repositories/qr.repository';
import { signAccessToken } from '../src/utils/crypto';
import { QrPayload, signQrPayload } from '../src/utils/qr';

class InMemoryQrRepository implements QrRepository {
  public appointments = new Map<string, AppointmentRecord>();
  public qrs = new Map<string, QrVerificationRecord>();
  public checkIns: CheckInRecord[] = [];
  public audits: { action: string; entityId: string; metadata: Record<string, unknown> }[] = [];

  async findAppointmentWithQr(appointmentId: string) {
    const appt = this.appointments.get(appointmentId);
    if (!appt) return null;
    const qr =
      Array.from(this.qrs.values()).find((q) => q.appointmentId === appointmentId) ||
      null;
    return { appointment: appt, qr };
  }

  async createQrRecord(input: {
    appointmentId: string;
    tokenHash: string;
    signatureHmac: string;
    expiresAt: Date;
  }): Promise<QrVerificationRecord> {
    const rec: QrVerificationRecord = {
      qrId: crypto.randomUUID(),
      appointmentId: input.appointmentId,
      verifiedBy: null,
      tokenHash: input.tokenHash,
      signatureHmac: input.signatureHmac,
      status: 'ACTIVE',
      expiresAt: input.expiresAt,
      usedAt: null,
    };
    this.qrs.set(rec.qrId, rec);
    return rec;
  }

  async executeCheckInTx(input: {
    appointmentId: string;
    facilityId: string;
    staffId: string;
    method: CheckInMethod;
    qrId?: string;
  }): Promise<CheckInRecord> {
    if (input.qrId) {
      const qr = this.qrs.get(input.qrId);
      if (qr) {
        qr.status = 'USED';
        qr.verifiedBy = input.staffId;
        qr.usedAt = new Date();
      }
    }
    const appt = this.appointments.get(input.appointmentId)!;
    appt.status = 'Checked-In';
    const rec: CheckInRecord = {
      checkInId: crypto.randomUUID(),
      appointmentId: input.appointmentId,
      facilityId: input.facilityId,
      staffId: input.staffId,
      checkInMethod: input.method,
      checkedInAt: new Date(),
    };
    this.checkIns.push(rec);
    return rec;
  }

  async listDailyQueue(facilityId: string, dateYmd: string) {
    return Array.from(this.appointments.values()).filter(
      (a) =>
        a.facilityId === facilityId &&
        a.appointmentDate === dateYmd &&
        (a.status === 'Confirmed' || a.status === 'Checked-In')
    );
  }

  async logSecurityAudit(input: {
    actorUserId: string;
    action: string;
    entityId: string;
    metadata: Record<string, unknown>;
  }): Promise<void> {
    this.audits.push({
      action: input.action,
      entityId: input.entityId,
      metadata: input.metadata,
    });
  }
}

describe('QR Verification & Check-In API', () => {
  const facilityId = '11111111-1111-1111-1111-111111111111';
  const otherFacilityId = '99999999-9999-9999-9999-999999999999';
  const patientId = '22222222-2222-2222-2222-222222222222';
  const doctorId = '33333333-3333-3333-3333-333333333333';

  const staffToken = signAccessToken({
    sub: '44444444-4444-4444-4444-444444444444',
    role: 'CHECK_IN_STAFF',
    email: 'checkin@clinic.et',
  });
  const patientToken = signAccessToken({
    sub: patientId,
    role: 'PATIENT',
    email: 'patient@mediconnect.et',
  });
  const doctorToken = signAccessToken({
    sub: doctorId,
    role: 'DOCTOR',
    email: 'doctor@mediconnect.et',
  });
  const facilityAdminToken = signAccessToken({
    sub: '55555555-5555-5555-5555-555555555555',
    role: 'FACILITY_ADMIN',
    email: 'admin@mediconnect.et',
  });

  function seedConfirmedAppointment(repo: InMemoryQrRepository) {
    const appointmentId = crypto.randomUUID();
    const referenceCode = 'MC-ABCD1234';
    const exp = Math.floor(Date.now() / 1000) + 3600;
    const payload: QrPayload = {
      appointmentId,
      referenceCode,
      patientId,
      facilityId,
      exp,
    };
    const { hmac, tokenHash } = signQrPayload(payload);

    repo.appointments.set(appointmentId, {
      appointmentId,
      patientId,
      doctorId,
      facilityId,
      slotId: crypto.randomUUID(),
      referenceCode,
      idempotencyKey: crypto.randomUUID(),
      appointmentDate: '2026-12-07',
      startTime: '09:00',
      endTime: '09:30',
      visitType: 'INITIAL',
      reasonForVisit: null,
      rejectionReason: null,
      status: 'Confirmed',
      qrTokenHash: tokenHash,
      createdAt: new Date(),
    });

    repo.createQrRecord({
      appointmentId,
      tokenHash,
      signatureHmac: hmac,
      expiresAt: new Date(exp * 1000),
    });

    return { payload, hmac };
  }

  it('verifies valid QR, executes check-in, and rejects replay scans', async () => {
    const repo = new InMemoryQrRepository();
    const { payload, hmac } = seedConfirmedAppointment(repo);
    const app = createApp({ qrRepo: repo });

    // 1. Patient cannot verify QR (403)
    const forbidden = await request(app)
      .post('/api/v1/qr/verify')
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ ...payload, hmac });
    assert.equal(forbidden.status, 403);

    // 1b. Doctor and facility admin cannot verify, check in, or view the
    // check-in queue (403) — check-in belongs to check-in staff only.
    for (const token of [doctorToken, facilityAdminToken]) {
      const verifyForbidden = await request(app)
        .post('/api/v1/qr/verify')
        .set('Authorization', `Bearer ${token}`)
        .send({ ...payload, hmac, staffFacilityId: facilityId });
      assert.equal(verifyForbidden.status, 403);

      const checkInForbidden = await request(app)
        .post('/api/v1/check-ins')
        .set('Authorization', `Bearer ${token}`)
        .send({
          appointmentId: payload.appointmentId,
          method: 'QR_SCAN',
          staffFacilityId: facilityId,
        });
      assert.equal(checkInForbidden.status, 403);

      const queueForbidden = await request(app)
        .get(`/api/v1/check-ins/queue?facilityId=${facilityId}&date=2026-12-07`)
        .set('Authorization', `Bearer ${token}`);
      assert.equal(queueForbidden.status, 403);
    }
    assert.equal(
      repo.appointments.get(payload.appointmentId)?.status,
      'Confirmed'
    );

    // 2. Staff verifies valid QR -> 200
    const verifyRes = await request(app)
      .post('/api/v1/qr/verify')
      .set('Authorization', `Bearer ${staffToken}`)
      .send({ ...payload, hmac, staffFacilityId: facilityId });
    assert.equal(verifyRes.status, 200);
    assert.equal(verifyRes.body.valid, true);

    // 3. Staff checks in patient -> 201
    const checkInRes = await request(app)
      .post('/api/v1/check-ins')
      .set('Authorization', `Bearer ${staffToken}`)
      .send({
        appointmentId: payload.appointmentId,
        method: 'QR_SCAN',
        staffFacilityId: facilityId,
      });
    assert.equal(checkInRes.status, 201);
    assert.equal(
      repo.appointments.get(payload.appointmentId)?.status,
      'Checked-In'
    );

    // 4. Replay scan of used QR is rejected (400) & logged
    const replayRes = await request(app)
      .post('/api/v1/qr/verify')
      .set('Authorization', `Bearer ${staffToken}`)
      .send({ ...payload, hmac, staffFacilityId: facilityId });
    assert.equal(replayRes.status, 400);
    assert.ok(repo.audits.length >= 1);

    // 5. Daily queue includes checked-in appointment
    const queueRes = await request(app)
      .get(`/api/v1/check-ins/queue?facilityId=${facilityId}&date=2026-12-07`)
      .set('Authorization', `Bearer ${staffToken}`);
    assert.equal(queueRes.status, 200);
    assert.equal(queueRes.body.items.length, 1);
  });

  it('rejects tampered HMAC, wrong facility, and expired QR codes with audit logs', async () => {
    const repo = new InMemoryQrRepository();
    const { payload, hmac } = seedConfirmedAppointment(repo);
    const app = createApp({ qrRepo: repo });

    // Tampered HMAC
    const tamperedHmac = '0'.repeat(hmac.length);
    const tamperRes = await request(app)
      .post('/api/v1/qr/verify')
      .set('Authorization', `Bearer ${staffToken}`)
      .send({ ...payload, hmac: tamperedHmac });
    assert.equal(tamperRes.status, 400);
    assert.equal(tamperRes.body.code, 'QR_INVALID_SIGNATURE');

    // Wrong facility
    const wrongFacRes = await request(app)
      .post('/api/v1/qr/verify')
      .set('Authorization', `Bearer ${staffToken}`)
      .send({ ...payload, hmac, staffFacilityId: otherFacilityId });
    assert.equal(wrongFacRes.status, 403);
    assert.equal(wrongFacRes.body.code, 'QR_WRONG_FACILITY');

    // Expired QR
    const expiredPayload: QrPayload = {
      ...payload,
      exp: Math.floor(Date.now() / 1000) - 60,
    };
    const expiredSig = signQrPayload(expiredPayload).hmac;
    const expRes = await request(app)
      .post('/api/v1/qr/verify')
      .set('Authorization', `Bearer ${staffToken}`)
      .send({ ...expiredPayload, hmac: expiredSig });
    assert.equal(expRes.status, 400);
    assert.equal(expRes.body.code, 'QR_EXPIRED');

    assert.equal(repo.audits.length, 3);
  });
});
