import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import request from 'supertest';
import { createApp } from '../src/app';
import { ReminderKind } from '../src/repositories/appointment.repository';
import {
  DeliveryStatus,
  NotificationChannel,
  NotificationRecord,
  NotificationRepository,
  NotificationService,
} from '../src/services/notification.service';
import { SchedulerService } from '../src/services/scheduler.service';
import {
  initSentry,
  isSentryEnabled,
  reportError,
  resetSentry,
} from '../src/services/sentry.service';
import { signAccessToken } from '../src/utils/crypto';

class ThrowingNotificationRepository implements NotificationRepository {
  async create(input: {
    recipientUserId: string;
    appointmentId?: string | null;
    titleEn: string;
    titleAm: string;
    bodyEn: string;
    bodyAm: string;
    channel: NotificationChannel;
  }): Promise<NotificationRecord> {
    throw new Error('unused');
  }

  async updateDelivery(
    _notificationId: string,
    _status: DeliveryStatus,
    _retryCount: number
  ): Promise<void> {}

  async listByUser(
    _userId: string,
    _unreadOnly: boolean
  ): Promise<NotificationRecord[]> {
    throw new Error('database connection lost');
  }

  async markRead(_notificationId: string, _userId: string): Promise<boolean> {
    return false;
  }
}

const USER_ID = '11111111-1111-1111-1111-111111111111';

describe('Sentry wrapper', () => {
  it('stays disabled without a DSN and reportError is a no-op', () => {
    resetSentry();
    assert.equal(initSentry({ dsn: '' }), false);
    assert.equal(isSentryEnabled(), false);
    assert.doesNotThrow(() => reportError(new Error('boom')));
  });

  it('ignores whitespace-only DSNs', () => {
    resetSentry();
    assert.equal(initSentry({ dsn: '   ' }), false);
    assert.equal(isSentryEnabled(), false);
  });

  it('forwards errors and context to the injected capture', () => {
    resetSentry();
    const captured: { error: unknown; context?: Record<string, unknown> }[] =
      [];
    const enabled = initSentry({
      captureException: (error, context) => {
        captured.push({ error, context });
      },
    });

    assert.equal(enabled, true);
    assert.equal(isSentryEnabled(), true);

    const err = new Error('kaboom');
    reportError(err, { job: 'test' });

    assert.equal(captured.length, 1);
    assert.equal(captured[0].error, err);
    assert.deepEqual(captured[0].context, { job: 'test' });
    resetSentry();
  });

  it('never throws even when the capture itself throws', () => {
    resetSentry();
    initSentry({
      captureException: () => {
        throw new Error('sentry down');
      },
    });
    assert.doesNotThrow(() => reportError(new Error('boom')));
    resetSentry();
  });
});

describe('Sentry capture in the Express error handler', () => {
  it('reports unhandled 500s but not expected 4xx errors', async () => {
    resetSentry();
    const captured: { error: unknown; context?: Record<string, unknown> }[] =
      [];
    initSentry({
      captureException: (error, context) => {
        captured.push({ error, context });
      },
    });

    const app = createApp({
      notificationRepo: new ThrowingNotificationRepository(),
    });
    const token = signAccessToken({
      sub: USER_ID,
      role: 'PATIENT',
      email: 'patient@mediconnect.et',
    });

    const unauthorized = await request(app).get('/api/v1/notifications');
    assert.equal(unauthorized.status, 401);
    assert.equal(captured.length, 0);

    const failed = await request(app)
      .get('/api/v1/notifications')
      .set('Authorization', `Bearer ${token}`);
    assert.equal(failed.status, 500);
    assert.equal(failed.body.error, 'Internal server error');
    assert.equal(captured.length, 1);
    assert.match(String((captured[0].error as Error).message), /database/);
    assert.equal(captured[0].context?.method, 'GET');
    assert.match(String(captured[0].context?.path), /notifications/);

    resetSentry();
  });
});

describe('Sentry capture in the scheduler', () => {
  it('reports failed jobs with their job context and keeps running', async () => {
    resetSentry();
    const captured: { error: unknown; context?: Record<string, unknown> }[] =
      [];
    initSentry({
      captureException: (error, context) => {
        captured.push({ error, context });
      },
    });

    const repo = {
      async expirePendingNow(): Promise<number> {
        throw new Error('db down');
      },
      async markConfirmedAsMissed(_graceMinutes: number): Promise<number> {
        return 0;
      },
      async listDueReminders(_input: {
        fromUtc: Date;
        toUtc: Date;
        kind: ReminderKind;
      }): Promise<never[]> {
        return [];
      },
      async markReminderSent(
        _appointmentId: string,
        _kind: ReminderKind
      ): Promise<void> {},
    };
    const notifications = {} as NotificationService;
    const scheduler = new SchedulerService(repo, notifications, {
      now: () => new Date('2026-12-15T08:00:00.000Z'),
    });

    const result = await scheduler.runJobsOnce();

    assert.equal(result.expired, 0);
    assert.equal(captured.length, 1);
    assert.deepEqual(captured[0].context, { job: 'expirePending' });

    resetSentry();
  });
});
