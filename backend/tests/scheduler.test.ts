import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import {
  ReminderAppointmentRecord,
  ReminderKind,
} from '../src/repositories/appointment.repository';
import {
  MockPushProvider,
  NotificationRecord,
  NotificationRepository,
  NotificationService,
} from '../src/services/notification.service';
import {
  SchedulerAppointmentRepository,
  SchedulerService,
} from '../src/services/scheduler.service';
import {
  AcceptOfferResult,
  CancelAndOfferResult,
  OfferTransitionResult,
  WaitlistEntryDetail,
  WaitlistEntryRecord,
  WaitlistRepository,
} from '../src/repositories/waitlist.repository';

const HOUR_MS = 3600_000;
// 2026-12-15T08:00:00Z == 11:00 EAT
const NOW = new Date('2026-12-15T08:00:00.000Z');

interface FakeEntry {
  record: ReminderAppointmentRecord;
  reminder24hSent: boolean;
  reminder2hSent: boolean;
}

class FakeSchedulerRepo implements SchedulerAppointmentRepository {
  entries = new Map<string, FakeEntry>();
  expiredCount = 0;
  missedCount = 0;
  lastGraceMinutes: number | null = null;

  seed(record: ReminderAppointmentRecord) {
    this.entries.set(record.appointmentId, {
      record,
      reminder24hSent: false,
      reminder2hSent: false,
    });
  }

  async expirePendingNow(): Promise<number> {
    return this.expiredCount;
  }

  async markConfirmedAsMissed(graceMinutes: number): Promise<number> {
    this.lastGraceMinutes = graceMinutes;
    return this.missedCount;
  }

  async listDueReminders(input: {
    fromUtc: Date;
    toUtc: Date;
    kind: ReminderKind;
  }): Promise<ReminderAppointmentRecord[]> {
    return [...this.entries.values()]
      .filter((entry) => {
        const sent =
          input.kind === '24h' ? entry.reminder24hSent : entry.reminder2hSent;
        return (
          !sent &&
          entry.record.slotStartUtc > input.fromUtc &&
          entry.record.slotStartUtc <= input.toUtc
        );
      })
      .map((entry) => entry.record);
  }

  async markReminderSent(
    appointmentId: string,
    kind: ReminderKind
  ): Promise<void> {
    const entry = this.entries.get(appointmentId);
    if (!entry) return;
    if (kind === '24h') entry.reminder24hSent = true;
    else entry.reminder2hSent = true;
  }
}

class FakeNotificationRepository implements NotificationRepository {
  records: NotificationRecord[] = [];
  private seq = 0;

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
      notificationId: `n-${++this.seq}`,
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

  async updateDelivery(
    notificationId: string,
    status: NotificationRecord['deliveryStatus'],
    retryCount: number
  ): Promise<void> {
    const record = this.records.find(
      (r) => r.notificationId === notificationId
    );
    if (!record) return;
    record.deliveryStatus = status;
    record.retryCount = retryCount;
    if (status === 'SENT') record.sentAt = new Date();
  }

  async listByUser(
    userId: string,
    unreadOnly: boolean
  ): Promise<NotificationRecord[]> {
    return this.records.filter(
      (r) => r.recipientUserId === userId && (!unreadOnly || !r.isRead)
    );
  }

  async markRead(notificationId: string, userId: string): Promise<boolean> {
    const record = this.records.find(
      (r) => r.notificationId === notificationId && r.recipientUserId === userId
    );
    if (!record) return false;
    record.isRead = true;
    return true;
  }
}

function makeAppt(
  overrides: Partial<ReminderAppointmentRecord> = {}
): ReminderAppointmentRecord {
  return {
    appointmentId: 'appt-1',
    referenceCode: 'MC-ABCD1234',
    patientUserId: 'user-1',
    patientName: 'Abebe Kebede',
    preferredLang: 'en',
    doctorName: 'Dr. Sara Tesfaye',
    facilityName: 'Tikur Anbessa Hospital',
    slotStartUtc: new Date(NOW.getTime() + 20 * HOUR_MS),
    ...overrides,
  };
}

function setup(
  options: { missedGraceMinutes?: number; waitlistRepo?: WaitlistRepository } = {}
) {
  const repo = new FakeSchedulerRepo();
  const notificationRepo = new FakeNotificationRepository();
  const push = new MockPushProvider();
  const notifications = new NotificationService(notificationRepo, push);
  const scheduler = new SchedulerService(
    repo,
    notifications,
    {
      now: () => new Date(NOW.getTime()),
      missedGraceMinutes: options.missedGraceMinutes,
    },
    options.waitlistRepo
  );
  return { repo, notificationRepo, push, scheduler };
}

