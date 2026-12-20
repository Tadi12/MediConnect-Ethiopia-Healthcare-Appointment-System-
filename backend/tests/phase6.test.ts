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
  DeliveryStatus,
  NotificationChannel,
  NotificationRecord,
  NotificationRepository,
  NotificationService,
  PushProvider,
} from '../src/services/notification.service';
import {
  FacilitySummaryReport,
  ReportRepository,
} from '../src/services/report.service';
import { signAccessToken } from '../src/utils/crypto';

class InMemoryNotificationRepository implements NotificationRepository {
  public records: NotificationRecord[] = [];

  async create(input: {
    recipientUserId: string;
    appointmentId?: string | null;
    titleEn: string;
    titleAm: string;
    bodyEn: string;
    bodyAm: string;
    channel: NotificationChannel;
  }): Promise<NotificationRecord> {
    const rec: NotificationRecord = {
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
    this.records.push(rec);
    return rec;
  }

  async updateDelivery(
    notificationId: string,
    status: DeliveryStatus,
    retryCount: number
  ): Promise<void> {
    const rec = this.records.find((r) => r.notificationId === notificationId);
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

  async markRead(notificationId: string, userId: string): Promise<boolean> {
    const rec = this.records.find(
      (r) => r.notificationId === notificationId && r.recipientUserId === userId
    );
    if (!rec) return false;
    rec.isRead = true;
    return true;
  }
}

class FlakyPushProvider implements PushProvider {
  public attempts = 0;
  async sendPush(): Promise<void> {
    this.attempts += 1;
    if (this.attempts < 3) {
      throw new Error('Transient FCM error');
    }
  }
}

class InMemorySyncAppointmentRepo implements AppointmentRepository {
  public slots = new Map<
    string,
    { status: 'AVAILABLE' | 'BOOKED'; slotStartUtc: Date; slotEndUtc: Date }
  >();
  public appointments: AppointmentRecord[] = [];

  async findById(id: string) {
    return this.appointments.find((a) => a.appointmentId === id) || null;
  }
  async findByIdempotencyKey(key: string) {
    return this.appointments.find((a) => a.idempotencyKey === key) || null;
  }
  async findPatientIdByUserId(userId: string) {
    return userId;
  }
  async listMyAppointments(input: { userId: string }) {
    const items = this.appointments.filter((a) => a.patientId === input.userId);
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
  ) {
    const dup = await this.findByIdempotencyKey(input.idempotencyKey);
    if (dup) return { appointment: dup, deduplicated: true };

    const slot = this.slots.get(input.slotId);
    if (!slot || slot.status !== 'AVAILABLE') {
      throw new Error('SLOT_UNAVAILABLE');
    }
    const outcome = resolveOutcome({
      approvalPolicy: 'AUTO_CONFIRM',
      slotStartUtc: slot.slotStartUtc,
      slotEndUtc: slot.slotEndUtc,
    });
    slot.status = 'BOOKED';
    const appt: AppointmentRecord = {
      appointmentId: crypto.randomUUID(),
      patientId: input.patientId,
      doctorId: input.doctorId,
      facilityId: input.facilityId,
      slotId: input.slotId,
      referenceCode: outcome.referenceCode,
      idempotencyKey: input.idempotencyKey,
      appointmentDate: '2026-12-08',
      startTime: '09:00',
      endTime: '09:30',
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
  async updateStatus(): Promise<AppointmentRecord | null> {
    return null;
  }
  async rescheduleAtomically(): Promise<AppointmentRecord> {
    throw new Error('Not used');
  }
  async expirePendingBefore(): Promise<number> {
    return 0;
  }
  async createReview(): Promise<ReviewRecord> {
    throw new Error('Not used');
  }
  async getFacilityCancelWindowHours(): Promise<number> {
    return 2;
  }
  async getFacilityNoShowPolicy(): Promise<{
    threshold: number | null;
    windowHours: number | null;
  }> {
    return { threshold: null, windowHours: null };
  }
  async findNoShowCooldownUntil(): Promise<Date | null> {
    return null;
  }
}

class InMemoryReportRepo implements ReportRepository {
  public exportAudits: { actorUserId: string; format: string }[] = [];

  async getFacilitySummary(facilityId: string): Promise<FacilitySummaryReport> {
    return {
      facilityId,
      totalBookings: 10,
      confirmedCount: 8,
      checkedInCount: 7,
      completedCount: 6,
      missedCount: 1,
      cancelledCount: 2,
      approvalRatePct: 80,
      checkInRatePct: 87.5,
      noShowRatePct: 12.5,
    };
  }

  async logExportAudit(input: {
    actorUserId: string;
    facilityId: string;
    format: 'csv' | 'pdf';
  }): Promise<void> {
    this.exportAudits.push({
      actorUserId: input.actorUserId,
      format: input.format,
    });
  }
}

describe('Phase 6: Notifications, Offline Sync & Reporting', () => {
  const patientId = '11111111-1111-1111-1111-111111111111';
  const patientToken = signAccessToken({
    sub: patientId,
    role: 'PATIENT',
    email: 'patient@mediconnect.et',
  });
  const facAdminToken = signAccessToken({
    sub: '22222222-2222-2222-2222-222222222222',
    role: 'FACILITY_ADMIN',
    email: 'admin@clinic.et',
  });

  it('retries failed FCM push up to 3 times and supports localized in-app inbox', async () => {
    const repo = new InMemoryNotificationRepository();
    const flakyPush = new FlakyPushProvider();
    const service = new NotificationService(repo, flakyPush);

    const dispatched = await service.dispatch({
      recipientUserId: patientId,
      titleEn: 'Appointment Confirmed',
      titleAm: 'ቀጠሮ ተረጋግጧል',
      bodyEn: 'Your visit is confirmed.',
      bodyAm: 'ቀጠሮዎ ተረጋግጧል።',
      preferredLang: 'am',
    });

    assert.equal(dispatched.deliveryStatus, 'SENT');
    assert.equal(dispatched.retryCount, 3);

    const app = createApp({ notificationRepo: repo });
    const inboxRes = await request(app)
      .get('/api/v1/notifications?unreadOnly=true')
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(inboxRes.status, 200);
    assert.equal(inboxRes.body.items.length, 1);

    const readRes = await request(app)
      .patch(`/api/v1/notifications/${dispatched.notificationId}/read`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(readRes.status, 200);
    assert.equal(readRes.body.updated, true);
  });

  it('processes offline sync FIFO with idempotency, Server-Wins conflicts, and delta pull', async () => {
    const apptRepo = new InMemorySyncAppointmentRepo();
    const slotA = '33333333-3333-3333-3333-333333333333';
    const slotBooked = '44444444-4444-4444-4444-444444444444';

    apptRepo.slots.set(slotA, {
      status: 'AVAILABLE',
      slotStartUtc: new Date(Date.now() + 3600_000),
      slotEndUtc: new Date(Date.now() + 5400_000),
    });
    apptRepo.slots.set(slotBooked, {
      status: 'BOOKED',
      slotStartUtc: new Date(Date.now() + 7200_000),
      slotEndUtc: new Date(Date.now() + 9000_000),
    });

    const app = createApp({ appointmentRepo: apptRepo });
    const key1 = crypto.randomUUID();
    const key2 = crypto.randomUUID();

    const pushRes = await request(app)
      .post('/api/v1/sync/push')
      .set('Authorization', `Bearer ${patientToken}`)
      .send({
        items: [
          {
            id: key1,
            actionType: 'BOOKING_DRAFT',
            payload: {
              doctorId: crypto.randomUUID(),
              facilityId: crypto.randomUUID(),
              slotId: slotA,
            },
          },
          {
            id: key2,
            actionType: 'BOOKING_DRAFT',
            payload: {
              doctorId: crypto.randomUUID(),
              facilityId: crypto.randomUUID(),
              slotId: slotBooked,
            },
          },
        ],
      });

    assert.equal(pushRes.status, 200);
    assert.equal(pushRes.body.results[0].status, 'APPLIED');
    assert.equal(pushRes.body.results[1].status, 'CONFLICT');

    // Re-sending key1 returns ALREADY_APPLIED
    const retryPush = await request(app)
      .post('/api/v1/sync/push')
      .set('Authorization', `Bearer ${patientToken}`)
      .send({
        items: [
          {
            id: key1,
            actionType: 'BOOKING_DRAFT',
            payload: {
              doctorId: crypto.randomUUID(),
              facilityId: crypto.randomUUID(),
              slotId: slotA,
            },
          },
        ],
      });
    assert.equal(retryPush.body.results[0].status, 'ALREADY_APPLIED');

    // Delta pull returns the synced appointment
    const pullRes = await request(app)
      .get('/api/v1/sync/pull')
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(pullRes.status, 200);
    assert.equal(pullRes.body.appointments.length, 1);
  });

  it('returns facility summary, exports CSV/PDF with audit logs, and enforces RBAC', async () => {
    const reportRepo = new InMemoryReportRepo();
    const facId = '55555555-5555-5555-5555-555555555555';
    const otherFacId = '66666666-6666-6666-6666-666666666666';
    const facAdminId = '22222222-2222-2222-2222-222222222222';
    const systemAdminToken = signAccessToken({
      sub: '77777777-7777-7777-7777-777777777777',
      role: 'SYSTEM_ADMIN',
      email: 'sysadmin@mediconnect.et',
    });
    const unassignedAdminToken = signAccessToken({
      sub: '88888888-8888-8888-8888-888888888888',
      role: 'FACILITY_ADMIN',
      email: 'unassigned@clinic.et',
    });
    const app = createApp({
      reportRepo,
      staffFacilityResolver: async (userId) =>
        userId === facAdminId ? facId : null,
    });

    // Patient cannot access facility reports (403)
    const forbidden = await request(app)
      .get(`/api/v1/reports/facility/${facId}/summary`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(forbidden.status, 403);

    const summaryRes = await request(app)
      .get(`/api/v1/reports/facility/${facId}/summary`)
      .set('Authorization', `Bearer ${facAdminToken}`);
    assert.equal(summaryRes.status, 200);
    assert.equal(summaryRes.body.totalBookings, 10);

    const csvRes = await request(app)
      .get(`/api/v1/reports/facility/${facId}/export?format=csv`)
      .set('Authorization', `Bearer ${facAdminToken}`);
    assert.equal(csvRes.status, 200);
    assert.match(csvRes.text, /facilityId,totalBookings/);

    const pdfRes = await request(app)
      .get(`/api/v1/reports/facility/${facId}/export?format=pdf`)
      .set('Authorization', `Bearer ${facAdminToken}`);
    assert.equal(pdfRes.status, 200);
    assert.equal(pdfRes.headers['content-type'], 'application/pdf');
    assert.equal(reportRepo.exportAudits.length, 2);

    // FACILITY_ADMIN cannot view or export another facility's report
    const foreignSummary = await request(app)
      .get(`/api/v1/reports/facility/${otherFacId}/summary`)
      .set('Authorization', `Bearer ${facAdminToken}`);
    assert.equal(foreignSummary.status, 403);
    assert.equal(foreignSummary.body.code, 'FORBIDDEN_FACILITY');

    const foreignExport = await request(app)
      .get(`/api/v1/reports/facility/${otherFacId}/export?format=csv`)
      .set('Authorization', `Bearer ${facAdminToken}`);
    assert.equal(foreignExport.status, 403);
    assert.equal(reportRepo.exportAudits.length, 2);

    // FACILITY_ADMIN without a facility assignment is denied
    const unassigned = await request(app)
      .get(`/api/v1/reports/facility/${facId}/summary`)
      .set('Authorization', `Bearer ${unassignedAdminToken}`);
    assert.equal(unassigned.status, 403);
    assert.equal(unassigned.body.code, 'NO_FACILITY_ASSIGNMENT');

    // SYSTEM_ADMIN can access and export any facility
    const systemSummary = await request(app)
      .get(`/api/v1/reports/facility/${otherFacId}/summary`)
      .set('Authorization', `Bearer ${systemAdminToken}`);
    assert.equal(systemSummary.status, 200);
    assert.equal(systemSummary.body.facilityId, otherFacId);

    const systemExport = await request(app)
      .get(`/api/v1/reports/facility/${otherFacId}/export?format=csv`)
      .set('Authorization', `Bearer ${systemAdminToken}`);
    assert.equal(systemExport.status, 200);
    assert.equal(reportRepo.exportAudits.length, 3);
  });
});
