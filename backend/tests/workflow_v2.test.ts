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
  RescheduleRequestRecord,
  RescheduleRequestStatus,
} from '../src/repositories/appointment.repository';
import {
  CheckInMethod,
  CheckInRecord,
  QrRepository,
  QrVerificationRecord,
} from '../src/repositories/qr.repository';
import {
  ChapaTestPaymentProvider,
  PaymentProvider,
  PaymentRecord,
  PaymentRepository,
  PaymentStatus,
} from '../src/services/payment.service';
import { signAccessToken } from '../src/utils/crypto';

const facilityA = '11111111-1111-1111-1111-111111111111';
const facilityB = '22222222-2222-2222-2222-222222222222';
const patientUser = 'aaaa0000-0000-0000-0000-000000000001';
const patientId = 'aaaa0000-0000-0000-0000-000000000002';
const doctorUser = 'bbbb0000-0000-0000-0000-000000000001';
const doctorId = 'bbbb0000-0000-0000-0000-000000000002';
const receptionistA = 'cccc0000-0000-0000-0000-000000000001';
const receptionistB = 'cccc0000-0000-0000-0000-000000000002';
const adminUser = 'dddd0000-0000-0000-0000-000000000001';

const patientToken = signAccessToken({ sub: patientUser, role: 'PATIENT', email: 'p@test.et' });
const doctorToken = signAccessToken({ sub: doctorUser, role: 'DOCTOR', email: 'd@test.et' });
const receptionAToken = signAccessToken({ sub: receptionistA, role: 'CHECK_IN_STAFF', email: 'ra@test.et' });
const receptionBToken = signAccessToken({ sub: receptionistB, role: 'CHECK_IN_STAFF', email: 'rb@test.et' });
const adminToken = signAccessToken({ sub: adminUser, role: 'FACILITY_ADMIN', email: 'admin@test.et' });

const staffFacilityResolver = async (userId: string) => {
  if (userId === receptionistA || userId === adminUser) return facilityA;
  if (userId === receptionistB) return facilityB;
  return null;
};

class WorkflowAppointmentRepo implements AppointmentRepository {
  appointments = new Map<string, AppointmentRecord>();
  requests = new Map<string, RescheduleRequestRecord>();
  counts = new Map<string, number>();
  directRescheduleEnabled = true;

  async getFacilityDirectRescheduleEnabled() {
    return this.directRescheduleEnabled;
  }

