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
  NotificationRecord,
  NotificationRepository,
} from '../src/services/notification.service';
import {
  AcceptOfferResult,
  CancelAndOfferResult,
  OfferTransitionResult,
  WAITLIST_OFFER_TTL_MINUTES,
  WaitlistEntryDetail,
  WaitlistEntryRecord,
  WaitlistOffer,
  WaitlistRepository,
} from '../src/repositories/waitlist.repository';
import {
  ChapaTestPaymentProvider,
  PaymentRecord,
  PaymentRepository,
  signPayload,
} from '../src/services/payment.service';
import { signAccessToken } from '../src/utils/crypto';
import { signQrPayload } from '../src/utils/qr';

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

  async findFacilityReceptionistUserIds(): Promise<string[]> {
    return ['55555555-5555-4555-8555-555555555555'];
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
      approvalPolicy: slot.approvalPolicy,
      createdAt: new Date(),
    };
    this.appointments.push(appt);
    return { appointment: appt, deduplicated: false };
  }

  async updateStatus(input: {
    appointmentId: string;
    status: AppointmentStatus;
    rejectionReason?: string | null;
    cancellationReason?: string | null;
    releaseSlot?: boolean;
    qrTokenHash?: string | null;
    actorUserId?: string;
  }): Promise<AppointmentRecord | null> {
    const appt = this.appointments.find(
      (a) => a.appointmentId === input.appointmentId
    );
    if (!appt) return null;
    appt.status = input.status;
    if (input.rejectionReason !== undefined) {
      appt.rejectionReason = input.rejectionReason;
    }
    if (input.status === 'Cancelled') {
      appt.cancelledBy = input.actorUserId ?? null;
      appt.cancelledAt = new Date().toISOString();
      appt.cancellationReason = input.cancellationReason ?? null;
    }
    if (input.qrTokenHash !== undefined) {
      appt.qrTokenHash = input.qrTokenHash;
    }
    const slot = this.slots.get(appt.slotId);
    if (slot) {
      if (input.releaseSlot) {
        slot.status = 'AVAILABLE';
      } else if (input.status === 'Approved' || input.status === 'Confirmed') {
        slot.status = 'BOOKED';
        if (!appt.qrTokenHash) {
          const payload = {
            appointmentId: appt.appointmentId,
            referenceCode: appt.referenceCode,
            patientId: appt.patientId,
            facilityId: appt.facilityId,
            exp: Math.floor(Date.now() / 1000) + 3600,
          };
          const signed = signQrPayload(payload);
          appt.qrTokenHash = signed.tokenHash;
          appt.qrPayload = { ...payload, hmac: signed.hmac };
        }
      }
    }
    return appt;
  }

  async rescheduleAtomically(input: {
    appointmentId: string;
    newSlotId: string;
    actorUserId: string;
    nextStatus?: AppointmentRecord['status'];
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
    if (input.nextStatus) appt.status = input.nextStatus;
    if (appt.status === 'Confirmed') {
      const payload = {
        appointmentId: appt.appointmentId,
        referenceCode: appt.referenceCode,
        patientId: appt.patientId,
        facilityId: appt.facilityId,
        exp: Math.floor(newSlot.slotEndUtc.getTime() / 1000) + 3600,
      };
      const signed = signQrPayload(payload);
      appt.qrTokenHash = signed.tokenHash;
      appt.qrPayload = { ...payload, hmac: signed.hmac };
    } else {
      appt.qrTokenHash = null;
    }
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
    currency?: string;
    environment?: string;
    patientEmail?: string | null;
    txRef?: string | null;
  }): Promise<PaymentRecord> {
    const now = new Date();
    const record: PaymentRecord = {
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

  async findById(paymentId: string): Promise<PaymentRecord | null> {
    return this.payments.find((p) => p.paymentId === paymentId) ?? null;
  }

  async findByTxRef(txRef: string): Promise<PaymentRecord | null> {
    return (
      this.payments.find(
        (p) => p.txRef === txRef || p.providerRef === txRef
      ) ?? null
    );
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

class CapturingNotificationRepository implements NotificationRepository {
  public records: NotificationRecord[] = [];

  async create(input: {
    recipientUserId: string;
    appointmentId?: string | null;
    titleEn: string;
    titleAm: string;
    bodyEn: string;
    bodyAm: string;
    channel: NotificationRecord['channel'];
  }): Promise<NotificationRecord> {
    const record: NotificationRecord = {
      notificationId: crypto.randomUUID(),
      recipientUserId: input.recipientUserId,
      appointmentId: input.appointmentId ?? null,
      titleEn: input.titleEn,
      titleAm: input.titleAm,
      bodyEn: input.bodyEn,
      bodyAm: input.bodyAm,
      channel: input.channel,
      deliveryStatus: 'QUEUED',
      retryCount: 0,
      isRead: false,
      sentAt: null,
      createdAt: new Date(),
    };
    this.records.push(record);
    return record;
  }

  async updateDelivery(id: string, status: NotificationRecord['deliveryStatus'], retryCount: number) {
    const rec = this.records.find((r) => r.notificationId === id);
    if (rec) {
      rec.deliveryStatus = status;
      rec.retryCount = retryCount;
      if (status === 'SENT') rec.sentAt = new Date();
    }
  }

  async listByUser(userId: string, unreadOnly: boolean) {
    return this.records.filter(
      (r) => r.recipientUserId === userId && (!unreadOnly || !r.isRead)
    );
  }

  async markRead() {
    return true;
  }
}

/**
 * In-memory mirror of PostgresWaitlistRepository semantics sharing the
 * appointment fake's slots/appointments, so HTTP tests exercise the real
 * service orchestration (holds, cascades, notifications).
 */
class InMemoryWaitlistRepository implements WaitlistRepository {
  public entries: WaitlistEntryRecord[] = [];

  constructor(private readonly appts: InMemoryAppointmentRepository) {}

  private expiry(slotStart: Date, ttlMinutes: number): Date | null {
    const now = Date.now();
    const exp = Math.min(
      now + ttlMinutes * 60_000,
      slotStart.getTime() - 15 * 60_000
    );
    return exp > now ? new Date(exp) : null;
  }

  private offerNext(input: {
    doctorId: string;
    facilityId: string;
    slotId: string;
    excludedPatientId?: string | null;
    offerTtlMinutes?: number;
  }): WaitlistOffer | null {
    const slot = this.appts.slots.get(input.slotId);
    if (!slot) return null;
    const now = new Date();
    const expiresAt = this.expiry(
      slot.slotStartUtc,
      input.offerTtlMinutes ?? WAITLIST_OFFER_TTL_MINUTES
    );
    if (!expiresAt) return null;
    const next = this.entries.find(
      (e) =>
        e.status === 'Waiting' &&
        e.doctorId === input.doctorId &&
        e.facilityId === input.facilityId &&
        e.patientId !== (input.excludedPatientId ?? null) &&
        !this.appts.appointments.some(
          (a) =>
            a.patientId === e.patientId &&
            a.doctorId === input.doctorId &&
            ['Pending', 'Approved', 'Confirmed', 'Checked-In'].includes(a.status) &&
            (this.appts.slots.get(a.slotId)?.slotStartUtc.getTime() ?? 0) > now.getTime()
        )
    );
    if (!next) return null;
    next.status = 'Offered';
    next.slotId = input.slotId;
    next.offeredAt = now;
    next.offerExpiresAt = expiresAt;
    next.updatedAt = now;
    return {
      entry: { ...next },
      patientId: next.patientId,
      patientUserId: next.patientId,
      doctorId: input.doctorId,
      facilityId: input.facilityId,
      slotId: input.slotId,
      slotStartUtc: slot.slotStartUtc,
      slotEndUtc: slot.slotEndUtc,
      doctorName: null,
      facilityName: null,
      expiresAt,
    };
  }

  private transition(
    entry: WaitlistEntryRecord,
    terminal: 'Declined' | 'Expired' | 'Cancelled',
    offerTtlMinutes?: number
  ): OfferTransitionResult {
    entry.status = terminal;
    entry.respondedAt = new Date();
    entry.updatedAt = new Date();
    let nextOffer: WaitlistOffer | null = null;
    if (entry.slotId) {
      nextOffer = this.offerNext({
        doctorId: entry.doctorId,
        facilityId: entry.facilityId,
        slotId: entry.slotId,
        excludedPatientId: entry.patientId,
        offerTtlMinutes,
      });
      if (!nextOffer) {
        const slot = this.appts.slots.get(entry.slotId);
        if (slot) slot.status = 'AVAILABLE';
      }
    }
    return { entry: { ...entry }, nextOffer };
  }

  private detail(entry: WaitlistEntryRecord): WaitlistEntryDetail {
    const slot = entry.slotId ? this.appts.slots.get(entry.slotId) : undefined;
    return {
      ...entry,
      patientUserId: entry.patientId,
      doctorName: null,
      facilityName: null,
      slotStartUtc: slot?.slotStartUtc ?? null,
      slotEndUtc: slot?.slotEndUtc ?? null,
    };
  }

  async join(input: {
    patientId: string;
    doctorId: string;
    facilityId: string;
    visitType: 'INITIAL' | 'FOLLOW_UP';
    reasonForVisit?: string | null;
  }): Promise<WaitlistEntryRecord> {
    const now = new Date();
    const entry: WaitlistEntryRecord = {
      waitlistId: crypto.randomUUID(),
      doctorId: input.doctorId,
      facilityId: input.facilityId,
      patientId: input.patientId,
      status: 'Waiting',
      visitType: input.visitType,
      reasonForVisit: input.reasonForVisit ?? null,
      slotId: null,
      appointmentId: null,
      offeredAt: null,
      offerExpiresAt: null,
      respondedAt: null,
      createdAt: now,
      updatedAt: now,
    };
    this.entries.push(entry);
    return { ...entry };
  }

  async findActiveByPatientAndDoctor(patientId: string, doctorId: string) {
    const found = this.entries.find(
      (e) =>
        e.patientId === patientId &&
        e.doctorId === doctorId &&
        (e.status === 'Waiting' || e.status === 'Offered')
    );
    return found ? { ...found } : null;
  }

  async listByPatient(patientId: string) {
    return this.entries
      .filter((e) => e.patientId === patientId)
      .map((e) => this.detail({ ...e }));
  }

  async getById(waitlistId: string) {
    const found = this.entries.find((e) => e.waitlistId === waitlistId);
    return found ? this.detail({ ...found }) : null;
  }

  async cancelConfirmedAndOfferNext(input: {
    appointmentId: string;
    actorUserId: string;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<CancelAndOfferResult> {
    const appt = this.appts.appointments.find(
      (a) => a.appointmentId === input.appointmentId
    );
    if (!appt) throw new Error('APPOINTMENT_NOT_FOUND');
    if (appt.status !== 'Confirmed') {
      throw new Error('WAITLIST_REQUIRES_CONFIRMED');
    }
    appt.status = 'Cancelled';
    appt.qrTokenHash = null;
    const offer = this.offerNext({
      doctorId: appt.doctorId,
      facilityId: appt.facilityId,
      slotId: appt.slotId,
      excludedPatientId: appt.patientId,
      offerTtlMinutes: input.offerTtlMinutes,
    });
    if (!offer) {
      const slot = this.appts.slots.get(appt.slotId);
      if (slot) slot.status = 'AVAILABLE';
    }
    return { appointment: { ...appt }, offer };
  }

  async declineOffer(input: {
    waitlistId: string;
    patientId: string;
    actorUserId: string;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<OfferTransitionResult> {
    const entry = this.entries.find((e) => e.waitlistId === input.waitlistId);
    if (!entry) throw new Error('WAITLIST_ENTRY_NOT_FOUND');
    if (entry.patientId !== input.patientId) {
      throw new Error('WAITLIST_FORBIDDEN');
    }
    if (entry.status !== 'Offered') {
      throw new Error('WAITLIST_OFFER_NOT_ACTIVE');
    }
    return this.transition(entry, 'Declined', input.offerTtlMinutes);
  }

  async leaveWaitlist(input: {
    waitlistId: string;
    patientId: string;
    actorUserId: string;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<OfferTransitionResult> {
    const entry = this.entries.find((e) => e.waitlistId === input.waitlistId);
    if (!entry) throw new Error('WAITLIST_ENTRY_NOT_FOUND');
    if (entry.patientId !== input.patientId) {
      throw new Error('WAITLIST_FORBIDDEN');
    }
    if (entry.status === 'Waiting') {
      entry.status = 'Cancelled';
      entry.respondedAt = new Date();
      entry.updatedAt = new Date();
      return { entry: { ...entry }, nextOffer: null };
    }
    if (entry.status !== 'Offered') {
      throw new Error('WAITLIST_NOT_ACTIVE');
    }
    return this.transition(entry, 'Cancelled', input.offerTtlMinutes);
  }

  async listExpiredOffers(now: Date) {
    return this.entries
      .filter(
        (e) =>
          e.status === 'Offered' &&
          e.offerExpiresAt !== null &&
          e.offerExpiresAt.getTime() <= now.getTime()
      )
      .map((e) => ({ ...e }));
  }

  async expireOfferAndOfferNext(input: {
    waitlistId: string;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<OfferTransitionResult | null> {
    const entry = this.entries.find((e) => e.waitlistId === input.waitlistId);
    if (!entry) return null;
    const now = input.now ?? new Date();
    if (
      entry.status !== 'Offered' ||
      !entry.offerExpiresAt ||
      entry.offerExpiresAt.getTime() > now.getTime()
    ) {
      return null;
    }
    return this.transition(entry, 'Expired', input.offerTtlMinutes);
  }

  async acceptOffer(input: {
    waitlistId: string;
    patientId: string;
    actorUserId: string;
    referenceCode: string;
    idempotencyKey: string;
    now?: Date;
  }): Promise<AcceptOfferResult> {
    const entry = this.entries.find((e) => e.waitlistId === input.waitlistId);
    if (!entry) throw new Error('WAITLIST_ENTRY_NOT_FOUND');
    if (entry.patientId !== input.patientId) {
      throw new Error('WAITLIST_FORBIDDEN');
    }
    if (entry.status !== 'Offered') {
      throw new Error('WAITLIST_OFFER_NOT_ACTIVE');
    }
    if (!entry.offerExpiresAt || entry.offerExpiresAt.getTime() <= Date.now()) {
      throw new Error('WAITLIST_OFFER_EXPIRED');
    }
    if (!entry.slotId) throw new Error('SLOT_NOT_FOUND');
    const slot = this.appts.slots.get(entry.slotId);
    if (!slot) throw new Error('SLOT_NOT_FOUND');
    if (slot.status !== 'BOOKED') throw new Error('SLOT_UNAVAILABLE');
    const taken = this.appts.appointments.some(
      (a) =>
        a.slotId === entry.slotId &&
        ['Pending', 'Approved', 'Confirmed', 'Checked-In'].includes(a.status)
    );
    if (taken) throw new Error('SLOT_UNAVAILABLE');

    const eatDate = new Date(slot.slotStartUtc.getTime() + 3 * 3600_000)
      .toISOString()
      .slice(0, 10);
    const startTime = new Date(slot.slotStartUtc.getTime() + 3 * 3600_000)
      .toISOString()
      .slice(11, 16);
    const endTime = new Date(slot.slotEndUtc.getTime() + 3 * 3600_000)
      .toISOString()
      .slice(11, 16);
    const appointment: AppointmentRecord = {
      appointmentId: crypto.randomUUID(),
      patientId: entry.patientId,
      doctorId: entry.doctorId,
      facilityId: entry.facilityId,
      slotId: entry.slotId,
      referenceCode: input.referenceCode,
      idempotencyKey: input.idempotencyKey,
      appointmentDate: eatDate,
      startTime,
      endTime,
      visitType: entry.visitType,
      reasonForVisit: entry.reasonForVisit,
      rejectionReason: null,
      status: 'Pending',
      qrTokenHash: null,
      createdAt: new Date(),
    };
    this.appts.appointments.push(appointment);
    entry.status = 'Accepted';
    entry.appointmentId = appointment.appointmentId;
    entry.respondedAt = new Date();
    entry.updatedAt = new Date();
    return { entry: { ...entry }, appointment: { ...appointment } };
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
  const receptionUserId = '55555555-5555-4555-8555-555555555555';
  const receptionToken = signAccessToken({
    sub: receptionUserId,
    role: 'CHECK_IN_STAFF',
    email: 'reception@mediconnect.et',
  });
  const staffFacilityResolver = async (userId: string) =>
    userId === receptionUserId ? facilityId : null;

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

    const app = createApp({
      appointmentRepo: repo,
      staffFacilityResolver,
    });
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

    // 3. Reception approves -> Approved with QR token hash
    const approveRes = await request(app)
      .patch(`/api/v1/reception/appointments/${first.body.appointmentId}/approve`)
      .set('Authorization', `Bearer ${receptionToken}`);
    assert.equal(approveRes.status, 200);
    assert.equal(approveRes.body.status, 'Approved');
    assert.ok(approveRes.body.qrTokenHash);

    // 4. Patient requests reschedule to slotB; reception approves -> slot swapped
    const requestRes = await request(app)
      .post(`/api/v1/appointments/${first.body.appointmentId}/reschedule-request`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotB });
    assert.equal(requestRes.status, 201);

    const rescheduleRequestId = repo.rescheduleRequests[0].requestId;

    // Doctors cannot review reschedule requests (routes removed)
    const doctorList = await request(app)
      .get('/api/v1/appointments/reschedule-requests')
      .set('Authorization', `Bearer ${doctorToken}`);
    assert.equal(doctorList.status, 404);
    const doctorDecide = await request(app)
      .patch(`/api/v1/appointments/reschedule-requests/${rescheduleRequestId}`)
      .set('Authorization', `Bearer ${doctorToken}`)
      .send({ status: 'Approved' });
    assert.equal(doctorDecide.status, 404);

    const approveRescheduleRes = await request(app)
      .patch(`/api/v1/reception/reschedule-requests/${rescheduleRequestId}`)
      .set('Authorization', `Bearer ${receptionToken}`)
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

  it('patient creates a pending reschedule request and reception is notified', async () => {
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

    const receptionNotifies = pushProvider.sent.filter(
      (n) => n.userId === receptionUserId
    );
    assert.ok(
      receptionNotifies.some((n) => n.title === 'Reschedule request received'),
      `Expected reception reschedule-request notification, got: ${JSON.stringify(pushProvider.sent)}`
    );

    const patientNotifies = pushProvider.sent.filter(
      (n) => n.userId === '33333333-3333-3333-3333-333333333333'
    );
    assert.ok(
      patientNotifies.some((n) => n.title === 'Reschedule request submitted'),
      `Expected patient submission notification, got: ${JSON.stringify(patientNotifies)}`
    );
  });

  it('reception approves a reschedule request and swaps the slot', async () => {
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
      staffFacilityResolver,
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

    const approved = await request(app)
      .patch(`/api/v1/reception/appointments/${appointmentId}/approve`)
      .set('Authorization', `Bearer ${receptionToken}`);
    assert.equal(approved.status, 200);
    assert.equal(approved.body.status, 'Approved');

    const requestRes = await request(app)
      .post(`/api/v1/appointments/${appointmentId}/reschedule-request`)
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ newSlotId: slotB });
    assert.equal(requestRes.status, 201);
    const requestId = requestRes.body.requestId;

    const approveRes = await request(app)
      .patch(`/api/v1/reception/reschedule-requests/${requestId}`)
      .set('Authorization', `Bearer ${receptionToken}`)
      .send({ status: 'Approved' });
    assert.equal(approveRes.status, 200);

    const updatedAppt = repo.appointments.find((a) => a.appointmentId === appointmentId);
    assert.ok(updatedAppt);
    assert.equal(updatedAppt.slotId, slotB);
    assert.equal(updatedAppt.status, 'Approved');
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

  it('reception rejects a reschedule request with a reason', async () => {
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
      staffFacilityResolver,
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
      .patch(`/api/v1/reception/reschedule-requests/${requestId}`)
      .set('Authorization', `Bearer ${receptionToken}`)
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
      const pushProvider = new MockPushProvider();
      const webhookSecret = 'whsec_booking';
      const chapa = new ChapaTestPaymentProvider(
        {
          secretKey: 'CHAPA_TEST_booking',
          webhookSecret,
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
              json: async () => ({
                status: 'success',
                data: {
                  checkout_url: 'https://checkout.chapa.global/test/booking',
                },
              }),
            };
          }
          const _parts = url.split('/');
          const txRef = decodeURIComponent(_parts[_parts.length - 2] ?? '');
          return {
            ok: true,
            status: 200,
            json: async () => ({
              status: 'success',
              data: {
                merchant_reference: txRef,
                chapa_reference: 'CH-BOOK',
                amount: 50000,
                currency: 'ETB',
                status: 'success',
                mode: 'test',
              },
            }),
          };
        }
      );
      const app = createApp({
        appointmentRepo: repo,
        staffFacilityResolver,
        paymentRepo,
        pushProvider,
        notificationRepo: new FakeNotificationRepo(),
        paymentGateways: { CHAPA: chapa, TELEBIRR: chapa, CBE_BIRR: chapa },
      });
      return { repo, paymentRepo, app, pushProvider, webhookSecret };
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

    it('treats a repeated succeeded webhook as idempotent', async () => {
      const slotId = '34343434-3434-3434-3434-343434343434';
      const { app, paymentRepo, webhookSecret, repo } = setup(slotId);
      repo.slots.get(slotId)!.approvalPolicy = 'AUTO_CONFIRM';
      const booked = await book(app, slotId);
      const appointmentId = booked.body.appointmentId;

      const initiated = await request(app)
        .post('/api/v1/payments/chapa/initialize')
        .set('Authorization', `Bearer ${patientToken}`)
        .send({ appointmentId });
      assert.equal(initiated.status, 201);
      assert.equal(
        initiated.body.checkoutUrl,
        'https://checkout.chapa.global/test/booking'
      );

      const payload = JSON.stringify({
        event: 'charge.success',
        tx_ref: initiated.body.txRef,
        status: 'success',
      });
      const signature = signPayload(payload, webhookSecret);
      const postWebhook = () =>
        request(app)
          .post('/api/v1/payments/chapa/webhook')
          .set('Content-Type', 'application/json')
          .set('x-chapa-signature', signature)
          .send(payload);
      const first = await postWebhook();
      assert.equal(first.status, 200, JSON.stringify(first.body));
      const second = await postWebhook();
      assert.equal(second.status, 200, JSON.stringify(second.body));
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

    it('confirms on reception approval when no deposit is required and sends a QR notification', async () => {
      const slotId = '78787878-7878-7878-7878-787878787878';
      const { app, paymentRepo, pushProvider } = setup(slotId);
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

      const approved = await request(app)
        .patch(`/api/v1/reception/appointments/${appointmentId}/approve`)
        .set('Authorization', `Bearer ${receptionToken}`);
      assert.equal(approved.status, 200);
      assert.equal(approved.body.status, 'Confirmed');
      assert.ok(approved.body.qrTokenHash);

      const patientNotifies = pushProvider.sent.filter(
        (n) => n.userId === '33333333-3333-3333-3333-333333333333'
      );
      assert.ok(
        patientNotifies.some((n) => n.title === 'Appointment approved')
      );
      assert.ok(
        patientNotifies.some((n) => n.title === 'Appointment QR code ready'),
        `Expected a separate QR-ready notification, got: ${JSON.stringify(patientNotifies)}`
      );
    });

    it('returns 404 for a Chapa callback with an unknown transaction reference', async () => {
      const slotId = '90909090-9090-9090-9090-909090909090';
      const { app } = setup(slotId);
      const res = await request(app).get(
        '/api/v1/payments/chapa/callback?trx_ref=mc-test-unknown'
      );
      assert.equal(res.status, 404);
      assert.equal(res.body.code, 'PAYMENT_NOT_FOUND');
    });
  });
});

describe('Waitlist offers on confirmed cancellation', () => {
  const doctorId = '11111111-1111-1111-1111-111111111111';
  const facilityId = '22222222-2222-2222-2222-222222222222';
  const ownerId = '33333333-3333-3333-3333-333333333333';
  const waiter1Id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  const waiter2Id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
  const slotId = '55555555-5555-5555-5555-555555555555';
  const appointmentId = '66666666-6666-4666-8666-666666666666';

  const tokenFor = (sub: string, email: string) =>
    signAccessToken({ sub, role: 'PATIENT', email });
  const ownerToken = tokenFor(ownerId, 'owner@mediconnect.et');
  const waiter1Token = tokenFor(waiter1Id, 'waiter1@mediconnect.et');
  const waiter2Token = tokenFor(waiter2Id, 'waiter2@mediconnect.et');

  function eatDateTime(d: Date) {
    const eat = new Date(d.getTime() + 3 * 3600_000);
    return {
      date: eat.toISOString().slice(0, 10),
      time: eat.toISOString().slice(11, 16),
    };
  }

  function setup() {
    const repo = new InMemoryAppointmentRepository();
    const waitlist = new InMemoryWaitlistRepository(repo);
    const notifications = new CapturingNotificationRepository();
    const push = new MockPushProvider();
    const app = createApp({
      appointmentRepo: repo,
      waitlistRepo: waitlist,
      notificationRepo: notifications,
      pushProvider: push,
    });

    const slotStartUtc = new Date(Date.now() + 48 * 3600_000);
    const slotEndUtc = new Date(slotStartUtc.getTime() + 30 * 60_000);
    repo.slots.set(slotId, {
      slotId,
      doctorId,
      facilityId,
      approvalPolicy: 'AUTO_CONFIRM',
      slotStartUtc,
      slotEndUtc,
      status: 'BOOKED',
    });
    const { date, time } = eatDateTime(slotStartUtc);
    const { time: endTime } = eatDateTime(slotEndUtc);
    repo.appointments.push({
      appointmentId,
      patientId: ownerId,
      doctorId,
      facilityId,
      slotId,
      referenceCode: 'MC-OWNER1',
      idempotencyKey: crypto.randomUUID(),
      appointmentDate: date,
      startTime: time,
      endTime,
      visitType: 'INITIAL',
      reasonForVisit: null,
      rejectionReason: null,
      status: 'Confirmed',
      qrTokenHash: 'owner-qr-hash',
      createdAt: new Date(),
    });
    return { app, repo, waitlist, notifications, push };
  }

  async function join(app: ReturnType<typeof createApp>, token: string) {
    const res = await request(app)
      .post('/api/v1/waitlist')
      .set('Authorization', `Bearer ${token}`)
      .send({ doctorId, facilityId, visitType: 'INITIAL' });
    assert.equal(res.status, 201);
    return res.body;
  }

  async function cancelConfirmed(app: ReturnType<typeof createApp>) {
    const res = await request(app)
      .patch(`/api/v1/appointments/${appointmentId}/cancel`)
      .set('Authorization', `Bearer ${ownerToken}`)
      .send({});
    assert.equal(res.status, 200);
    assert.equal(res.body.status, 'Cancelled');
    return res;
  }

  it('offers a cancelled Confirmed slot to the first waiter and holds it BOOKED', async () => {
    const { app, repo, waitlist, push } = setup();
    const first = await join(app, waiter1Token);
    const second = await join(app, waiter2Token);
    assert.equal(first.status, 'Waiting');

    // Re-joining is idempotent and returns the same active entry.
    const rejoined = await join(app, waiter1Token);
    assert.equal(rejoined.waitlistId, first.waitlistId);

    await cancelConfirmed(app);

    const firstEntry = waitlist.entries.find((e) => e.waitlistId === first.waitlistId);
    const secondEntry = waitlist.entries.find((e) => e.waitlistId === second.waitlistId);
    assert.equal(firstEntry?.status, 'Offered');
    assert.equal(firstEntry?.slotId, slotId);
    assert.ok(firstEntry?.offerExpiresAt && firstEntry.offerExpiresAt.getTime() > Date.now());
    assert.equal(secondEntry?.status, 'Waiting');
    // Held, not reopened: nobody else can book it while the offer is live.
    assert.equal(repo.slots.get(slotId)?.status, 'BOOKED');

    const offeredPush = push.sent.find((s) => s.userId === waiter1Id);
    assert.ok(offeredPush);
    assert.equal(offeredPush.title, 'Appointment slot available');

    const blocked = await request(app)
      .post('/api/v1/appointments')
      .set('Authorization', `Bearer ${waiter2Token}`)
      .send({
        doctorId,
        facilityId,
        slotId,
        idempotencyKey: crypto.randomUUID(),
        visitType: 'INITIAL',
      });
    assert.equal(blocked.status, 409);
  });

  it('decline cascades to the next waiter and accept books a Pending appointment', async () => {
    const { app, repo, waitlist, push } = setup();
    const first = await join(app, waiter1Token);
    const second = await join(app, waiter2Token);
    await cancelConfirmed(app);

    const declined = await request(app)
      .post(`/api/v1/waitlist/${first.waitlistId}/decline`)
      .set('Authorization', `Bearer ${waiter1Token}`)
      .send({});
    assert.equal(declined.status, 200);
    assert.equal(declined.body.status, 'Declined');
    assert.equal(
      waitlist.entries.find((e) => e.waitlistId === second.waitlistId)?.status,
      'Offered'
    );
    assert.ok(push.sent.some((s) => s.userId === waiter2Id));
    assert.equal(repo.slots.get(slotId)?.status, 'BOOKED');

    const accepted = await request(app)
      .post(`/api/v1/waitlist/${second.waitlistId}/accept`)
      .set('Authorization', `Bearer ${waiter2Token}`)
      .send({});
    assert.equal(accepted.status, 201);
    assert.equal(accepted.body.entry.status, 'Accepted');
    assert.equal(accepted.body.appointment.status, 'Pending');
    assert.equal(accepted.body.appointment.slotId, slotId);
    assert.equal(accepted.body.appointment.patientId, waiter2Id);
    assert.equal(repo.slots.get(slotId)?.status, 'BOOKED');
    assert.ok(
      push.sent.some(
        (s) => s.userId === waiter2Id && s.title === 'Appointment requested'
      )
    );

    const again = await request(app)
      .post(`/api/v1/waitlist/${second.waitlistId}/accept`)
      .set('Authorization', `Bearer ${waiter2Token}`)
      .send({});
    assert.equal(again.status, 409);
  });

  it('expired accept returns 409 and cascades to the next waiter', async () => {
    const { app, repo, waitlist } = setup();
    const first = await join(app, waiter1Token);
    const second = await join(app, waiter2Token);
    await cancelConfirmed(app);

    const firstEntry = waitlist.entries.find((e) => e.waitlistId === first.waitlistId);
    assert.ok(firstEntry);
    firstEntry!.offerExpiresAt = new Date(Date.now() - 1000);

    const res = await request(app)
      .post(`/api/v1/waitlist/${first.waitlistId}/accept`)
      .set('Authorization', `Bearer ${waiter1Token}`)
      .send({});
    assert.equal(res.status, 409);
    assert.equal(res.body.code, 'WAITLIST_OFFER_EXPIRED');
    assert.equal(firstEntry!.status, 'Expired');
    assert.equal(
      waitlist.entries.find((e) => e.waitlistId === second.waitlistId)?.status,
      'Offered'
    );
    assert.equal(repo.slots.get(slotId)?.status, 'BOOKED');
  });

  it('releases the slot AVAILABLE when nobody is waiting', async () => {
    const { app, repo } = setup();
    await cancelConfirmed(app);
    assert.equal(repo.slots.get(slotId)?.status, 'AVAILABLE');
  });

  it('leaving the waitlist removes the patient from the offer cascade', async () => {
    const { app, repo, waitlist } = setup();
    const first = await join(app, waiter1Token);
    const second = await join(app, waiter2Token);

    const left = await request(app)
      .delete(`/api/v1/waitlist/${first.waitlistId}`)
      .set('Authorization', `Bearer ${waiter1Token}`);
    assert.equal(left.status, 200);
    assert.equal(left.body.status, 'Cancelled');

    await cancelConfirmed(app);
    assert.equal(firstEntryStatus(waitlist, first.waitlistId), 'Cancelled');
    assert.equal(firstEntryStatus(waitlist, second.waitlistId), 'Offered');
    assert.equal(repo.slots.get(slotId)?.status, 'BOOKED');
  });

  function firstEntryStatus(
    waitlist: InMemoryWaitlistRepository,
    waitlistId: string
  ) {
    return waitlist.entries.find((e) => e.waitlistId === waitlistId)?.status;
  }
});
