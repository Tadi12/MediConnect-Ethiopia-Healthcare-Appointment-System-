import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { describe, it } from 'node:test';
import request from 'supertest';
import { createApp } from '../src/app';
import {
  createPushProvider,
  DeliveryStatus,
  DeviceTokenStore,
  FcmPushProvider,
  FcmTransport,
  MockPushProvider,
  NoDeviceTokenError,
  NotificationChannel,
  NotificationRecord,
  NotificationRepository,
  NotificationService,
} from '../src/services/notification.service';
import { signAccessToken } from '../src/utils/crypto';

class FakeDeviceTokenStore implements DeviceTokenStore {
  tokens = new Map<string, string>();

  async setDeviceToken(userId: string, deviceToken: string | null) {
    if (deviceToken === null) this.tokens.delete(userId);
    else this.tokens.set(userId, deviceToken);
  }

  async getDeviceToken(userId: string): Promise<string | null> {
    return this.tokens.get(userId) ?? null;
  }
}

class FakeFcmTransport implements FcmTransport {
  sent: { deviceToken: string; title: string; body: string }[] = [];
  error: Error | null = null;

  async send(input: {
    deviceToken: string;
    title: string;
    body: string;
  }): Promise<void> {
    if (this.error) throw this.error;
    this.sent.push(input);
  }
}

class FakeNotificationRepository implements NotificationRepository {
  records: NotificationRecord[] = [];