  async findById(id: string) {
    return this.appointments.get(id) ?? null;
  }
  async findByIdempotencyKey(key: string) {
    return Array.from(this.appointments.values()).find((a) => a.idempotencyKey === key) ?? null;
  }
  async findPatientIdByUserId(userId: string) {
    return userId === patientUser ? patientId : null;
  }
  async findDoctorUserIdByDoctorId(id: string) {
    return id === doctorId ? doctorUser : null;
  }
  async findPatientUserIdByPatientId(id: string) {
    return id === patientId ? patientUser : null;
  }
  async listMyAppointments() {
    return { items: Array.from(this.appointments.values()), total: this.appointments.size };
  }
  async listDoctorQueue(input: { userId: string; status?: AppointmentStatus }) {
    return Array.from(this.appointments.values()).filter(
      (a) => a.doctorId === doctorId && (!input.status || a.status === input.status)
    );
  }
  async listReceptionAppointments(input: { facilityId: string; status?: AppointmentStatus }) {
    const items = Array.from(this.appointments.values()).filter(
      (a) => a.facilityId === input.facilityId && (!input.status || a.status === input.status)
    );
    return { items, total: items.length };
  }
  async bookAtomically(input: BookAppointmentInput) {
    const appt: AppointmentRecord = {
      appointmentId: crypto.randomUUID(),
      patientId: input.patientId,
      doctorId: input.doctorId,
      facilityId: input.facilityId,
      slotId: input.slotId,
      referenceCode: 'MC-2026-000001',
      idempotencyKey: input.idempotencyKey,
      appointmentDate: '2026-12-28',
      startTime: '10:00',
      endTime: '10:30',
      visitType: input.visitType,
      reasonForVisit: input.reasonForVisit ?? null,
      rejectionReason: null,
      status: 'Pending',
      qrTokenHash: null,
      createdAt: new Date(),
    };
    this.appointments.set(appt.appointmentId, appt);
    return { appointment: appt, deduplicated: false };
  }
  async updateStatus(input: {
    appointmentId: string;
    status: AppointmentStatus;
    rejectionReason?: string | null;
    cancellationReason?: string | null;
    consultationSummary?: string | null;
    actorUserId: string;
  }) {
    const appt = this.appointments.get(input.appointmentId);
    if (!appt) return null;
    appt.status = input.status;
    if (input.rejectionReason) appt.rejectionReason = input.rejectionReason;
    if (input.consultationSummary) appt.consultationSummary = input.consultationSummary;
    if (input.status === 'Cancelled') {
      appt.cancelledBy = input.actorUserId;
      appt.cancelledAt = new Date().toISOString();
      appt.cancellationReason = input.cancellationReason ?? null;
    }
    return appt;
  }
  async rescheduleAtomically(input: {
    appointmentId: string;
    newSlotId: string;
    actorUserId: string;
    nextStatus?: AppointmentRecord['status'];
  }) {
    const appt = this.appointments.get(input.appointmentId)!;
    appt.slotId = input.newSlotId;
    if (input.nextStatus) appt.status = input.nextStatus;
    return appt;
  }
  async expirePendingBefore() { return 0; }
  async createReview() { throw new Error('unused'); }
  async getFacilityCancelWindowHours() { return 2; }
  async getFacilityRescheduleWindowHours() { return 2; }
  async getFacilityNoShowPolicy() { return { threshold: null, windowHours: null }; }
  async findNoShowCooldownUntil() { return null; }
  async countSubmittedRescheduleRequests(appointmentId: string) {
    return this.counts.get(appointmentId) ?? 0;
  }
  async createRescheduleRequest(input: {
    appointmentId: string;
    oldSlotId: string;
    newSlotId: string;
    reason?: string | null;
    requestedBy?: string | null;
  }): Promise<RescheduleRequestRecord> {
    const used = this.counts.get(input.appointmentId) ?? 0;
    if (used >= 2) throw new Error('RESCHEDULE_LIMIT_REACHED');
    const pending = Array.from(this.requests.values()).find(
      (r) => r.appointmentId === input.appointmentId && r.status === 'Pending'
    );
    if (pending) {
      const err = new Error('dup') as Error & { code: string };
      err.code = '23505';
      throw err;
    }
    const rec: RescheduleRequestRecord = {
      requestId: crypto.randomUUID(),
      appointmentId: input.appointmentId,
      oldSlotId: input.oldSlotId,
      newSlotId: input.newSlotId,
      status: 'Pending',
      reason: input.reason ?? null,
      requestedBy: input.requestedBy ?? null,
      requestedAt: new Date(),
      respondedAt: null,
      rejectionReason: null,
      createdAt: new Date(),
      updatedAt: new Date(),
    };
    this.requests.set(rec.requestId, rec);
    this.counts.set(input.appointmentId, used + 1);
    return rec;
  }
  async cancelRescheduleRequest(requestId: string, appointmentId: string) {
    const rec = this.requests.get(requestId);
    if (!rec || rec.appointmentId !== appointmentId) throw new Error('RESCHEDULE_REQUEST_NOT_FOUND');
    if (rec.status !== 'Pending') throw new Error('RESCHEDULE_REQUEST_ALREADY_RESPONDED');
    rec.status = 'Cancelled';
    rec.cancelledAt = new Date();
    // Counter intentionally NOT decremented!
    return rec;
  }
  async getRescheduleRequest(requestId: string) {
    return this.requests.get(requestId) ?? null;
  }
  async listPendingRescheduleRequestsForDoctor(): Promise<PendingRescheduleRequest[]> { return []; }
  async listRescheduleRequestsForFacility(facilityId: string, status?: RescheduleRequestStatus) {
    return Array.from(this.requests.values())
      .filter((r) => {
        const appt = this.appointments.get(r.appointmentId);
        return appt?.facilityId === facilityId && (!status || r.status === status);
      })
      .map((r) => ({
        requestId: r.requestId,
        appointmentId: r.appointmentId,
        referenceCode: this.appointments.get(r.appointmentId)!.referenceCode,
        patientId,
        patientName: 'Test Patient',
        patientPhone: null,
        oldSlotId: r.oldSlotId,
        oldSlotStartUtc: new Date(),
        oldSlotEndUtc: new Date(),
        newSlotId: r.newSlotId,
        newSlotStartUtc: new Date(),
        newSlotEndUtc: new Date(),
        requestedAt: r.requestedAt,
        status: r.status,
        respondedAt: r.respondedAt,
        rejectionReason: r.rejectionReason,
      }));
  }
  async approveRescheduleRequest(requestId: string, actorUserId: string) {
    const rec = this.requests.get(requestId)!;
    rec.status = 'Approved';
    rec.respondedBy = actorUserId;
    rec.respondedAt = new Date();
    return rec;
  }
  async rejectRescheduleRequest(requestId: string, actorUserId: string, reason: string | null) {
    const rec = this.requests.get(requestId)!;
    rec.status = 'Rejected';
    rec.respondedBy = actorUserId;
    rec.rejectionReason = reason;
    rec.respondedAt = new Date();
    return rec;
  }
}

