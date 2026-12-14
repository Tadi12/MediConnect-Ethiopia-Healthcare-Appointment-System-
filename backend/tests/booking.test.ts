import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { describe, it } from 'node:test';
import request from 'supertest';
import { createApp } from '../src/app';
import {
  AppointmentRecord,
  AppointmentRepository,
  AppointmentStatus,
  BookAppointmentInput,
  ReviewRecord,
} from '../src/repositories/appointment.repository';
import {
  MockPushProvider,
  NotificationRepository,
} from '../src/services/notification.service';
import { signAccessToken } from '../src/utils/crypto';

interface InMemorySlot {
  slotId: string;
  doctorId: string;
  facilityId: string;
  approvalPolicy: 'MANUAL' | 'AUTO_CONFIRM';
  slotStartUtc: Date;
  slotEndUtc: Date;
  status: 'AVAILABLE' | 'RESERVED' | 'BOOKED';
}

class InMemoryAppointmentRepository implements AppointmentRepository {
  public slots = new Map<string, InMemorySlot>();
  public appointments: AppointmentRecord[] = [];
  public reviews: ReviewRecord[] = [];
  public cancelWindowHours = 2;

  async findById(appointmentId: string): Promise<AppointmentRecord | null> {
    return (
      this.appointments.find((a) => a.appointmentId === appointmentId) || null
    );
  }

  async findByIdempotencyKey(key: string): Promise<AppointmentRecord | null> {
    return this.appointments.find((a) => a.idempotencyKey === key) || null;
  }

  async findPatientIdByUserId(userId: string): Promise<string | null> {
    return userId;
  }

  async findDoctorUserIdByDoctorId(doctorId: string): Promise<string | null> {
    if (doctorId === '11111111-1111-1111-1111-111111111111') {
      return '44444444-4444-4444-4444-444444444444';
    }
    return null;
  }

  async listMyAppointments(input: {
    userId: string;
    role: 'PATIENT' | 'DOCTOR';
    status?: AppointmentStatus;
    page: number;
    limit: number;
  }) {
    let items = this.appointments.filter((a) =>
      input.role === 'PATIENT'
        ? a.patientId === input.userId
        : a.doctorId === input.userId
    );
    if (input.status) {
      items = items.filter((a) => a.status === input.status);
    }
    return { items, total: items.length };
  }

  async bookAtomically(
    input: BookAppointmentInput,
    resolveOutcome: (ctx: {
      approvalPolicy: 'MANUAL' | 'AUTO_CONFIRM';
      slotStartUtc: Date;
      slotEndUtc: Date;
    }) => {
      status: 'Pending' | 'Confirmed';
      slotStatus: 'RESERVED' | 'BOOKED';
      referenceCode: string;
      qrTokenHash: string | null;
    }
  ): Promise<{ appointment: AppointmentRecord; deduplicated: boolean }> {
    const existing = await this.findByIdempotencyKey(input.idempotencyKey);
    if (existing) {
      return { appointment: existing, deduplicated: true };
    }

    const slot = this.slots.get(input.slotId);
    if (!slot) {
      throw new Error('SLOT_NOT_FOUND');
    }
    if (slot.status !== 'AVAILABLE') {
      throw new Error('SLOT_UNAVAILABLE');
    }
    if (slot.slotStartUtc.getTime() <= Date.now()) {
      throw new Error('SLOT_IN_PAST');
    }

    const outcome = resolveOutcome({
      approvalPolicy: slot.approvalPolicy,
      slotStartUtc: slot.slotStartUtc,
      slotEndUtc: slot.slotEndUtc,
    });

    slot.status = outcome.slotStatus;

    const eatDate = new Date(slot.slotStartUtc.getTime() + 3 * 3600_000)
      .toISOString()
      .slice(0, 10);
    const startTime = new Date(slot.slotStartUtc.getTime() + 3 * 3600_000)
      .toISOString()
      .slice(11, 16);
    const endTime = new Date(slot.slotEndUtc.getTime() + 3 * 3600_000)
      .toISOString()
      .slice(11, 16);

    const appt: AppointmentRecord = {
      appointmentId: crypto.randomUUID(),
      patientId: input.patientId,
      doctorId: input.doctorId,
      facilityId: input.facilityId,
      slotId: input.slotId,
      referenceCode: outcome.referenceCode,
      idempotencyKey: input.idempotencyKey,
      appointmentDate: eatDate,
      startTime,
      endTime,
      visitType: input.visitType,
      reasonForVisit: input.reasonForVisit ?? null,
      rejectionReason: null,
      status: outcome.status,
      qrTokenHash: outcome.qrTokenHash,
      createdAt: new Date(),
    };
    this.appointments.push(appt);
    return { appointment: appt, deduplicated: false };
  }

