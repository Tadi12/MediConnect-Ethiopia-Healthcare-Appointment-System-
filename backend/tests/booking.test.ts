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
  PendingRescheduleRequest,
  ReviewRecord,
} from '../src/repositories/appointment.repository';
import {
  MockPushProvider,
  NotificationRepository,
} from '../src/services/notification.service';
import {
  createPaymentGateways,
  PaymentRecord,
  PaymentRepository,
} from '../src/services/payment.service';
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
  public rescheduleRequests: PendingRescheduleRequest[] = [];
  public cancelWindowHours = 2;
  public noShowPolicy: { threshold: number | null; windowHours: number | null } =
    { threshold: null, windowHours: null };
  public missedSlotStarts: Date[] = [];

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

  async findPatientUserIdByPatientId(patientId: string): Promise<string | null> {
    return patientId;
  }

  async getDoctorNotificationPreferences(userId: string): Promise<{
    appointmentRequests: boolean;
    patientCheckinAlerts: boolean;
  }> {
    return { appointmentRequests: true, patientCheckinAlerts: true };
  }

  async createRescheduleRequest(input: {
    appointmentId: string;
    oldSlotId: string;
    newSlotId: string;
  }): Promise<PendingRescheduleRequest> {
    const existing = this.rescheduleRequests.find(
      (r) => r.appointmentId === input.appointmentId && r.status === 'Pending'
    );
    if (existing) {
      const err: any = new Error('duplicate reschedule request');
      err.code = '23505';
      throw err;
    }
    const request: PendingRescheduleRequest = {
      requestId: crypto.randomUUID(),
      appointmentId: input.appointmentId,
      referenceCode: '',
      patientId: '',
      patientName: null,
      patientPhone: null,
      oldSlotId: input.oldSlotId,
      oldSlotStartUtc: new Date(),
      oldSlotEndUtc: new Date(),
      newSlotId: input.newSlotId,
      newSlotStartUtc: new Date(),
      newSlotEndUtc: new Date(),
      requestedAt: new Date(),
      status: 'Pending',
      respondedAt: null,
      rejectionReason: null,
    };
    this.rescheduleRequests.push(request);
    return request;
  }

  async getRescheduleRequest(requestId: string): Promise<PendingRescheduleRequest | null> {
    return (
      this.rescheduleRequests.find((r) => r.requestId === requestId) || null
    );
  }

  async listPendingRescheduleRequestsForDoctor(doctorUserId: string): Promise<PendingRescheduleRequest[]> {
    return this.rescheduleRequests.filter((r) => r.status === 'Pending');
  }

  async approveRescheduleRequest(requestId: string, actorUserId: string): Promise<PendingRescheduleRequest> {
    const request = await this.getRescheduleRequest(requestId);
    if (!request) throw new Error('RESCHEDULE_REQUEST_NOT_FOUND');
    if (request.status !== 'Pending') throw new Error('RESCHEDULE_REQUEST_ALREADY_RESPONDED');
    request.status = 'Approved';
    request.respondedAt = new Date();
    return request;
  }

  async rejectRescheduleRequest(requestId: string, actorUserId: string, rejectionReason: string | null): Promise<PendingRescheduleRequest> {
    const request = await this.getRescheduleRequest(requestId);
    if (!request) throw new Error('RESCHEDULE_REQUEST_NOT_FOUND');
    if (request.status !== 'Pending') throw new Error('RESCHEDULE_REQUEST_ALREADY_RESPONDED');
    request.status = 'Rejected';
    request.rejectionReason = rejectionReason;
    request.respondedAt = new Date();
    return request;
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

  async getFacilityNoShowPolicy() {
    return this.noShowPolicy;
  }

  async findNoShowCooldownUntil(input: {
    patientId: string;
    facilityId: string;
    windowHours: number;
    threshold: number;
  }): Promise<Date | null> {
    const now = Date.now();
    const relevant = this.missedSlotStarts
      .filter((d) => d.getTime() >= now - input.windowHours * 3600_000)
      .sort((a, b) => b.getTime() - a.getTime());
    if (relevant.length < input.threshold) return null;
    return new Date(
      relevant[input.threshold - 1].getTime() + input.windowHours * 3600_000
    );
  }
}