class WorkflowQrRepo implements QrRepository {
  depositRequired = false;
  depositPaid = false;
  constructor(private readonly apptRepo: WorkflowAppointmentRepo) {}
  async findAppointmentWithQr(appointmentId: string) {
    const appt = this.apptRepo.appointments.get(appointmentId);
    return appt ? { appointment: appt, qr: null } : null;
  }
  async findAppointmentByReference(referenceCode: string) {
    const appt = Array.from(this.apptRepo.appointments.values()).find(
      (a) => a.referenceCode.toUpperCase() === referenceCode.trim().toUpperCase()
    );
    return appt ? { appointment: appt, qr: null } : null;
  }
  async getPaymentEligibility() {
    return { depositRequired: this.depositRequired, depositPaid: this.depositPaid };
  }
  async createQrRecord(): Promise<QrVerificationRecord> { throw new Error('unused'); }
  async executeCheckInTx(input: {
    appointmentId: string;
    facilityId: string;
    staffId: string;
    method: CheckInMethod;
  }): Promise<CheckInRecord> {
    const appt = this.apptRepo.appointments.get(input.appointmentId)!;
    appt.status = 'Checked-In';
    return {
      checkInId: crypto.randomUUID(),
      appointmentId: input.appointmentId,
      facilityId: input.facilityId,
      staffId: input.staffId,
      checkInMethod: input.method,
      checkedInAt: new Date(),
    };
  }
  async listDailyQueue(facilityId: string) {
    return Array.from(this.apptRepo.appointments.values()).filter((a) => a.facilityId === facilityId);
  }
  async logSecurityAudit() {}
}