  async updateStatus(input: {
    appointmentId: string;
    status: AppointmentStatus;
    rejectionReason?: string | null;
    releaseSlot?: boolean;
    qrTokenHash?: string | null;
  }): Promise<AppointmentRecord | null> {
    const appt = this.appointments.find(
      (a) => a.appointmentId === input.appointmentId
    );
    if (!appt) return null;
    appt.status = input.status;
    if (input.rejectionReason !== undefined) {
      appt.rejectionReason = input.rejectionReason;
    }
    if (input.qrTokenHash !== undefined) {
      appt.qrTokenHash = input.qrTokenHash;
    }
    const slot = this.slots.get(appt.slotId);
    if (slot) {
      if (input.releaseSlot) slot.status = 'AVAILABLE';
      else if (input.status === 'Confirmed') slot.status = 'BOOKED';
    }
    return appt;
  }

  async rescheduleAtomically(input: {
    appointmentId: string;
    newSlotId: string;
    newReferenceQrHash: string | null;
  }): Promise<AppointmentRecord> {
    const appt = this.appointments.find(
      (a) => a.appointmentId === input.appointmentId
    );
    if (!appt) throw new Error('APPOINTMENT_NOT_FOUND');
    const newSlot = this.slots.get(input.newSlotId);
    if (!newSlot || newSlot.status !== 'AVAILABLE') {
      throw new Error('SLOT_UNAVAILABLE');
    }
    const oldSlot = this.slots.get(appt.slotId);
    if (oldSlot) oldSlot.status = 'AVAILABLE';
    newSlot.status = 'BOOKED';
    appt.slotId = input.newSlotId;
    appt.qrTokenHash = input.newReferenceQrHash;
    return appt;
  }

  async expirePendingBefore(): Promise<number> {
    return 0;
  }

  async createReview(input: {
    appointmentId: string;
    patientId: string;
    facilityId: string;
    doctorId: string;
    rating: number;
    comment?: string;
  }): Promise<ReviewRecord> {
    const rev: ReviewRecord = {
      reviewId: crypto.randomUUID(),
      ...input,
      comment: input.comment ?? null,
      createdAt: new Date(),
    };
    this.reviews.push(rev);
    return rev;
  }

  async getFacilityCancelWindowHours(): Promise<number> {
    return this.cancelWindowHours;
  }
}

class FakeNotificationRepo implements NotificationRepository {
  async create() {
    return {
      notificationId: 'n1',
      recipientUserId: '',
      appointmentId: null,
      titleEn: '',
      titleAm: '',
      bodyEn: '',
      bodyAm: '',
      channel: 'FCM',
      createdAt: new Date(),
    };
  }
  async updateDelivery() {}
  async listByUser() {
    return [];
  }
  async markRead() {
    return true;
  }
}

