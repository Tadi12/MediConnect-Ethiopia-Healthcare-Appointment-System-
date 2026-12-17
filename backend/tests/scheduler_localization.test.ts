import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  ReminderAppointmentRecord,
  ReminderKind,
} from '../src/repositories/appointment.repository';
import {
  NotificationRecord,
  NotificationRepository,
  NotificationService,
  PushProvider,
} from '../src/services/notification.service';
import {
  SchedulerAppointmentRepository,
  SchedulerService,
} from '../src/services/scheduler.service';

class StubPushProvider implements PushProvider {
  public readonly sent: Array<{ userId: string; title: string; body: string }> =
    [];

  async sendPush(input: {
    userId: string;
    title: string;
    body: string;
  }): Promise<void> {
    this.sent.push(input);
  }
}

class InMemoryNotificationRepo implements NotificationRepository {
  async create(input: {
    recipientUserId: string;
    appointmentId?: string | null;
    titleEn: string;
    titleAm: string;
    bodyEn: string;
    bodyAm: string;
    channel: 'FCM' | 'IN_APP' | 'EMAIL' | 'SMS';
  }): Promise<NotificationRecord> {
    return {
      notificationId: 'notif-1',
      recipientUserId: input.recipientUserId,
      appointmentId: input.appointmentId ?? null,
      titleEn: input.titleEn,
      titleAm: input.titleAm,
      bodyEn: input.bodyEn,
      bodyAm: input.bodyAm,
      channel: input.channel,
      deliveryStatus: 'PENDING',
      retryCount: 0,
      isRead: false,
      sentAt: null,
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

describe('SchedulerService 4-language reminder localization', () => {
  it('dispatches push reminders in Afaan Oromo (om) and Tigrigna (ti)', async () => {
    const push = new StubPushProvider();
    const notifications = new NotificationService(
      new InMemoryNotificationRepo(),
      push
    );
    const now = new Date('2026-12-17T06:00:00.000Z');
    const due: ReminderAppointmentRecord[] = [
      {
        appointmentId: 'appt-om',
        referenceCode: 'MC-OM1',
        patientUserId: 'user-om',
        patientName: 'Bontu',
        preferredLang: 'om',
        doctorName: 'Dr. Tola',
        facilityName: 'Adama Hospital',
        slotStartUtc: new Date('2026-12-18T06:00:00.000Z'),
      },
      {
        appointmentId: 'appt-ti',
        referenceCode: 'MC-TI1',
        patientUserId: 'user-ti',
        patientName: 'Hagos',
        preferredLang: 'ti',
        doctorName: 'Dr. Berhe',
        facilityName: 'Ayder Hospital',
        slotStartUtc: new Date('2026-12-18T06:00:00.000Z'),
      },
    ];

    const repo: SchedulerAppointmentRepository = {
      async expirePendingNow() {
        return 0;
      },
      async markConfirmedAsMissed() {
        return 0;
      },
      async listDueReminders(input: {
        fromUtc: Date;
        toUtc: Date;
        kind: ReminderKind;
      }) {
        return input.kind === '24h' ? due : [];
      },
      async markReminderSent() {},
    };

    const scheduler = new SchedulerService(repo, notifications, {
      now: () => now,
    });
    const res = await scheduler.runJobsOnce();
    assert.equal(res.reminders24h, 2);

    const omMsg = push.sent.find((m) => m.userId === 'user-om');
    const tiMsg = push.sent.find((m) => m.userId === 'user-ti');
    assert.equal(omMsg?.title, 'Beellama boru');
    assert.match(omMsg?.body ?? '', /Yaadachiisa:/);
    assert.equal(tiMsg?.title, 'ቆጸራ ጽባሕ');
    assert.match(tiMsg?.body ?? '', /መዘኻኸሪ፦/);
  });
});