class WorkflowPaymentRepo implements PaymentRepository {
  payments = new Map<string, PaymentRecord>();
  events: string[] = [];
  async getDepositRequirement() { return { depositRequired: true, amountEtb: 500 }; }
  async createPayment(input: {
    appointmentId: string;
    userId: string;
    facilityId: string;
    provider: PaymentProvider;
    amountEtb: number;
    currency?: string;
    environment?: string;
    patientEmail?: string | null;
    txRef?: string | null;
  }): Promise<PaymentRecord> {
    const rec: PaymentRecord = {
      paymentId: crypto.randomUUID(),
      appointmentId: input.appointmentId,
      userId: input.userId,
      facilityId: input.facilityId,
      provider: input.provider,
      amountEtb: input.amountEtb,
      currency: input.currency ?? 'ETB',
      environment: input.environment ?? 'test',
      patientEmail: input.patientEmail ?? null,
      txRef: input.txRef ?? null,
      chapaRef: null,
      status: 'CREATED',
      providerRef: null,
      checkoutUrl: null,
      paidAt: null,
      createdAt: new Date(),
      updatedAt: new Date(),
    };
    this.payments.set(rec.paymentId, rec);
    return rec;
  }
  async updatePayment(paymentId: string, patch: Partial<PaymentRecord>) {
    const rec = this.payments.get(paymentId);
    if (!rec) return null;
    Object.assign(rec, patch, { updatedAt: new Date() });
    return rec;
  }
  async findById(id: string) { return this.payments.get(id) ?? null; }
  async findByTxRef(txRef: string) {
    return Array.from(this.payments.values()).find((p) => p.txRef === txRef || p.providerRef === txRef) ?? null;
  }
  async findLatestByAppointment(appointmentId: string) {
    return Array.from(this.payments.values()).find((p) => p.appointmentId === appointmentId) ?? null;
  }
  async findByProviderRef(provider: PaymentProvider, ref: string) {
    return Array.from(this.payments.values()).find((p) => p.provider === provider && p.providerRef === ref) ?? null;
  }
  async hasSucceededPayment(appointmentId: string) {
    return Array.from(this.payments.values()).some((p) => p.appointmentId === appointmentId && p.status === 'SUCCEEDED');
  }
  async recordEvent(input: { paymentId: string; eventType: string }) {
    this.events.push(`${input.paymentId}:${input.eventType}`);
  }
}

function seedAppointment(repo: WorkflowAppointmentRepo, status: AppointmentStatus = 'Pending') {
  const appt: AppointmentRecord = {
    appointmentId: crypto.randomUUID(),
    patientId,
    doctorId,
    facilityId: facilityA,
    slotId: crypto.randomUUID(),
    referenceCode: 'MC-2026-000842',
    idempotencyKey: crypto.randomUUID(),
    appointmentDate: '2026-12-28',
    startTime: '10:00',
    endTime: '10:30',
    visitType: 'INITIAL',
    reasonForVisit: 'Checkup',
    rejectionReason: null,
    status,
    qrTokenHash: null,
    createdAt: new Date(),
  };
  repo.appointments.set(appt.appointmentId, appt);
  return appt;
}

