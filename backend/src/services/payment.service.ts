import crypto from 'node:crypto';
import { Pool } from 'pg';
import { AppointmentRepository } from '../repositories/appointment.repository';
import { AppError } from './auth.service';
import { NotificationService } from './notification.service';

export type PaymentProvider = 'TELEBIRR' | 'CBE_BIRR' | 'MOCK';
export type PaymentStatus = 'CREATED' | 'PENDING' | 'SUCCEEDED' | 'FAILED' | 'EXPIRED';

export interface PaymentRecord {
  paymentId: string;
  appointmentId: string;
  userId: string;
  facilityId: string;
  provider: PaymentProvider;
  amountEtb: number;
  status: PaymentStatus;
  providerRef: string | null;
  checkoutUrl: string | null;
  paidAt: Date | null;
  rawCallback?: unknown;
  createdAt: Date;
  updatedAt: Date;
}

export interface DepositRequirement {
  depositRequired: boolean;
  amountEtb: number;
}

export interface PaymentRepository {
  getDepositRequirement(input: {
    facilityId: string;
    doctorId: string;
  }): Promise<DepositRequirement>;
  createPayment(input: {
    appointmentId: string;
    userId: string;
    facilityId: string;
    provider: PaymentProvider;
    amountEtb: number;
  }): Promise<PaymentRecord>;
  updatePayment(
    paymentId: string,
    patch: {
      status?: PaymentStatus;
      providerRef?: string | null;
      checkoutUrl?: string | null;
      paidAt?: Date | null;
      rawCallback?: unknown;
    }
  ): Promise<PaymentRecord | null>;
  findLatestByAppointment(appointmentId: string): Promise<PaymentRecord | null>;
  findByProviderRef(
    provider: PaymentProvider,
    providerRef: string
  ): Promise<PaymentRecord | null>;
  hasSucceededPayment(appointmentId: string): Promise<boolean>;
}

export class PostgresPaymentRepository implements PaymentRepository {
  constructor(private readonly pool: Pool) {}

  private mapPayment(row: Record<string, unknown>): PaymentRecord {
    return {
      paymentId: String(row.payment_id),
      appointmentId: String(row.appointment_id),
      userId: String(row.user_id),
      facilityId: String(row.facility_id),
      provider: row.provider as PaymentProvider,
      amountEtb: Number(row.amount_etb),
      status: row.status as PaymentStatus,
      providerRef: row.provider_ref ? String(row.provider_ref) : null,
      checkoutUrl: row.checkout_url ? String(row.checkout_url) : null,
      paidAt: row.paid_at ? new Date(String(row.paid_at)) : null,
      rawCallback: row.raw_callback ?? undefined,
      createdAt: new Date(String(row.created_at)),
      updatedAt: new Date(String(row.updated_at)),
    };
  }

  async getDepositRequirement(input: {
    facilityId: string;
    doctorId: string;
  }): Promise<DepositRequirement> {
    const res = await this.pool.query(
      `SELECT f.deposit_required, d.consultation_fee_etb
       FROM healthcare_facilities f
       JOIN doctors d ON d.facility_id = f.facility_id
       WHERE f.facility_id = $1 AND d.doctor_id = $2
       LIMIT 1`,
      [input.facilityId, input.doctorId]
    );
    if (!res.rowCount) return { depositRequired: false, amountEtb: 0 };
    const row = res.rows[0];
    return {
      depositRequired: Boolean(row.deposit_required),
      amountEtb: Number(row.consultation_fee_etb ?? 0),
    };
  }

  async createPayment(input: {
    appointmentId: string;
    userId: string;
    facilityId: string;
    provider: PaymentProvider;
    amountEtb: number;
  }): Promise<PaymentRecord> {
    const res = await this.pool.query(
      `INSERT INTO payments (appointment_id, user_id, facility_id, provider, amount_etb)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING *`,
      [
        input.appointmentId,
        input.userId,
        input.facilityId,
        input.provider,
        input.amountEtb,
      ]
    );
    return this.mapPayment(res.rows[0]);
  }

  async updatePayment(
    paymentId: string,
    patch: {
      status?: PaymentStatus;
      providerRef?: string | null;
      checkoutUrl?: string | null;
      paidAt?: Date | null;
      rawCallback?: unknown;
    }
  ): Promise<PaymentRecord | null> {
    const res = await this.pool.query(
      `UPDATE payments
       SET status = COALESCE($2, status),
           provider_ref = CASE WHEN $6::boolean THEN $3::text ELSE provider_ref END,
           checkout_url = CASE WHEN $7::boolean THEN $4::text ELSE checkout_url END,
           paid_at = CASE WHEN $8::boolean THEN $5::timestamptz ELSE paid_at END,
           raw_callback = CASE WHEN $9::boolean THEN $10::jsonb ELSE raw_callback END,
           updated_at = NOW()
       WHERE payment_id = $1
       RETURNING *`,
      [
        paymentId,
        patch.status ?? null,
        patch.providerRef ?? null,
        patch.checkoutUrl ?? null,
        patch.paidAt ?? null,
        patch.providerRef !== undefined,
        patch.checkoutUrl !== undefined,
        patch.paidAt !== undefined,
        patch.rawCallback !== undefined,
        patch.rawCallback !== undefined ? JSON.stringify(patch.rawCallback) : null,
      ]
    );
    return res.rowCount ? this.mapPayment(res.rows[0]) : null;
  }

