import {
  cert,
  getApps,
  initializeApp,
  ServiceAccount,
} from 'firebase-admin/app';
import { getMessaging, Messaging } from 'firebase-admin/messaging';
import { Pool } from 'pg';

export type NotificationChannel = 'FCM' | 'IN_APP' | 'EMAIL' | 'SMS';
export type DeliveryStatus = 'QUEUED' | 'SENT' | 'FAILED';

export interface NotificationRecord {
  notificationId: string;
  recipientUserId: string;
  appointmentId: string | null;
  titleEn: string;
  titleAm: string;
  bodyEn: string;
  bodyAm: string;
  channel: NotificationChannel;
  deliveryStatus: DeliveryStatus;
  retryCount: number;
  isRead: boolean;
  sentAt: Date | null;
  createdAt: Date;
}

export interface PushProvider {
  sendPush(input: {
    userId: string;
    title: string;
    body: string;
  }): Promise<void>;
}

export class MockPushProvider implements PushProvider {
  public sent: { userId: string; title: string; body: string }[] = [];
  async sendPush(input: { userId: string; title: string; body: string }) {
    this.sent.push(input);
  }
}

export interface DeviceTokenStore {
  setDeviceToken(userId: string, deviceToken: string | null): Promise<void>;
  getDeviceToken(userId: string): Promise<string | null>;
}

export class PostgresDeviceTokenStore implements DeviceTokenStore {
  constructor(private readonly pool: Pool) {}

  async setDeviceToken(
    userId: string,
    deviceToken: string | null
  ): Promise<void> {
    await this.pool.query(
      'UPDATE users SET device_token = $2 WHERE user_id = $1',
      [userId, deviceToken]
    );
  }

  async getDeviceToken(userId: string): Promise<string | null> {
    const res = await this.pool.query(
      'SELECT device_token FROM users WHERE user_id = $1',
      [userId]
    );
    const token = res.rows[0]?.device_token;
    return token ? String(token) : null;
  }
}

export interface FcmTransport {
  send(input: {
    deviceToken: string;
    title: string;
    body: string;
  }): Promise<void>;
}

export class FirebaseAdminFcmTransport implements FcmTransport {
  private messaging: Messaging | null = null;

  constructor(private readonly serviceAccountJson: string) {}

  private getMessaging(): Messaging {
    if (this.messaging) return this.messaging;

    let parsed: unknown;
    try {
      parsed = JSON.parse(this.serviceAccountJson);
    } catch {
      throw new Error('FIREBASE_SERVICE_ACCOUNT_JSON is not valid JSON');
    }

    const existing = getApps().find((a) => a.name === 'mediconnect');
    const app =
      existing ??
      initializeApp(
        { credential: cert(parsed as ServiceAccount) },
        'mediconnect'
      );
    this.messaging = getMessaging(app);
    return this.messaging;
  }

  async send(input: {
    deviceToken: string;
    title: string;
    body: string;
  }): Promise<void> {
    await this.getMessaging().send({
      token: input.deviceToken,
      notification: { title: input.title, body: input.body },
    });
  }
}

export class NoDeviceTokenError extends Error {
  constructor(userId: string) {
    super(`No device token registered for user ${userId}`);
    this.name = 'NoDeviceTokenError';
  }
}

const INVALID_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

export class FcmPushProvider implements PushProvider {
  constructor(
    private readonly deviceTokens: DeviceTokenStore,
    private readonly transport: FcmTransport,
    private readonly onTokenInvalidated?: (
      userId: string
    ) => Promise<void>
  ) {}

  async sendPush(input: {
    userId: string;
    title: string;
    body: string;
  }): Promise<void> {
    const deviceToken = await this.deviceTokens.getDeviceToken(input.userId);
    if (!deviceToken) {
      throw new NoDeviceTokenError(input.userId);
    }
    try {
      await this.transport.send({
        deviceToken,
        title: input.title,
        body: input.body,
      });
    } catch (err) {
      const code = (err as { code?: unknown } | null)?.code;
      if (typeof code === 'string' && INVALID_TOKEN_CODES.has(code)) {
        await this.onTokenInvalidated?.(input.userId);
      }
      throw err;
    }
  }
}

export function createPushProvider(input: {
  deviceTokens: DeviceTokenStore;
  serviceAccountJson?: string;
}): PushProvider {
  if (!input.serviceAccountJson?.trim()) {
    return new MockPushProvider();
  }
  return new FcmPushProvider(
    input.deviceTokens,
    new FirebaseAdminFcmTransport(input.serviceAccountJson),
    (userId) => input.deviceTokens.setDeviceToken(userId, null)
  );
}

export interface NotificationRepository {
  create(input: {
    recipientUserId: string;
    appointmentId?: string | null;
    titleEn: string;
    titleAm: string;
    bodyEn: string;
    bodyAm: string;
    channel: NotificationChannel;
  }): Promise<NotificationRecord>;
  updateDelivery(
    notificationId: string,
    status: DeliveryStatus,
    retryCount: number
  ): Promise<void>;
  listByUser(
    userId: string,
    unreadOnly: boolean
  ): Promise<NotificationRecord[]>;
  markRead(notificationId: string, userId: string): Promise<boolean>;
}

export class PostgresNotificationRepository implements NotificationRepository {
  constructor(private readonly pool: Pool) {}