class FakePaymentRepository implements PaymentRepository {
  public payments: PaymentRecord[] = [];
  public requirement = { depositRequired: true, amountEtb: 500 };

  async getDepositRequirement() {
    return this.requirement;
  }

  async createPayment(input: {
    appointmentId: string;
    userId: string;
    facilityId: string;
    provider: PaymentRecord['provider'];
    amountEtb: number;
  }): Promise<PaymentRecord> {
    const now = new Date();
    const record: PaymentRecord = {
      paymentId: crypto.randomUUID(),
      appointmentId: input.appointmentId,
      userId: input.userId,
      facilityId: input.facilityId,
      provider: input.provider,
      amountEtb: input.amountEtb,
      status: 'CREATED',
      providerRef: null,
      checkoutUrl: null,
      paidAt: null,
      createdAt: now,
      updatedAt: now,
    };
    this.payments.push(record);
    return record;
  }

  async updatePayment(
    paymentId: string,
    patch: Partial<PaymentRecord>
  ): Promise<PaymentRecord | null> {
    const record = this.payments.find((p) => p.paymentId === paymentId);
    if (!record) return null;
    Object.assign(record, patch, { updatedAt: new Date() });
    return record;
  }

  async findLatestByAppointment(
    appointmentId: string
  ): Promise<PaymentRecord | null> {
    return (
      [...this.payments]
        .reverse()
        .find((p) => p.appointmentId === appointmentId) ?? null
    );
  }

  async findByProviderRef(
    provider: PaymentRecord['provider'],
    providerRef: string
  ): Promise<PaymentRecord | null> {
    return (
      this.payments.find(
        (p) => p.provider === provider && p.providerRef === providerRef
      ) ?? null
    );
  }

  async hasSucceededPayment(appointmentId: string): Promise<boolean> {
    return this.payments.some(
      (p) => p.appointmentId === appointmentId && p.status === 'SUCCEEDED'
    );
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

    // 4. Patient requests reschedule to slotB; doctor approves -> slot swapped
    const requestRes = await request(app)
      .post(`/api/v1/appointments/${first.body.appointmentId}/reschedule-request`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotB });
    assert.equal(requestRes.status, 201);

    const rescheduleRequestId = repo.rescheduleRequests[0].requestId;
    const approveRescheduleRes = await request(app)
      .patch(`/api/v1/appointments/reschedule-requests/${rescheduleRequestId}`)
      .set('Authorization', `Bearer ${doctorToken}`)
      .send({ status: 'Approved' });
    assert.equal(approveRescheduleRes.status, 200);