  async findLatestByAppointment(
    appointmentId: string
  ): Promise<PaymentRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM payments WHERE appointment_id = $1
       ORDER BY created_at DESC LIMIT 1`,
      [appointmentId]
    );
    return res.rowCount ? this.mapPayment(res.rows[0]) : null;
  }

  async findByProviderRef(
    provider: PaymentProvider,
    providerRef: string
  ): Promise<PaymentRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM payments WHERE provider = $1 AND provider_ref = $2 LIMIT 1`,
      [provider, providerRef]
    );
    return res.rowCount ? this.mapPayment(res.rows[0]) : null;
  }

  async hasSucceededPayment(appointmentId: string): Promise<boolean> {
    const res = await this.pool.query<{ exists: boolean }>(
      `SELECT EXISTS (
         SELECT 1 FROM payments
         WHERE appointment_id = $1 AND status = 'SUCCEEDED'
       ) AS exists`,
      [appointmentId]
    );
    return Boolean(res.rows[0]?.exists);
  }
}

export interface CreateOrderInput {
  paymentId: string;
  appointmentId: string;
  amountEtb: number;
}

export interface CreateOrderResult {
  providerRef: string;
  checkoutUrl: string;
}

export interface VerifiedCallback {
  providerRef: string;
  succeeded: boolean;
  raw: unknown;
}

export type CallbackHeaders = Record<string, string | string[] | undefined>;

export interface PaymentGateway {
  readonly provider: PaymentProvider;
  createOrder(input: CreateOrderInput): Promise<CreateOrderResult>;
  verifyCallback(input: {
    headers: CallbackHeaders;
    rawBody?: string;
    body: unknown;
  }): Promise<VerifiedCallback>;
}

export function signPayload(rawBody: string, secret: string): string {
  return crypto.createHmac('sha256', secret).update(rawBody).digest('hex');
}

function asRecord(value: unknown): Record<string, unknown> {
  return value && typeof value === 'object' && !Array.isArray(value)
    ? (value as Record<string, unknown>)
    : {};
}

function firstString(
  record: Record<string, unknown>,
  keys: string[]
): string | null {
  for (const key of keys) {
    const value = record[key];
    if (typeof value === 'string' && value.length > 0) return value;
    if (typeof value === 'number') return String(value);
  }
  return null;
}

const SUCCEEDED_VALUES = new Set([
  'SUCCEEDED',
  'SUCCESS',
  'PAID',
  'COMPLETED',
  'COMPLETE',
  'OK',
]);

function callbackSucceeded(body: Record<string, unknown>): boolean {
  if (body.paid === true) return true;
  const outcome = firstString(body, [
    'status',
    'outcome',
    'result',
    'paymentStatus',
    'state',
  ]);
  return outcome != null && SUCCEEDED_VALUES.has(outcome.toUpperCase());
}

function callbackProviderRef(body: Record<string, unknown>): string | null {
  return firstString(body, [
    'providerRef',
    'provider_ref',
    'transactionId',
    'txnId',
    'ref',
    'merchantPaymentId',
    'paymentId',
    'id',
  ]);
}

export class MockPaymentProvider implements PaymentGateway {
  constructor(public readonly provider: PaymentProvider = 'MOCK') {}

  async createOrder(input: CreateOrderInput): Promise<CreateOrderResult> {
    const providerRef = `mock_${this.provider.toLowerCase()}_${input.paymentId}_${crypto
      .randomBytes(6)
      .toString('hex')}`;
    return {
      providerRef,
      checkoutUrl: `https://mock-pay.mediconnect.et/checkout/${providerRef}`,
    };
  }

  async verifyCallback(input: {
    headers: CallbackHeaders;
    rawBody?: string;
    body: unknown;
  }): Promise<VerifiedCallback> {
    const body = asRecord(input.body);
    const providerRef = callbackProviderRef(body);
    if (!providerRef) {
      throw new AppError(400, 'Payment callback is missing a provider reference', 'INVALID_CALLBACK');
    }
    return { providerRef, succeeded: callbackSucceeded(body), raw: input.body };
  }
}