  async create(input: {
    recipientUserId: string;
    appointmentId?: string | null;
    titleEn: string;
    titleAm: string;
    bodyEn: string;
    bodyAm: string;
    channel: NotificationChannel;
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

  async updateDelivery(
    notificationId: string,
    status: DeliveryStatus,
    retryCount: number
  ): Promise<void> {
    const record = this.records.find(
      (r) => r.notificationId === notificationId
    );
    if (record) {
      record.deliveryStatus = status;
      record.retryCount = retryCount;
    }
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

const USER_ID = '11111111-1111-1111-1111-111111111111';

describe('FcmPushProvider', () => {
  it('sends to the registered device token', async () => {
    const store = new FakeDeviceTokenStore();
    await store.setDeviceToken(USER_ID, 'token-abc');
    const transport = new FakeFcmTransport();
    const provider = new FcmPushProvider(store, transport);

    await provider.sendPush({
      userId: USER_ID,
      title: 'Appointment confirmed',
      body: 'See you tomorrow',
    });

    assert.deepEqual(transport.sent, [
      {
        deviceToken: 'token-abc',
        title: 'Appointment confirmed',
        body: 'See you tomorrow',
      },
    ]);
  });

  it('throws NoDeviceTokenError without touching the transport when unregistered', async () => {
    const store = new FakeDeviceTokenStore();
    const transport = new FakeFcmTransport();
    const provider = new FcmPushProvider(store, transport);

    await assert.rejects(
      provider.sendPush({ userId: USER_ID, title: 't', body: 'b' }),
      NoDeviceTokenError
    );
    assert.equal(transport.sent.length, 0);
  });

  it('clears the stored token when FCM reports it as unregistered', async () => {
    const store = new FakeDeviceTokenStore();
    await store.setDeviceToken(USER_ID, 'stale-token');
    const transport = new FakeFcmTransport();
    const fcmError = new Error('not registered') as Error & { code?: string };
    fcmError.code = 'messaging/registration-token-not-registered';
    transport.error = fcmError;

    const invalidated: string[] = [];
    const provider = new FcmPushProvider(store, transport, async (userId) => {
      invalidated.push(userId);
      await store.setDeviceToken(userId, null);
    });

    await assert.rejects(
      provider.sendPush({ userId: USER_ID, title: 't', body: 'b' })
    );
    assert.deepEqual(invalidated, [USER_ID]);
    assert.equal(await store.getDeviceToken(USER_ID), null);
  });

  it('does not clear the token for transient transport errors', async () => {
    const store = new FakeDeviceTokenStore();
    await store.setDeviceToken(USER_ID, 'token-abc');
    const transport = new FakeFcmTransport();
    transport.error = new Error('network down');

    const invalidated: string[] = [];
    const provider = new FcmPushProvider(store, transport, async (userId) => {
      invalidated.push(userId);
    });

    await assert.rejects(
      provider.sendPush({ userId: USER_ID, title: 't', body: 'b' })
    );
    assert.deepEqual(invalidated, []);
    assert.equal(await store.getDeviceToken(USER_ID), 'token-abc');
  });

  it('marks dispatch FAILED (but keeps the inbox record) when no token is registered', async () => {
    const store = new FakeDeviceTokenStore();
    const transport = new FakeFcmTransport();
    const repo = new FakeNotificationRepository();
    const service = new NotificationService(
      repo,
      new FcmPushProvider(store, transport)
    );

    const record = await service.dispatch({
      recipientUserId: USER_ID,
      titleEn: 'Appointment confirmed',
      titleAm: 'Tab',
      bodyEn: 'Body',
      bodyAm: 'Body',
    });

    assert.equal(record.deliveryStatus, 'FAILED');
    assert.equal(record.retryCount, 3);
    assert.equal(repo.records.length, 1); // in-app inbox unaffected
    assert.equal(transport.sent.length, 0);
  });
});

describe('createPushProvider', () => {
  it('falls back to the mock provider without Firebase credentials', () => {
    const provider = createPushProvider({
      deviceTokens: new FakeDeviceTokenStore(),
      serviceAccountJson: '',
    });
    assert.ok(provider instanceof MockPushProvider);
  });

  it('builds an FCM provider when service-account JSON is configured', () => {
    const provider = createPushProvider({
      deviceTokens: new FakeDeviceTokenStore(),
      serviceAccountJson: '{"type":"service_account"}',
    });
    assert.ok(provider instanceof FcmPushProvider);
  });
});

describe('POST/DELETE /notifications/device-token', () => {
  const token = signAccessToken({
    sub: USER_ID,
    role: 'PATIENT',
    email: 'patient@mediconnect.et',
  });

  function setup() {
    const store = new FakeDeviceTokenStore();
    const repo = new FakeNotificationRepository();
    const app = createApp({
      notificationRepo: repo,
      deviceTokenStore: store,
    });
    return { app, store };
  }

  it('registers, overwrites, and clears the caller device token', async () => {
    const { app, store } = setup();

    const registerRes = await request(app)
      .post('/api/v1/notifications/device-token')
      .set('Authorization', `Bearer ${token}`)
      .send({ deviceToken: 'token-1' });
    assert.equal(registerRes.status, 200);
    assert.equal(registerRes.body.registered, true);
    assert.equal(store.tokens.get(USER_ID), 'token-1');

    const overwriteRes = await request(app)
      .post('/api/v1/notifications/device-token')
      .set('Authorization', `Bearer ${token}`)
      .send({ deviceToken: 'token-2' });
    assert.equal(overwriteRes.status, 200);
    assert.equal(store.tokens.get(USER_ID), 'token-2');

    // The registered token is what the FCM provider sends to.
    const transport = new FakeFcmTransport();
    const provider = new FcmPushProvider(store, transport);
    await provider.sendPush({ userId: USER_ID, title: 'Hi', body: 'Body' });
    assert.equal(transport.sent[0].deviceToken, 'token-2');

    const clearRes = await request(app)
      .delete('/api/v1/notifications/device-token')
      .set('Authorization', `Bearer ${token}`);
    assert.equal(clearRes.status, 200);
    assert.equal(store.tokens.has(USER_ID), false);
  });

  it('requires auth and a non-empty device token', async () => {
    const { app } = setup();

    const unauthenticated = await request(app)
      .post('/api/v1/notifications/device-token')
      .send({ deviceToken: 'token-1' });
    assert.equal(unauthenticated.status, 401);

    const missing = await request(app)
      .post('/api/v1/notifications/device-token')
      .set('Authorization', `Bearer ${token}`)
      .send({ deviceToken: '   ' });
    assert.equal(missing.status, 400);
  });
});