describe('Concurrency-Safe Appointment Booking & Lifecycle', () => {
  const doctorId = '11111111-1111-1111-1111-111111111111';
  const facilityId = '22222222-2222-2222-2222-222222222222';
  const patientToken = signAccessToken({
    sub: '33333333-3333-3333-3333-333333333333',
    role: 'PATIENT',
    email: 'patient@mediconnect.et',
  });
  const doctorToken = signAccessToken({
    sub: '44444444-4444-4444-4444-444444444444',
    role: 'DOCTOR',
    email: 'doctor@mediconnect.et',
  });

  it('prevents double booking under 20 simultaneous requests targeting the same slot', async () => {
    const repo = new InMemoryAppointmentRepository();
    const slotId = '55555555-5555-5555-5555-555555555555';
    const futureStart = new Date(Date.now() + 24 * 3600_000);
    const futureEnd = new Date(futureStart.getTime() + 30 * 60_000);

    repo.slots.set(slotId, {
      slotId,
      doctorId,
      facilityId,
      approvalPolicy: 'AUTO_CONFIRM',
      slotStartUtc: futureStart,
      slotEndUtc: futureEnd,
      status: 'AVAILABLE',
    });

    const app = createApp({ appointmentRepo: repo });

    const requests = Array.from({ length: 20 }, () =>
      request(app)
        .post('/api/v1/appointments')
        .set('Authorization', `Bearer ${patientToken}`)
        .send({
          doctorId,
          facilityId,
          slotId,
          idempotencyKey: crypto.randomUUID(),
          visitType: 'INITIAL',
        })
    );

    const responses = await Promise.all(requests);
    const created = responses.filter((r) => r.status === 201);
    const conflicts = responses.filter((r) => r.status === 409);

    assert.equal(created.length, 1);
    assert.equal(conflicts.length, 19);
    assert.equal(repo.appointments.length, 1);
    assert.equal(created[0].body.status, 'Pending');
    assert.equal(created[0].body.qrTokenHash, null);
  });

  it('deduplicates retries with the same idempotencyKey and supports full lifecycle + review', async () => {
    const repo = new InMemoryAppointmentRepository();
    const slotA = '66666666-6666-6666-6666-666666666666';
    const slotB = '77777777-7777-7777-7777-777777777777';
    const futureStart = new Date(Date.now() + 48 * 3600_000);
    const futureEnd = new Date(futureStart.getTime() + 30 * 60_000);

    repo.slots.set(slotA, {
      slotId: slotA,
      doctorId,
      facilityId,
      approvalPolicy: 'MANUAL',
      slotStartUtc: futureStart,
      slotEndUtc: futureEnd,
      status: 'AVAILABLE',
    });
    repo.slots.set(slotB, {
      slotId: slotB,
      doctorId,
      facilityId,
      approvalPolicy: 'MANUAL',
      slotStartUtc: new Date(futureStart.getTime() + 3600_000),
      slotEndUtc: new Date(futureEnd.getTime() + 3600_000),
      status: 'AVAILABLE',
    });

    const app = createApp({ appointmentRepo: repo });
    const idempotencyKey = crypto.randomUUID();

    // 1. Initial booking (Manual -> Pending)
    const first = await request(app)
      .post('/api/v1/appointments')
      .set('Authorization', `Bearer ${patientToken}`)
      .send({
        doctorId,
        facilityId,
        slotId: slotA,
        idempotencyKey,
        visitType: 'INITIAL',
        reasonForVisit: 'Checkup',
      });
    assert.equal(first.status, 201);
    assert.equal(first.body.status, 'Pending');

    // 2. Retry with same idempotencyKey returns 200 without duplicate
    const retry = await request(app)
      .post('/api/v1/appointments')
      .set('Authorization', `Bearer ${patientToken}`)
      .send({
        doctorId,
        facilityId,
        slotId: slotA,
        idempotencyKey,
        visitType: 'INITIAL',
      });
    assert.equal(retry.status, 200);
    assert.equal(retry.body.appointmentId, first.body.appointmentId);

    // 3. Doctor approves -> Confirmed with QR token hash
    const approveRes = await request(app)
      .patch(`/api/v1/appointments/${first.body.appointmentId}/status`)
      .set('Authorization', `Bearer ${doctorToken}`)
      .send({ status: 'Confirmed' });
    assert.equal(approveRes.status, 200);
    assert.equal(approveRes.body.status, 'Confirmed');
    assert.ok(approveRes.body.qrTokenHash);

    // 4. Reschedule to slotB
    const reschedRes = await request(app)
      .patch(`/api/v1/appointments/${first.body.appointmentId}/reschedule`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotB });
    assert.equal(reschedRes.status, 200);
    assert.equal(reschedRes.body.slotId, slotB);
    assert.equal(repo.slots.get(slotA)?.status, 'AVAILABLE');
    assert.equal(repo.slots.get(slotB)?.status, 'BOOKED');

    // 5. Cancel within notice window releases slotB
    const cancelRes = await request(app)
      .patch(`/api/v1/appointments/${first.body.appointmentId}/cancel`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(cancelRes.status, 200);
    assert.equal(cancelRes.body.status, 'Cancelled');
    assert.equal(repo.slots.get(slotB)?.status, 'AVAILABLE');

    // 6. Review on non-Completed appointment is rejected (400)
    const badReview = await request(app)
      .post(`/api/v1/appointments/${first.body.appointmentId}/reviews`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ rating: 5, comment: 'Great' });
    assert.equal(badReview.status, 400);
  });

  it('rejects reschedule inside the cancel window', async () => {
    const repo = new InMemoryAppointmentRepository();
    repo.cancelWindowHours = 2;
    const slotSoon = '88888888-8888-8888-8888-888888888888';
    const soonStart = new Date(Date.now() + 60 * 60_000);
    const soonEnd = new Date(soonStart.getTime() + 30 * 60_000);

    repo.slots.set(slotSoon, {
      slotId: slotSoon,
      doctorId,
      facilityId,
      approvalPolicy: 'MANUAL',
      slotStartUtc: soonStart,
      slotEndUtc: soonEnd,
      status: 'AVAILABLE',
    });

    const app = createApp({ appointmentRepo: repo });

    const booked = await request(app)
      .post('/api/v1/appointments')
      .set('Authorization', `Bearer ${patientToken}`)
      .send({
        doctorId,
        facilityId,
        slotId: slotSoon,
        idempotencyKey: crypto.randomUUID(),
        visitType: 'INITIAL',
        reasonForVisit: 'Checkup',
      });
    assert.equal(booked.status, 201);

    await request(app)
      .patch(`/api/v1/appointments/${booked.body.appointmentId}/status`)
      .set('Authorization', `Bearer ${doctorToken}`)
      .send({ status: 'Confirmed' });

    const resched = await request(app)
      .patch(`/api/v1/appointments/${booked.body.appointmentId}/reschedule`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotSoon });
    assert.equal(resched.status, 400);
    assert.equal(resched.body.code, 'RESCHEDULE_WINDOW_PASSED');
  });

  it('notifies the doctor when a patient reschedules', async () => {
    const pushProvider = new MockPushProvider();
    const repo = new InMemoryAppointmentRepository();
    const slotA = '99999999-9999-9999-9999-999999999999';
    const slotB = '99999999-9999-9999-9999-999999999998';
    const futureStart = new Date(Date.now() + 48 * 3600_000);
    const futureEnd = new Date(futureStart.getTime() + 30 * 60_000);

    repo.slots.set(slotA, {
      slotId: slotA,
      doctorId,
      facilityId,
      approvalPolicy: 'MANUAL',
      slotStartUtc: futureStart,
      slotEndUtc: futureEnd,
      status: 'AVAILABLE',
    });
    repo.slots.set(slotB, {
      slotId: slotB,
      doctorId,
      facilityId,
      approvalPolicy: 'MANUAL',
      slotStartUtc: new Date(futureStart.getTime() + 3600_000),
      slotEndUtc: new Date(futureEnd.getTime() + 3600_000),
      status: 'AVAILABLE',
    });

    const app = createApp({
      appointmentRepo: repo,
      pushProvider,
      notificationRepo: new FakeNotificationRepo(),
    });

    const booked = await request(app)
      .post('/api/v1/appointments')
      .set('Authorization', `Bearer ${patientToken}`)
      .send({
        doctorId,
        facilityId,
        slotId: slotA,
        idempotencyKey: crypto.randomUUID(),
        visitType: 'INITIAL',
        reasonForVisit: 'Checkup',
      });
    assert.equal(booked.status, 201);

    await request(app)
      .patch(`/api/v1/appointments/${booked.body.appointmentId}/status`)
      .set('Authorization', `Bearer ${doctorToken}`)
      .send({ status: 'Confirmed' });

    const resched = await request(app)
      .patch(`/api/v1/appointments/${booked.body.appointmentId}/reschedule`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotB });
    assert.equal(resched.status, 200);

    const doctorNotifies = pushProvider.sent.filter(
      (n) => n.userId === '44444444-4444-4444-4444-444444444444'
    );
    assert.ok(
      doctorNotifies.some((n) => n.title === 'Appointment rescheduled'),
      `Expected doctor reschedule notification, got: ${JSON.stringify(pushProvider.sent)}`
    );
  });
});