export type FetchFn = (
  url: string,
  init?: {
    method?: string;
    headers?: Record<string, string>;
    body?: string;
  }
) => Promise<{
  ok: boolean;
  status: number;
  json(): Promise<unknown>;
}>;

export class HttpPaymentProvider implements PaymentGateway {
  constructor(
    public readonly provider: Exclude<PaymentProvider, 'MOCK'>,
    private readonly config: { baseUrl: string; appId: string; secret: string },
    private readonly fetchFn: FetchFn = globalThis.fetch as unknown as FetchFn
  ) {}

  async createOrder(input: CreateOrderInput): Promise<CreateOrderResult> {
    let response: Awaited<ReturnType<FetchFn>>;
    try {
      response = await this.fetchFn(`${this.config.baseUrl.replace(/\/$/, '')}/checkout`, {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          'x-app-id': this.config.appId,
        },
        body: JSON.stringify({
          appId: this.config.appId,
          merchantPaymentId: input.paymentId,
          appointmentId: input.appointmentId,
          amount: input.amountEtb,
          amountEtb: input.amountEtb,
          currency: 'ETB',
        }),
      });
    } catch {
      throw new AppError(502, 'Payment gateway is unreachable', 'PAYMENT_GATEWAY_ERROR');
    }
    if (!response.ok) {
      throw new AppError(502, 'Payment gateway rejected the checkout request', 'PAYMENT_GATEWAY_ERROR');
    }
    const data = asRecord(await response.json().catch(() => ({})));
    const providerRef =
      firstString(data, ['providerRef', 'transactionId', 'txnId', 'id']) ??
      `gw_${input.paymentId}`;
    const checkoutUrl =
      firstString(data, ['checkoutUrl', 'paymentUrl', 'url']) ??
      `${this.config.baseUrl.replace(/\/$/, '')}/checkout/${providerRef}`;
    return { providerRef, checkoutUrl };
  }

  async verifyCallback(input: {
    headers: CallbackHeaders;
    rawBody?: string;
    body: unknown;
  }): Promise<VerifiedCallback> {
    const signatureHeader = input.headers['x-signature'];
    const signature = Array.isArray(signatureHeader)
      ? signatureHeader[0]
      : signatureHeader;
    const rawBody = input.rawBody ?? JSON.stringify(input.body ?? {});
    const expected = signPayload(rawBody, this.config.secret);
    if (!signature || !timingSafeEqualHex(signature, expected)) {
      throw new AppError(401, 'Invalid payment callback signature', 'INVALID_SIGNATURE');
    }
    const body = asRecord(input.body);
    const providerRef = callbackProviderRef(body);
    if (!providerRef) {
      throw new AppError(400, 'Payment callback is missing a provider reference', 'INVALID_CALLBACK');
    }
    return { providerRef, succeeded: callbackSucceeded(body), raw: input.body };
  }
}

