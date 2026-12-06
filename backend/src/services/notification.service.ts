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
       SET delivery_status = $2,
           retry_count = $3,
           sent_at = CASE WHEN $2 = 'SENT' THEN NOW() ELSE sent_at END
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
    private readonly pushProvider: PushProvider
  ) {}

  async dispatch(input: {
    recipientUserId: string;
    appointmentId?: string | null;
    titleEn: string;
    titleAm: string;
    bodyEn: string;
    bodyAm: string;
    preferredLang?: 'en' | 'am';
    maxRetries?: number;
  }): Promise<NotificationRecord> {
    const record = await this.repo.create({
      ...input,
      channel: 'FCM',
    });

    const maxRetries = input.maxRetries ?? 3;
    let attempts = 0;
    let sent = false;

    while (attempts < maxRetries && !sent) {
      attempts += 1;
      try {
        await this.pushProvider.sendPush({
          userId: input.recipientUserId,
          title: input.preferredLang === 'am' ? input.titleAm : input.titleEn,
          body: input.preferredLang === 'am' ? input.bodyAm : input.bodyEn,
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