  private map(r: Record<string, unknown>): NotificationRecord {
    return {
      notificationId: String(r.notification_id),
      recipientUserId: String(r.recipient_user_id),
      appointmentId: r.appointment_id ? String(r.appointment_id) : null,
      titleEn: String(r.title_en),
      titleAm: String(r.title_am),
      bodyEn: String(r.body_en),
      bodyAm: String(r.body_am),
      channel: r.channel as NotificationChannel,
      deliveryStatus: r.delivery_status as DeliveryStatus,
      retryCount: Number(r.retry_count),
      isRead: Boolean(r.is_read),
      sentAt: r.sent_at ? new Date(String(r.sent_at)) : null,
      createdAt: new Date(String(r.created_at)),
    };
  }

  async create(input: {
    recipientUserId: string;
    appointmentId?: string | null;
    titleEn: string;
    titleAm: string;
    bodyEn: string;
    bodyAm: string;
    channel: NotificationChannel;
  }): Promise<NotificationRecord> {
    const res = await this.pool.query(
      `INSERT INTO notifications (
        recipient_user_id, appointment_id, title_en, title_am, body_en, body_am, channel
      ) VALUES ($1, $2, $3, $4, $5, $6, $7)
      RETURNING *`,
      [
        input.recipientUserId,
        input.appointmentId ?? null,
        input.titleEn,
        input.titleAm,
        input.bodyEn,
        input.bodyAm,
        input.channel,
      ]
    );
    return this.map(res.rows[0]);
  }

  async updateDelivery(
    notificationId: string,
    status: DeliveryStatus,
    retryCount: number
  ): Promise<void> {
    await this.pool.query(
      `UPDATE notifications
       SET delivery_status = $2::notification_delivery_status,
           retry_count = $3,
           sent_at = CASE WHEN $2::notification_delivery_status = 'SENT' THEN NOW() ELSE sent_at END
       WHERE notification_id = $1`,
      [notificationId, status, retryCount]
    );
  }

  async listByUser(
    userId: string,
    unreadOnly: boolean
  ): Promise<NotificationRecord[]> {
    const res = await this.pool.query(
      `SELECT * FROM notifications
       WHERE recipient_user_id = $1 ${unreadOnly ? 'AND is_read = FALSE' : ''}
       ORDER BY created_at DESC LIMIT 50`,
      [userId]
    );
    return res.rows.map((r) => this.map(r));
  }

  async markRead(notificationId: string, userId: string): Promise<boolean> {
    const res = await this.pool.query(
      `UPDATE notifications SET is_read = TRUE
       WHERE notification_id = $1 AND recipient_user_id = $2`,
      [notificationId, userId]
    );
    return (res.rowCount ?? 0) > 0;
  }
}

export class NotificationService {
  constructor(
    private readonly repo: NotificationRepository,
    private readonly pushProvider: PushProvider,
    private readonly deviceTokenStore?: DeviceTokenStore
  ) {}

  async registerDeviceToken(
    userId: string,
    deviceToken: string
  ): Promise<void> {
    if (!this.deviceTokenStore) {
      throw new Error('Device token storage is not configured');
    }
    await this.deviceTokenStore.setDeviceToken(userId, deviceToken);
  }

  async clearDeviceToken(userId: string): Promise<void> {
    await this.deviceTokenStore?.setDeviceToken(userId, null);
  }

  async dispatch(input: {
    recipientUserId: string;
    appointmentId?: string | null;
    titleEn: string;
    titleAm: string;
    bodyEn: string;
    bodyAm: string;
    titleOm?: string;
    bodyOm?: string;
    titleTi?: string;
    bodyTi?: string;
    preferredLang?: 'en' | 'am' | 'om' | 'ti';
    maxRetries?: number;
  }): Promise<NotificationRecord> {
    const record = await this.repo.create({
      ...input,
      channel: 'FCM',
    });

    const resolvedTitle =
      input.preferredLang === 'am'
        ? input.titleAm
        : input.preferredLang === 'om'
          ? (input.titleOm ?? input.titleEn)
          : input.preferredLang === 'ti'
            ? (input.titleTi ?? input.titleEn)
            : input.titleEn;
    const resolvedBody =
      input.preferredLang === 'am'
        ? input.bodyAm
        : input.preferredLang === 'om'
          ? (input.bodyOm ?? input.bodyEn)
          : input.preferredLang === 'ti'
            ? (input.bodyTi ?? input.bodyEn)
            : input.bodyEn;

    const maxRetries = input.maxRetries ?? 3;
    let attempts = 0;
    let sent = false;

    while (attempts < maxRetries && !sent) {
      attempts += 1;
      try {
        await this.pushProvider.sendPush({
          userId: input.recipientUserId,
          title: resolvedTitle,
          body: resolvedBody,
        });
        sent = true;
      } catch {
        // Exponential backoff handled by job scheduler in production
      }
    }

    const finalStatus: DeliveryStatus = sent ? 'SENT' : 'FAILED';
    await this.repo.updateDelivery(record.notificationId, finalStatus, attempts);
    return {
      ...record,
      deliveryStatus: finalStatus,
      retryCount: attempts,
      sentAt: sent ? new Date() : null,
    };
  }

  async getInbox(userId: string, unreadOnly = false) {
    return this.repo.listByUser(userId, unreadOnly);
  }

  async markAsRead(notificationId: string, userId: string) {
    return this.repo.markRead(notificationId, userId);
  }
}