class FakeWaitlistRepo implements WaitlistRepository {
  entries: WaitlistEntryRecord[] = [];
  slotStartUtc = new Date(NOW.getTime() + 48 * HOUR_MS);
  slotEndUtc = new Date(NOW.getTime() + 48 * HOUR_MS + 30 * 60_000);

  async listExpiredOffers(now: Date): Promise<WaitlistEntryRecord[]> {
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
    const now = input.now ?? new Date(NOW.getTime());
    const entry = this.entries.find((e) => e.waitlistId === input.waitlistId);
    if (!entry || entry.status !== 'Offered' || !entry.offerExpiresAt) return null;
    if (entry.offerExpiresAt.getTime() > now.getTime()) return null;
    entry.status = 'Expired';
    entry.respondedAt = now;
    const next = this.entries.find(
      (e) => e.status === 'Waiting' && e.doctorId === entry.doctorId
    );
    if (!next) return { entry: { ...entry }, nextOffer: null };
    const ttl = (input.offerTtlMinutes ?? 30) * 60_000;
    const expiresAt = new Date(
      Math.min(now.getTime() + ttl, this.slotStartUtc.getTime() - 15 * 60_000)
    );
    next.status = 'Offered';
    next.slotId = entry.slotId;
    next.offeredAt = now;
    next.offerExpiresAt = expiresAt;
    return {
      entry: { ...entry },
      nextOffer: {
        entry: { ...next },
        patientId: next.patientId,
        patientUserId: next.patientId,
        doctorId: next.doctorId,
        facilityId: next.facilityId,
        slotId: entry.slotId ?? '',
        slotStartUtc: this.slotStartUtc,
        slotEndUtc: this.slotEndUtc,
        doctorName: 'Dr. Sara Tesfaye',
        facilityName: 'Tikur Anbessa Hospital',
        expiresAt,
      },
    };
  }

  async join(): Promise<never> { throw new Error('not used'); }
  async findActiveByPatientAndDoctor(): Promise<never> { throw new Error('not used'); }
  async listByPatient(): Promise<WaitlistEntryDetail[]> { return []; }
  async getById(): Promise<null> { return null; }
  async cancelConfirmedAndOfferNext(): Promise<CancelAndOfferResult> { throw new Error('not used'); }
  async declineOffer(): Promise<never> { throw new Error('not used'); }
  async leaveWaitlist(): Promise<never> { throw new Error('not used'); }
  async acceptOffer(): Promise<AcceptOfferResult> { throw new Error('not used'); }
}

function makeWaitlistEntry(
  overrides: Partial<WaitlistEntryRecord> = {}
): WaitlistEntryRecord {
  const now = new Date(NOW.getTime());
  return {
    waitlistId: 'wl-1',
    doctorId: 'doctor-1',
    facilityId: 'facility-1',
    patientId: 'patient-1',
    status: 'Waiting',
    visitType: 'INITIAL',
    reasonForVisit: null,
    slotId: null,
    appointmentId: null,
    offeredAt: null,
    offerExpiresAt: null,
    respondedAt: null,
    createdAt: now,
    updatedAt: now,
    ...overrides,
  };
}