function timingSafeEqualHex(a: string, b: string): boolean {
  const bufA = Buffer.from(a);
  const bufB = Buffer.from(b);
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

export interface PaymentGatewayEnv {
  telebirrBaseUrl: string;
  telebirrAppId: string;
  telebirrSecret: string;
  cbeBirrBaseUrl: string;
  cbeBirrAppId: string;
  cbeBirrSecret: string;
}

export function createPaymentGateways(
  gatewayEnv: PaymentGatewayEnv,
  fetchFn?: FetchFn
): Record<PaymentProvider, PaymentGateway> {
  const telebirr =
    gatewayEnv.telebirrBaseUrl && gatewayEnv.telebirrAppId && gatewayEnv.telebirrSecret
      ? new HttpPaymentProvider(
          'TELEBIRR',
          {
            baseUrl: gatewayEnv.telebirrBaseUrl,
            appId: gatewayEnv.telebirrAppId,
            secret: gatewayEnv.telebirrSecret,
          },
          fetchFn
        )
      : new MockPaymentProvider('MOCK');
  const cbeBirr =
    gatewayEnv.cbeBirrBaseUrl && gatewayEnv.cbeBirrAppId && gatewayEnv.cbeBirrSecret
      ? new HttpPaymentProvider(
          'CBE_BIRR',
          {
            baseUrl: gatewayEnv.cbeBirrBaseUrl,
            appId: gatewayEnv.cbeBirrAppId,
            secret: gatewayEnv.cbeBirrSecret,
          },
          fetchFn
        )
      : new MockPaymentProvider('MOCK');
  return {
    TELEBIRR: telebirr,
    CBE_BIRR: cbeBirr,
    MOCK: new MockPaymentProvider('MOCK'),
  };
}

export class PaymentService {
  constructor(
    private readonly paymentRepo: PaymentRepository,
    private readonly appointmentRepo: AppointmentRepository,
    private readonly gateways: Record<PaymentProvider, PaymentGateway>,
    private readonly notificationService?: NotificationService
  ) {}

  private async assertOwnsAppointment(appointmentId: string, actorUserId: string) {
    const appointment = await this.appointmentRepo.findById(appointmentId);
    if (!appointment) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }
    const actorPatientId =
      (await this.appointmentRepo.findPatientIdByUserId(actorUserId)) ?? actorUserId;
    if (
      appointment.patientId !== actorPatientId &&
      appointment.patientId !== actorUserId
    ) {
      throw new AppError(
        403,
        'You can only pay for your own appointments',
        'FORBIDDEN_APPOINTMENT'
      );
    }
    return appointment;
  }

  async initiate(input: {
    appointmentId: string;
    actorUserId: string;
    provider: PaymentProvider;
  }): Promise<PaymentRecord> {
    const appointment = await this.assertOwnsAppointment(
      input.appointmentId,
      input.actorUserId
    );
    if (appointment.status !== 'Pending') {
      throw new AppError(
        409,
        'A consultation deposit can only be paid for a pending appointment',
        'INVALID_STATE_TRANSITION'
      );
    }
    const requirement = await this.paymentRepo.getDepositRequirement({
      facilityId: appointment.facilityId,
      doctorId: appointment.doctorId,
    });
    if (!requirement.depositRequired || requirement.amountEtb <= 0) {
      throw new AppError(
        400,
        'This facility does not require a consultation deposit for this appointment',
        'DEPOSIT_NOT_REQUIRED'
      );
    }
    if (await this.paymentRepo.hasSucceededPayment(input.appointmentId)) {
      throw new AppError(409, 'This appointment has already been paid for', 'ALREADY_PAID');
    }

    const gateway = this.gateways[input.provider];
    const created = await this.paymentRepo.createPayment({
      appointmentId: input.appointmentId,
      userId: input.actorUserId,
      facilityId: appointment.facilityId,
      provider: gateway.provider,
      amountEtb: requirement.amountEtb,
    });
    try {
      const order = await gateway.createOrder({
        paymentId: created.paymentId,
        appointmentId: input.appointmentId,
        amountEtb: requirement.amountEtb,
      });
      const updated = await this.paymentRepo.updatePayment(created.paymentId, {
        status: 'PENDING',
        providerRef: order.providerRef,
        checkoutUrl: order.checkoutUrl,
      });
      return updated ?? created;
    } catch (err) {
      await this.paymentRepo
        .updatePayment(created.paymentId, { status: 'FAILED' })
        .catch(() => undefined);
      throw err;
    }
  }

  async handleCallback(input: {
    provider: PaymentProvider;
    headers: CallbackHeaders;
    rawBody?: string;
    body: unknown;
  }): Promise<PaymentRecord> {
    const gateway = this.gateways[input.provider];
    const verified = await gateway.verifyCallback({
      headers: input.headers,
      rawBody: input.rawBody,
      body: input.body,
    });
    const payment = await this.paymentRepo.findByProviderRef(
      gateway.provider,
      verified.providerRef
    );
    if (!payment) {
      throw new AppError(404, 'Payment not found', 'PAYMENT_NOT_FOUND');
    }
    if (payment.status === 'SUCCEEDED') {
      return payment;
    }
    const updated =
      (await this.paymentRepo.updatePayment(payment.paymentId, {
        status: verified.succeeded ? 'SUCCEEDED' : 'FAILED',
        paidAt: verified.succeeded ? new Date() : undefined,
        rawCallback: verified.raw,
      })) ?? payment;

    if (verified.succeeded) {
      await this.notifyPaymentReceived(updated);
    }
    return updated;
  }

  private async notifyPaymentReceived(payment: PaymentRecord) {
    if (!this.notificationService) return;
    try {
      const appointment = await this.appointmentRepo.findById(payment.appointmentId);
      const reference = appointment?.referenceCode ?? payment.appointmentId;
      await this.notificationService.dispatch({
        recipientUserId: payment.userId,
        appointmentId: payment.appointmentId,
        titleEn: 'Payment received',
        titleAm: 'ክፍያ ተቀብሧል',
        bodyEn: `Your consultation deposit of ${payment.amountEtb} ETB for appointment ${reference} has been received.`,
        bodyAm: `የቀጠሮ ${reference} ክፍያ ${payment.amountEtb} ብር ተቀብሧል።`,
      });
    } catch {
      // Payment state is already persisted; notification failure is non-fatal.
    }
  }

  async getForAppointment(
    appointmentId: string,
    actorUserId: string
  ): Promise<PaymentRecord | null> {
    await this.assertOwnsAppointment(appointmentId, actorUserId);
    return this.paymentRepo.findLatestByAppointment(appointmentId);
  }

  async hasSucceededPayment(appointmentId: string): Promise<boolean> {
    return this.paymentRepo.hasSucceededPayment(appointmentId);
  }
}