describe('Workflow v2 — Reception, Chapa Test Mode, Unified Verify, Consultation, 2-Request Reschedule', () => {
  it('enforces receptionist-only approval and cross-facility isolation', async () => {
    const apptRepo = new WorkflowAppointmentRepo();
    const appt = seedAppointment(apptRepo, 'Pending');
    const app = createApp({ appointmentRepo: apptRepo, staffFacilityResolver });

    // Doctor cannot approve
    const docRes = await request(app)
      .patch(`/api/v1/reception/appointments/${appt.appointmentId}/approve`)
      .set('Authorization', `Bearer ${doctorToken}`);
    assert.equal(docRes.status, 403);

    // Other facility receptionist cannot approve
    const crossRes = await request(app)
      .patch(`/api/v1/reception/appointments/${appt.appointmentId}/approve`)
      .set('Authorization', `Bearer ${receptionBToken}`);
    assert.equal(crossRes.status, 403);

    // Assigned receptionist approves -> Approved
    const okRes = await request(app)
      .patch(`/api/v1/reception/appointments/${appt.appointmentId}/approve`)
      .set('Authorization', `Bearer ${receptionAToken}`);
    assert.equal(okRes.status, 200);
    assert.equal(okRes.body.status, 'Approved');
  });

  it('verifies reference number with prepayment guard and prevents duplicate check-in', async () => {
    const apptRepo = new WorkflowAppointmentRepo();
    const qrRepo = new WorkflowQrRepo(apptRepo);
    const appt = seedAppointment(apptRepo, 'Confirmed');
    appt.appointmentDate = new Date(Date.now() + 3 * 3600_000)
      .toISOString()
      .slice(0, 10);
    qrRepo.depositRequired = true;
    qrRepo.depositPaid = false;

    const app = createApp({ appointmentRepo: apptRepo, qrRepo, staffFacilityResolver });

    const unpaid = await request(app)
      .post('/api/v1/reception/appointments/verify/reference')
      .set('Authorization', `Bearer ${receptionAToken}`)
      .send({ referenceCode: appt.referenceCode });
    assert.equal(unpaid.status, 400);
    assert.equal(unpaid.body.code, 'PAYMENT_REQUIRED');

    qrRepo.depositPaid = true;
    const paid = await request(app)
      .post('/api/v1/reception/appointments/verify/reference')
      .set('Authorization', `Bearer ${receptionAToken}`)
      .send({ referenceCode: appt.referenceCode });
    assert.equal(paid.status, 200);
    assert.equal(paid.body.payment.status, 'PAID');

    const checkIn = await request(app)
      .post('/api/v1/reception/appointments/check-in')
      .set('Authorization', `Bearer ${receptionAToken}`)
      .send({ appointmentId: appt.appointmentId, method: 'MANUAL_FALLBACK' });
    assert.equal(checkIn.status, 201);

    const dup = await request(app)
      .post('/api/v1/reception/appointments/verify/reference')
      .set('Authorization', `Bearer ${receptionAToken}`)
      .send({ referenceCode: appt.referenceCode });
    assert.equal(dup.status, 400);
    assert.equal(dup.body.code, 'ALREADY_CHECKED_IN');
  });

  it('enforces Chapa test mode and transitions Approved -> Confirmed on verified payment', async () => {
    assert.throws(
      () =>
        new ChapaTestPaymentProvider({
          secretKey: 'CHAPA_TEST_abc',
          baseUrl: 'https://api.chapa.global/v2',
          mode: 'live',
        }),
      /live mode is disabled/i
    );
    assert.throws(
      () =>
        new ChapaTestPaymentProvider({
          secretKey: 'CHAPA_LIVE_key',
          baseUrl: 'https://api.chapa.global/v2',
          mode: 'test',
        }),
      /non-test secret key/i
    );

    const apptRepo = new WorkflowAppointmentRepo();
    const paymentRepo = new WorkflowPaymentRepo();
    const appt = seedAppointment(apptRepo, 'Approved');

    const chapa = new ChapaTestPaymentProvider(
      {
        secretKey: 'CHAPA_TEST_unit',
        baseUrl: 'https://api.chapa.global/v2',
        mode: 'test',
        callbackUrl: 'https://api.example.com/api/payments/chapa/callback',
        returnUrl: 'mediconnect://payment-result',
      },
      async (url) => {
        if (url.endsWith('/payments/hosted')) {
          return {
            ok: true,
            status: 200,
            json: async () => ({ status: 'success', data: { checkout_url: 'https://checkout.chapa.global/test/1' } }),
          };
        }
        return {
          ok: true,
          status: 200,
          json: async () => ({
            status: 'success',
            data: { merchant_reference: 'mc-test-1', chapa_reference: 'CH-123', amount: 50000, currency: 'ETB', status: 'success', mode: 'test', payment_method: 'test' },
          }),
        };
      }
    );

    const app = createApp({
      appointmentRepo: apptRepo,
      paymentRepo,
      staffFacilityResolver,
      paymentGateways: { CHAPA: chapa, TELEBIRR: chapa, CBE_BIRR: chapa },
    });

    const init = await request(app)
      .post('/api/v1/payments/chapa/initialize')
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ appointmentId: appt.appointmentId });
    assert.equal(init.status, 201);
    assert.equal(init.body.checkoutUrl, 'https://checkout.chapa.global/test/1');

    const verify = await request(app)
      .get(`/api/v1/payments/${init.body.paymentId}/verify`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(verify.status, 200);
    assert.equal(verify.body.status, 'SUCCEEDED');
    assert.equal(apptRepo.appointments.get(appt.appointmentId)?.status, 'Confirmed');
  });

  it('supports doctor waiting list, start consultation, and complete consultation', async () => {
    const apptRepo = new WorkflowAppointmentRepo();
    const appt = seedAppointment(apptRepo, 'Checked-In');
    const app = createApp({ appointmentRepo: apptRepo, staffFacilityResolver });

    const waiting = await request(app)
      .get('/api/v1/doctor/appointments/waiting')
      .set('Authorization', `Bearer ${doctorToken}`);
    assert.equal(waiting.status, 200);
    assert.equal(waiting.body.items.length, 1);

    const started = await request(app)
      .patch(`/api/v1/doctor/appointments/${appt.appointmentId}/start`)
      .set('Authorization', `Bearer ${doctorToken}`);
    assert.equal(started.status, 200);
    assert.equal(started.body.status, 'In-Consultation');

    const completed = await request(app)
      .patch(`/api/v1/doctor/appointments/${appt.appointmentId}/complete`)
      .set('Authorization', `Bearer ${doctorToken}`)
      .send({ consultationSummary: 'Patient evaluated and prescribed rest.' });
    assert.equal(completed.status, 200);
    assert.equal(completed.body.status, 'Completed');
  });

  it('enforces strict 2-request lifetime reschedule limit including withdrawn requests', async () => {
    const apptRepo = new WorkflowAppointmentRepo();
    const appt = seedAppointment(apptRepo, 'Confirmed');
    const app = createApp({ appointmentRepo: apptRepo, staffFacilityResolver });

    // 1st request -> 1/2 used
    const r1 = await request(app)
      .post(`/api/v1/appointments/${appt.appointmentId}/reschedule-requests`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: crypto.randomUUID(), reason: 'Travel conflict' });
    assert.equal(r1.status, 201);
    assert.deepEqual(r1.body.allowance, { used: 1, max: 2, remaining: 1 });

    // Withdraw 1st request -> STILL counts (1/2)
    const del = await request(app)
      .delete(`/api/v1/appointments/${appt.appointmentId}/reschedule-requests/${r1.body.requestId}`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(del.status, 200);
    assert.equal(del.body.status, 'Cancelled');
    assert.deepEqual(del.body.allowance, { used: 1, max: 2, remaining: 1 });

    // 2nd request -> 2/2 used
    const r2 = await request(app)
      .post(`/api/v1/appointments/${appt.appointmentId}/reschedule-requests`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: crypto.randomUUID(), reason: 'Work shift' });
    assert.equal(r2.status, 201);
    assert.deepEqual(r2.body.allowance, { used: 2, max: 2, remaining: 0 });

    // Receptionist B (wrong facility) cannot reject it
    const crossReject = await request(app)
      .patch(`/api/v1/reception/reschedule-requests/${r2.body.requestId}/reject`)
      .set('Authorization', `Bearer ${receptionBToken}`)
      .send({ rejectionReason: 'Not allowed' });
    assert.equal(crossReject.status, 403);

    // Receptionist A rejects it -> still 2/2 used
    const rej = await request(app)
      .patch(`/api/v1/reception/reschedule-requests/${r2.body.requestId}/reject`)
      .set('Authorization', `Bearer ${receptionAToken}`)
      .send({ rejectionReason: 'Doctor unavailable' });
    assert.equal(rej.status, 200);

    // 3rd request blocked -> 409 RESCHEDULE_LIMIT_REACHED
    const r3 = await request(app)
      .post(`/api/v1/appointments/${appt.appointmentId}/reschedule-requests`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: crypto.randomUUID(), reason: 'One more try' });
    assert.equal(r3.status, 409);
    assert.equal(r3.body.code, 'RESCHEDULE_LIMIT_REACHED');
  });

  it('supports patient, receptionist, and facility admin cancellation with reason, actor, and timestamp', async () => {
    const apptRepo = new WorkflowAppointmentRepo();
    const app = createApp({ appointmentRepo: apptRepo, staffFacilityResolver });

    const receptionTarget = seedAppointment(apptRepo, 'Confirmed');

    // Receptionist must give a reason
    const noReason = await request(app)
      .patch(`/api/v1/reception/appointments/${receptionTarget.appointmentId}/cancel`)
      .set('Authorization', `Bearer ${receptionAToken}`)
      .send({});
    assert.equal(noReason.status, 400);

    // Receptionist from another facility cannot cancel
    const cross = await request(app)
      .patch(`/api/v1/reception/appointments/${receptionTarget.appointmentId}/cancel`)
      .set('Authorization', `Bearer ${receptionBToken}`)
      .send({ reason: 'Doctor unavailable' });
    assert.equal(cross.status, 403);

    // Receptionist of the same facility cancels
    const byReception = await request(app)
      .patch(`/api/v1/reception/appointments/${receptionTarget.appointmentId}/cancel`)
      .set('Authorization', `Bearer ${receptionAToken}`)
      .send({ reason: 'Doctor unavailable' });
    assert.equal(byReception.status, 200);
    assert.equal(byReception.body.status, 'Cancelled');
    assert.equal(byReception.body.cancellationReason, 'Doctor unavailable');
    assert.equal(byReception.body.cancelledBy, receptionistA);
    assert.ok(byReception.body.cancelledAt);

    // Facility admin must give a reason and stays inside own facility
    const adminTarget = seedAppointment(apptRepo, 'Approved');
    const adminNoReason = await request(app)
      .patch(`/api/v1/appointments/${adminTarget.appointmentId}/cancel`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({});
    assert.equal(adminNoReason.status, 400);

    const otherFacilityTarget = seedAppointment(apptRepo, 'Approved');
    otherFacilityTarget.facilityId = facilityB;
    const adminCross = await request(app)
      .patch(`/api/v1/appointments/${otherFacilityTarget.appointmentId}/cancel`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ reason: 'Facility closed' });
    assert.equal(adminCross.status, 403);

    const byAdmin = await request(app)
      .patch(`/api/v1/appointments/${adminTarget.appointmentId}/cancel`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ reason: 'Facility closed' });
    assert.equal(byAdmin.status, 200);
    assert.equal(byAdmin.body.status, 'Cancelled');
    assert.equal(byAdmin.body.cancellationReason, 'Facility closed');
    assert.equal(byAdmin.body.cancelledBy, adminUser);
    assert.ok(byAdmin.body.cancelledAt);

    // Patient cancels own appointment with an optional reason
    const patientTarget = seedAppointment(apptRepo, 'Pending');
    const byPatient = await request(app)
      .patch(`/api/v1/appointments/${patientTarget.appointmentId}/cancel`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ reason: 'Travel plans changed' });
    assert.equal(byPatient.status, 200);
    assert.equal(byPatient.body.status, 'Cancelled');
    assert.equal(byPatient.body.cancellationReason, 'Travel plans changed');
    assert.equal(byPatient.body.cancelledBy, patientUser);
    assert.ok(byPatient.body.cancelledAt);
  });

  it('blocks direct reschedule when facility policy disables it', async () => {
    const apptRepo = new WorkflowAppointmentRepo();
    const appt = seedAppointment(apptRepo, 'Confirmed');
    apptRepo.directRescheduleEnabled = false;
    const app = createApp({ appointmentRepo: apptRepo, staffFacilityResolver });

    const blocked = await request(app)
      .patch(`/api/v1/reception/appointments/${appt.appointmentId}/reschedule`)
      .set('Authorization', `Bearer ${receptionAToken}`)
      .send({ newSlotId: crypto.randomUUID(), reason: 'Doctor request' });
    assert.equal(blocked.status, 403);
    assert.equal(blocked.body.code, 'DIRECT_RESCHEDULE_DISABLED');

    apptRepo.directRescheduleEnabled = true;
    const allowed = await request(app)
      .patch(`/api/v1/reception/appointments/${appt.appointmentId}/reschedule`)
      .set('Authorization', `Bearer ${receptionAToken}`)
      .send({ newSlotId: crypto.randomUUID(), reason: 'Doctor request' });
    assert.equal(allowed.status, 200);
  });
});