    assert.equal(repo.slots.get(slotA)?.status, 'AVAILABLE');
    assert.equal(repo.slots.get(slotB)?.status, 'BOOKED');
    const updatedAppt = repo.appointments.find((a) => a.appointmentId === first.body.appointmentId);
    assert.equal(updatedAppt.slotId, slotB);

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
      .post(`/api/v1/appointments/${booked.body.appointmentId}/reschedule-request`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotSoon });
    assert.equal(resched.status, 400);
    assert.equal(resched.body.code, 'RESCHEDULE_WINDOW_PASSED');
  });

  describe('no-show booking cooldown (OQ-03)', () => {
    const DAY_MS = 24 * 3600_000;

    function seedAvailableSlot(repo: InMemoryAppointmentRepository, slotId: string) {
      const start = new Date(Date.now() + 48 * 3600_000);
      repo.slots.set(slotId, {
        slotId,
        doctorId,
        facilityId,
        approvalPolicy: 'MANUAL',
        slotStartUtc: start,
        slotEndUtc: new Date(start.getTime() + 30 * 60_000),
        status: 'AVAILABLE',
      });
    }

    async function book(app: ReturnType<typeof createApp>, slotId: string) {
      return request(app)
        .post('/api/v1/appointments')
        .set('Authorization', `Bearer ${patientToken}`)
        .send({
          doctorId,
          facilityId,
          slotId,
          idempotencyKey: crypto.randomUUID(),
          visitType: 'INITIAL',
          reasonForVisit: 'Checkup',
        });
    }

    it('blocks booking with 403 NO_SHOW_COOLDOWN once the threshold is met', async () => {
      const repo = new InMemoryAppointmentRepository();
      repo.noShowPolicy = { threshold: 2, windowHours: 720 };
      repo.missedSlotStarts = [
        new Date(Date.now() - 10 * DAY_MS),
        new Date(Date.now() - 1 * DAY_MS),
      ];
      const slotId = '77777777-7777-7777-7777-777777777771';
      seedAvailableSlot(repo, slotId);
      const app = createApp({ appointmentRepo: repo });

      const res = await book(app, slotId);

      assert.equal(res.status, 403);
      assert.equal(res.body.code, 'NO_SHOW_COOLDOWN');
      assert.match(res.body.error, /temporarily restricted/);
      assert.match(res.body.error, /book again after \d{4}-\d{2}-\d{2}T/);
      assert.equal(repo.appointments.length, 0);
      assert.equal(repo.slots.get(slotId)?.status, 'AVAILABLE');
    });

    it('allows booking below the threshold', async () => {
      const repo = new InMemoryAppointmentRepository();
      repo.noShowPolicy = { threshold: 3, windowHours: 720 };
      repo.missedSlotStarts = [
        new Date(Date.now() - 10 * DAY_MS),
        new Date(Date.now() - 1 * DAY_MS),
      ];
      const slotId = '77777777-7777-7777-7777-777777777772';
      seedAvailableSlot(repo, slotId);
      const app = createApp({ appointmentRepo: repo });

      const res = await book(app, slotId);
      assert.equal(res.status, 201);
    });

    it('stays informational (no block) when the facility has no threshold', async () => {
      const repo = new InMemoryAppointmentRepository();
      repo.noShowPolicy = { threshold: null, windowHours: null };
      repo.missedSlotStarts = Array.from(
        { length: 9 },
        (_, i) => new Date(Date.now() - (i + 1) * DAY_MS)
      );
      const slotId = '77777777-7777-7777-7777-777777777773';
      seedAvailableSlot(repo, slotId);
      const app = createApp({ appointmentRepo: repo });

      const res = await book(app, slotId);
      assert.equal(res.status, 201);
    });

    it('allows booking again once misses fall outside the window', async () => {
      const repo = new InMemoryAppointmentRepository();
      repo.noShowPolicy = { threshold: 2, windowHours: 720 };
      repo.missedSlotStarts = [
        new Date(Date.now() - 40 * DAY_MS),
        new Date(Date.now() - 35 * DAY_MS),
      ];
      const slotId = '77777777-7777-7777-7777-777777777774';
      seedAvailableSlot(repo, slotId);
      const app = createApp({ appointmentRepo: repo });

      const res = await book(app, slotId);
      assert.equal(res.status, 201);
    });
  });

  it('patient creates a pending reschedule request and the doctor is notified', async () => {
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
      doctorRepo: repo as any,
      notificationRepo: {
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
        },
        async updateDelivery() {},
        async listByUser() {
          return [];
        },
        async markRead() {
          return true;
        },
      },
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

    const requestRes = await request(app)
      .post(
        `/api/v1/appointments/${booked.body.appointmentId}/reschedule-request`
      )
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotB });
    assert.equal(requestRes.status, 201);
    assert.equal(requestRes.body.status, 'Pending');
    assert.equal(requestRes.body.newSlotId, slotB);
    assert.equal(repo.rescheduleRequests.length, 1);

    const doctorNotifies = pushProvider.sent.filter(
      (n) => n.userId === '44444444-4444-4444-4444-444444444444'
    );
    assert.ok(
      doctorNotifies.some((n) => n.title === 'Reschedule request received'),
      `Expected doctor reschedule-request notification, got: ${JSON.stringify(pushProvider.sent)}`
    );
  });

  it('doctor approves a reschedule request and swaps the slot', async () => {
    const pushProvider = new MockPushProvider();
    const repo = new InMemoryAppointmentRepository();
    const slotA = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
    const slotB = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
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
      notificationRepo: {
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
        },
        async updateDelivery() {},
        async listByUser() {
          return [];
        },
        async markRead() {
          return true;
        },
      },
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
    const appointmentId = booked.body.appointmentId;

    await request(app)
      .patch(`/api/v1/appointments/${appointmentId}/status`)
      .set('Authorization', `Bearer ${doctorToken}`)
      .send({ status: 'Confirmed' });

    const requestRes = await request(app)
      .post(`/api/v1/appointments/${appointmentId}/reschedule-request`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotB });
    assert.equal(requestRes.status, 201);
    const requestId = requestRes.body.requestId;

    const approveRes = await request(app)
      .patch(`/api/v1/appointments/reschedule-requests/${requestId}`)
      .set('Authorization', `Bearer ${doctorToken}`)
      .send({ status: 'Approved' });
    assert.equal(approveRes.status, 200);

    const updatedAppt = repo.appointments.find((a) => a.appointmentId === appointmentId);
    assert.ok(updatedAppt);
    assert.equal(updatedAppt.slotId, slotB);
    assert.equal(updatedAppt.status, 'Confirmed');
    assert.equal(repo.slots.get(slotA)?.status, 'AVAILABLE');
    assert.equal(repo.slots.get(slotB)?.status, 'BOOKED');

    const requestAfter = repo.rescheduleRequests.find((r) => r.requestId === requestId);
    assert.equal(requestAfter.status, 'Approved');

    const patientNotifies = pushProvider.sent.filter(
      (n) => n.userId === '33333333-3333-3333-3333-333333333333'
    );
    assert.ok(
      patientNotifies.some((n) => n.title === 'Reschedule approved'),
      `Expected patient approval notification, got: ${JSON.stringify(pushProvider.sent)}`
    );
  });

  it('doctor rejects a reschedule request with a reason', async () => {
    const pushProvider = new MockPushProvider();
    const repo = new InMemoryAppointmentRepository();
    const slotA = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
    const slotB = 'dddddddd-dddd-dddd-dddd-dddddddddddd';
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
      notificationRepo: {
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
        },
        async updateDelivery() {},
        async listByUser() {
          return [];
        },
        async markRead() {
          return true;
        },
      },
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
    const appointmentId = booked.body.appointmentId;

    await request(app)
      .patch(`/api/v1/appointments/${appointmentId}/status`)
      .set('Authorization', `Bearer ${doctorToken}`)
      .send({ status: 'Confirmed' });

    const rescheduleReq = await request(app)
      .post(`/api/v1/appointments/${appointmentId}/reschedule-request`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotB });
    assert.equal(rescheduleReq.status, 201, JSON.stringify(rescheduleReq.body));
    const requestId = repo.rescheduleRequests[0].requestId;

    const rejectRes = await request(app)
      .patch(`/api/v1/appointments/reschedule-requests/${requestId}`)
      .set('Authorization', `Bearer ${doctorToken}`)
      .send({ status: 'Rejected', rejectionReason: 'Slot too close to another visit' });
    assert.equal(rejectRes.status, 200);

    const requestAfter = repo.rescheduleRequests.find((r) => r.requestId === requestId);
    assert.equal(requestAfter.status, 'Rejected');
    assert.equal(requestAfter.rejectionReason, 'Slot too close to another visit');

    // Appointment unchanged (still on slotA)
    const updatedAppt = repo.appointments.find((a) => a.appointmentId === appointmentId);
    assert.equal(updatedAppt.slotId, slotA);

    const patientNotifies = pushProvider.sent.filter(
      (n) => n.userId === '33333333-3333-3333-3333-333333333333'
    );
    assert.ok(
      patientNotifies.some((n) => n.title === 'Reschedule declined'),
      `Expected patient decline notification, got: ${JSON.stringify(pushProvider.sent)}`
    );
  });

  it('rejects a duplicate pending reschedule request', async () => {
    const repo = new InMemoryAppointmentRepository();
    const slotA = 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee';
    const slotB = 'ffffffff-ffff-ffff-ffff-ffffffffffff';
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
    const appointmentId = booked.body.appointmentId;

    await request(app)
      .patch(`/api/v1/appointments/${appointmentId}/status`)
      .set('Authorization', `Bearer ${doctorToken}`)
      .send({ status: 'Confirmed' });

    const first = await request(app)
      .post(`/api/v1/appointments/${appointmentId}/reschedule-request`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotB });
    assert.equal(first.status, 201);

    const second = await request(app)
      .post(`/api/v1/appointments/${appointmentId}/reschedule-request`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotB });
    assert.equal(second.status, 409);
    assert.equal(second.body.code, 'RESCHEDULE_REQUEST_EXISTS');
  });

  describe('consultation deposit payments', () => {
    const otherPatientToken = signAccessToken({
      sub: '99999999-9999-9999-9999-999999999999',
      role: 'PATIENT',
      email: 'other@mediconnect.et',
    });

    function setup(slotId: string) {
      const repo = new InMemoryAppointmentRepository();
      const paymentRepo = new FakePaymentRepository();
      const start = new Date(Date.now() + 72 * 3600_000);
      repo.slots.set(slotId, {
        slotId,
        doctorId,
        facilityId,
        approvalPolicy: 'MANUAL',
        slotStartUtc: start,
        slotEndUtc: new Date(start.getTime() + 30 * 60_000),
        status: 'AVAILABLE',
      });
      const app = createApp({
        appointmentRepo: repo,
        paymentRepo,
        paymentGateways: createPaymentGateways({
          telebirrBaseUrl: '',
          telebirrAppId: '',
          telebirrSecret: '',
          cbeBirrBaseUrl: '',
          cbeBirrAppId: '',
          cbeBirrSecret: '',
        }),
      });
      return { repo, paymentRepo, app };
    }

    async function book(app: ReturnType<typeof createApp>, slotId: string) {
      return request(app)
        .post('/api/v1/appointments')
        .set('Authorization', `Bearer ${patientToken}`)
        .send({
          doctorId,
          facilityId,
          slotId,
          idempotencyKey: crypto.randomUUID(),
          visitType: 'INITIAL',
          reasonForVisit: 'Checkup',
        });
    }

    it('returns deposit info on booking and blocks confirmation until paid', async () => {
      const slotId = '12121212-1212-1212-1212-121212121212';
      const { app } = setup(slotId);

      const booked = await book(app, slotId);
      assert.equal(booked.status, 201);
      assert.equal(booked.body.depositRequired, true);
      assert.equal(booked.body.depositAmountEtb, 500);
      assert.equal(booked.body.depositPaid, false);
      const appointmentId = booked.body.appointmentId;

      const blocked = await request(app)
        .patch(`/api/v1/appointments/${appointmentId}/status`)
        .set('Authorization', `Bearer ${doctorToken}`)
        .send({ status: 'Confirmed' });
      assert.equal(blocked.status, 409);
      assert.equal(blocked.body.code, 'PAYMENT_REQUIRED');

      const initiated = await request(app)
        .post(`/api/v1/appointments/${appointmentId}/payments`)
        .set('Authorization', `Bearer ${patientToken}`)
        .send({ provider: 'TELEBIRR' });
      assert.equal(initiated.status, 201);
      assert.equal(initiated.body.status, 'PENDING');
      assert.equal(initiated.body.amountEtb, 500);
      assert.ok(initiated.body.providerRef);
      assert.match(initiated.body.checkoutUrl, /mock-pay/);

      const callback = await request(app)
        .post('/api/v1/payments/webhooks/mock')
        .send({
          providerRef: initiated.body.providerRef,
          status: 'SUCCEEDED',
        });
      assert.equal(callback.status, 200);
      assert.equal(callback.body.status, 'SUCCEEDED');
      assert.ok(callback.body.paidAt);

      const confirmed = await request(app)
        .patch(`/api/v1/appointments/${appointmentId}/status`)
        .set('Authorization', `Bearer ${doctorToken}`)
        .send({ status: 'Confirmed' });
      assert.equal(confirmed.status, 200);
      assert.equal(confirmed.body.status, 'Confirmed');

      const status = await request(app)
        .get(`/api/v1/appointments/${appointmentId}/payment`)
        .set('Authorization', `Bearer ${patientToken}`);
      assert.equal(status.status, 200);
      assert.equal(status.body.status, 'SUCCEEDED');
    });

    it('treats a repeated succeeded webhook as idempotent', async () => {
      const slotId = '34343434-3434-3434-3434-343434343434';
      const { app, paymentRepo } = setup(slotId);
      const booked = await book(app, slotId);
      const appointmentId = booked.body.appointmentId;

      const initiated = await request(app)
        .post(`/api/v1/appointments/${appointmentId}/payments`)
        .set('Authorization', `Bearer ${patientToken}`)
        .send({ provider: 'CBE_BIRR' });
      assert.equal(initiated.status, 201);

      const payload = {
        providerRef: initiated.body.providerRef,
        status: 'SUCCEEDED',
      };
      const first = await request(app)
        .post('/api/v1/payments/webhooks/mock')
        .send(payload);
      assert.equal(first.status, 200);
      const second = await request(app)
        .post('/api/v1/payments/webhooks/mock')
        .send(payload);
      assert.equal(second.status, 200);
      assert.equal(second.body.status, 'SUCCEEDED');
      assert.equal(paymentRepo.payments.length, 1);
    });

    it('forbids initiating a payment for another patient appointment', async () => {
      const slotId = '56565656-5656-5656-5656-565656565656';
      const { app } = setup(slotId);
      const booked = await book(app, slotId);

      const res = await request(app)
        .post(`/api/v1/appointments/${booked.body.appointmentId}/payments`)
        .set('Authorization', `Bearer ${otherPatientToken}`)
        .send({ provider: 'TELEBIRR' });
      assert.equal(res.status, 403);
    });

    it('rejects deposits and allows confirmation when no deposit is required', async () => {
      const slotId = '78787878-7878-7878-7878-787878787878';
      const { app, paymentRepo } = setup(slotId);
      paymentRepo.requirement = { depositRequired: false, amountEtb: 0 };
      const booked = await book(app, slotId);
      assert.equal(booked.body.depositRequired, false);
      const appointmentId = booked.body.appointmentId;

      const initiated = await request(app)
        .post(`/api/v1/appointments/${appointmentId}/payments`)
        .set('Authorization', `Bearer ${patientToken}`)
        .send({ provider: 'TELEBIRR' });
      assert.equal(initiated.status, 400);
      assert.equal(initiated.body.code, 'DEPOSIT_NOT_REQUIRED');

      const confirmed = await request(app)
        .patch(`/api/v1/appointments/${appointmentId}/status`)
        .set('Authorization', `Bearer ${doctorToken}`)
        .send({ status: 'Confirmed' });
      assert.equal(confirmed.status, 200);
    });

    it('returns 404 for a webhook with an unknown provider reference', async () => {
      const slotId = '90909090-9090-9090-9090-909090909090';
      const { app } = setup(slotId);
      const res = await request(app)
        .post('/api/v1/payments/webhooks/mock')
        .send({ providerRef: 'mock_unknown', status: 'SUCCEEDED' });
      assert.equal(res.status, 404);
      assert.equal(res.body.code, 'PAYMENT_NOT_FOUND');
    });
  });
});