describe('SchedulerService', () => {
  it('expires pending requests and marks confirmed visits missed', async () => {
    const { repo, scheduler } = setup();
    repo.expiredCount = 2;
    repo.missedCount = 1;

    const result = await scheduler.runJobsOnce();

    assert.equal(result.expired, 2);
    assert.equal(result.missed, 1);
    assert.equal(repo.lastGraceMinutes, 30); // default grace period
  });

  it('honours a custom missed grace period', async () => {
    const { repo, scheduler } = setup({ missedGraceMinutes: 45 });
    await scheduler.runJobsOnce();
    assert.equal(repo.lastGraceMinutes, 45);
  });

  it('dispatches a 24h reminder once and never repeats it', async () => {
    const { repo, push, scheduler } = setup();
    repo.seed(makeAppt()); // 20h from now → inside (now+2h, now+24h]

    const first = await scheduler.runJobsOnce();
    assert.equal(first.reminders24h, 1);
    assert.equal(first.reminders2h, 0);
    assert.equal(push.sent.length, 1);
    assert.equal(push.sent[0].title, 'Appointment tomorrow');
    assert.match(push.sent[0].body, /MC-ABCD1234/);
    assert.match(push.sent[0].body, /Dr\. Sara Tesfaye/);
    assert.match(push.sent[0].body, /Tikur Anbessa Hospital/);
    // 2026-12-16T04:00Z == Dec 16, 7:00 AM EAT
    assert.match(push.sent[0].body, /Dec 16, 7:00 AM/);

    const second = await scheduler.runJobsOnce();
    assert.equal(second.reminders24h, 0);
    assert.equal(push.sent.length, 1); // deduped via sent-at flag
  });

  it('dispatches a 2h reminder for appointments starting soon', async () => {
    const { repo, push, scheduler } = setup();
    repo.seed(
      makeAppt({
        appointmentId: 'appt-soon',
        slotStartUtc: new Date(NOW.getTime() + 1 * HOUR_MS),
      })
    );

    const result = await scheduler.runJobsOnce();

    assert.equal(result.reminders2h, 1);
    assert.equal(result.reminders24h, 0);
    assert.equal(push.sent[0].title, 'Appointment soon');
    // 2026-12-15T09:00Z == Dec 15, 12:00 PM EAT
    assert.match(push.sent[0].body, /Dec 15, 12:00 PM/);
  });

  it('sends the Amharic variant to Amharic-preference patients', async () => {
    const { repo, push, scheduler } = setup();
    repo.seed(
      makeAppt({
        appointmentId: 'appt-am',
        preferredLang: 'am',
        slotStartUtc: new Date(NOW.getTime() + 1 * HOUR_MS),
      })
    );

    await scheduler.runJobsOnce();

    assert.equal(push.sent.length, 1);
    assert.equal(push.sent[0].title, 'ቀጠሮ በቅርቡ');
    assert.match(push.sent[0].body, /ማሳሰቢያ፦/);
  });

  it('does not remind for appointments outside both windows', async () => {
    const { repo, push, scheduler } = setup();
    repo.seed(
      makeAppt({
        appointmentId: 'appt-far',
        slotStartUtc: new Date(NOW.getTime() + 30 * HOUR_MS),
      })
    );

    const result = await scheduler.runJobsOnce();

    assert.equal(result.reminders24h, 0);
    assert.equal(result.reminders2h, 0);
    assert.equal(push.sent.length, 0);
  });

  it('continues when a job fails', async () => {
    const { repo, scheduler } = setup();
    repo.seed(makeAppt());
    const original = repo.expirePendingNow.bind(repo);
    repo.expirePendingNow = async () => {
      throw new Error('db down');
    };

    const result = await scheduler.runJobsOnce();

    assert.equal(result.expired, 0);
    assert.equal(result.reminders24h, 1); // later jobs still ran
    repo.expirePendingNow = original;
  });

  it('expires stale waitlist offers, cascades to the next patient, and notifies them', async () => {
    const waitlistRepo = new FakeWaitlistRepo();
    const slotId = 'slot-1';
    const expiredEntry = makeWaitlistEntry({
      waitlistId: 'wl-expired',
      patientId: 'patient-expired',
      status: 'Offered',
      slotId,
      offeredAt: new Date(NOW.getTime() - 31 * 60_000),
      offerExpiresAt: new Date(NOW.getTime() - 60_000),
    });
    const nextEntry = makeWaitlistEntry({
      waitlistId: 'wl-next',
      patientId: 'patient-next',
      status: 'Waiting',
      createdAt: new Date(NOW.getTime() - 30 * 60_000),
    });
    waitlistRepo.entries.push(expiredEntry, nextEntry);

    const { push, scheduler } = setup({ waitlistRepo });
    const result = await scheduler.runJobsOnce();

    assert.equal(result.waitlistOffersExpired, 1);
    assert.equal(result.waitlistOffersCreated, 1);
    assert.equal(expiredEntry.status, 'Expired');
    assert.equal(nextEntry.status, 'Offered');
    assert.equal(nextEntry.slotId, slotId);
    assert.equal(push.sent.length, 1);
    assert.equal(push.sent[0].userId, 'patient-next');
    assert.equal(push.sent[0].title, 'Appointment slot available');

    const second = await scheduler.runJobsOnce();
    assert.equal(second.waitlistOffersExpired, 0);
    assert.equal(second.waitlistOffersCreated, 0);
    assert.equal(push.sent.length, 1);
  });
});
