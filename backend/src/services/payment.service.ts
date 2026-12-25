import crypto from 'node:crypto';
import { Pool } from 'pg';
import { AppointmentRepository } from '../repositories/appointment.repository';
import { AppError } from './auth.service';
import { NotificationService } from './notification.service';

export type PaymentProvider = 'TELEBIRR' | 'CBE_BIRR' | 'CHAPA';
export type PaymentStatus =
  | 'CREATED'
  | 'PENDING'
  | 'SUCCEEDED'
  | 'FAILED'
  | 'EXPIRED'
  | 'CANCELLED'
  | 'REFUNDED';

export interface PaymentRecord {
  paymentId: string;
  appointmentId: string;
  userId: string;
  facilityId: string;
  provider: PaymentProvider;
  amountEtb: number;
  currency?: string;
  environment?: string;
  patientEmail?: string | null;
  txRef?: string | null;
  chapaRef?: string | null;
  status: PaymentStatus;
  providerRef: string | null;
  checkoutUrl: string | null;
  paidAt: Date | null;
  verifiedAt?: Date | null;
  paymentMethod?: string | null;
  appointmentReference?: string | null;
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
    currency?: string;
    environment?: string;
    patientEmail?: string | null;
    txRef?: string | null;
  }): Promise<PaymentRecord>;
  updatePayment(
    paymentId: string,
    patch: {
      status?: PaymentStatus;
      providerRef?: string | null;
      checkoutUrl?: string | null;
      chapaRef?: string | null;
      paidAt?: Date | null;
      verifiedAt?: Date | null;
      paymentMethod?: string | null;
      rawCallback?: unknown;
    }
  ): Promise<PaymentRecord | null>;
  findById?(paymentId: string): Promise<PaymentRecord | null>;
  findByTxRef?(txRef: string): Promise<PaymentRecord | null>;
  recordEvent?(input: {
    paymentId: string;
    eventType: string;
    payload: unknown;
  }): Promise<void>;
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
      currency: row.currency ? String(row.currency) : 'ETB',
      environment: row.environment ? String(row.environment) : 'test',
      patientEmail: row.patient_email ? String(row.patient_email) : null,
      txRef: row.tx_ref ? String(row.tx_ref) : null,
      chapaRef: row.chapa_ref ? String(row.chapa_ref) : null,
      status: row.status as PaymentStatus,
      providerRef: row.provider_ref ? String(row.provider_ref) : null,
      checkoutUrl: row.checkout_url ? String(row.checkout_url) : null,
      paidAt: row.paid_at ? new Date(String(row.paid_at)) : null,
      verifiedAt: row.verified_at ? new Date(String(row.verified_at)) : null,
      paymentMethod: row.payment_method ? String(row.payment_method) : null,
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
      `SELECT f.deposit_required, f.approval_policy, d.consultation_fee_etb
       FROM healthcare_facilities f
       JOIN doctors d ON d.facility_id = f.facility_id
       WHERE f.facility_id = $1 AND d.doctor_id = $2
       LIMIT 1`,
      [input.facilityId, input.doctorId]
    );
    if (!res.rowCount) return { depositRequired: false, amountEtb: 0 };
    const row = res.rows[0];
    // Instant-confirm hospitals require the consultation deposit to confirm the
    // booking, so treat AUTO_CONFIRM facilities as deposit-required even when
    // the opt-in flag is false.
    const depositRequired =
      Boolean(row.deposit_required) || row.approval_policy === 'AUTO_CONFIRM';
    return {
      depositRequired,
      amountEtb: Number(row.consultation_fee_etb ?? 0),
    };
  }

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
    const res = await this.pool.query(
      `INSERT INTO payments (
         appointment_id, user_id, facility_id, provider, amount_etb,
         currency, environment, patient_email, tx_ref
       )
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
       RETURNING *`,
      [
        input.appointmentId,
        input.userId,
        input.facilityId,
        input.provider,
        input.amountEtb,
        input.currency ?? 'ETB',
        input.environment ?? 'test',
        input.patientEmail ?? null,
        input.txRef ?? null,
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
      chapaRef?: string | null;
      paidAt?: Date | null;
      verifiedAt?: Date | null;
      paymentMethod?: string | null;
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
           chapa_ref = CASE WHEN $11::boolean THEN $12::text ELSE chapa_ref END,
           verified_at = CASE WHEN $13::boolean THEN $14::timestamptz ELSE verified_at END,
           payment_method = CASE WHEN $15::boolean THEN $16::text ELSE payment_method END,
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
        patch.chapaRef !== undefined,
        patch.chapaRef ?? null,
        patch.verifiedAt !== undefined,
        patch.verifiedAt ?? null,
        patch.paymentMethod !== undefined,
        patch.paymentMethod ?? null,
      ]
    );
    return res.rowCount ? this.mapPayment(res.rows[0]) : null;
  }

  async findById(paymentId: string): Promise<PaymentRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM payments WHERE payment_id = $1 LIMIT 1`,
      [paymentId]
    );
    return res.rowCount ? this.mapPayment(res.rows[0]) : null;
  }

  async findByTxRef(txRef: string): Promise<PaymentRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM payments WHERE tx_ref = $1 OR provider_ref = $1 LIMIT 1`,
      [txRef]
    );
    return res.rowCount ? this.mapPayment(res.rows[0]) : null;
  }

  async recordEvent(input: {
    paymentId: string;
    eventType: string;
    payload: unknown;
  }): Promise<void> {
    await this.pool.query(
      `INSERT INTO payment_events (payment_id, event_type, payload)
       VALUES ($1, $2, $3::jsonb)`,
      [input.paymentId, input.eventType, JSON.stringify(input.payload ?? {})]
    );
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
  txRef?: string;
  email?: string;
  firstName?: string;
  lastName?: string;
  title?: string;
  description?: string;
}

export interface CreateOrderResult {
  providerRef: string;
  checkoutUrl: string;
}

export interface VerifiedTransaction {
  txRef: string;
  chapaRef?: string | null;
  amount: number;
  currency: string;
  status: 'SUCCEEDED' | 'FAILED' | 'PENDING' | 'CANCELLED';
  environment: string;
  paymentMethod?: string | null;
  raw: unknown;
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
  verifyTransaction?(txRef: string): Promise<VerifiedTransaction>;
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

/**
 * Placeholder used when a real payment provider is not configured.
 * It never creates a checkout URL and never accepts callbacks. It fails
 * loudly so the app cannot silently fall back to a fake checkout page.
 */
export class UnconfiguredPaymentProvider implements PaymentGateway {
  constructor(public readonly provider: PaymentProvider) {}

  private configurationError(): AppError {
    const label =
      this.provider === 'CHAPA'
        ? 'Chapa test payments'
        : `${this.provider} payments`;
    return new AppError(
      503,
      `${label} are not configured on the server`,
      'PAYMENT_NOT_CONFIGURED'
    );
  }

  async createOrder(_input: CreateOrderInput): Promise<CreateOrderResult> {
    throw this.configurationError();
  }

  async verifyCallback(_input: {
    headers: CallbackHeaders;
    rawBody?: string;
    body: unknown;
  }): Promise<VerifiedCallback> {
    throw this.configurationError();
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
    public readonly provider: PaymentProvider,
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

function appendQueryParam(url: string, key: string, value: string): string {
  const separator = url.includes('?') ? '&' : '?';
  return `${url}${separator}${encodeURIComponent(key)}=${encodeURIComponent(value)}`;
}

function isHttpsUrl(value: string | undefined): value is string {
  if (!value) return false;
  try {
    const url = new URL(value);
    return url.protocol === 'https:';
  } catch {
    return false;
  }
}

function normalizeChapaBaseUrl(value: string): string {
  const trimmed = value.trim().replace(/\/+$/, '');
  if (!trimmed) return 'https://api.chapa.global/v2';
  return trimmed.endsWith('/v2') ? trimmed : `${trimmed}/v2`;
}

export class ChapaTestPaymentProvider implements PaymentGateway {
  public readonly provider: PaymentProvider = 'CHAPA';

  constructor(
    private readonly config: {
      secretKey: string;
      webhookSecret?: string;
      baseUrl: string;
      mode: string;
      callbackUrl?: string;
      returnUrl?: string;
    },
    private readonly fetchFn: FetchFn = globalThis.fetch as unknown as FetchFn
  ) {
    if (this.config.mode !== 'test') {
      throw new AppError(
        500,
        'Chapa live mode is disabled; CHAPA_MODE must be set to test',
        'CHAPA_LIVE_MODE_FORBIDDEN'
      );
    }
    if (!this.config.secretKey.startsWith('CHAPA_TEST_')) {
      throw new AppError(
        500,
        'Refusing to initialize Chapa with a non-test secret key; CHAPA_SECRET_KEY must start with CHAPA_TEST_',
        'CHAPA_LIVE_KEY_FORBIDDEN'
      );
    }
  }

  async createOrder(input: CreateOrderInput): Promise<CreateOrderResult> {
    if (!this.config.callbackUrl) {
      throw new AppError(
        503,
        'Chapa callback URL is not configured on the server',
        'PAYMENT_NOT_CONFIGURED'
      );
    }
    if (!isHttpsUrl(this.config.callbackUrl)) {
      throw new AppError(
        503,
        'Chapa callback URL must start with https:// and be a valid URL',
        'PAYMENT_NOT_CONFIGURED'
      );
    }
    // Chapa v2 requires return_url to be an HTTPS URL. A mobile deep link
    // (e.g. mediconnect://...) is not accepted, so fall back to the HTTPS
    // callback URL when the configured return URL is not HTTPS.
    const returnBase =
      isHttpsUrl(this.config.returnUrl) ? this.config.returnUrl : this.config.callbackUrl;
    if (!returnBase) {
      throw new AppError(
        503,
        'Chapa return URL must start with https:// and be a valid URL',
        'PAYMENT_NOT_CONFIGURED'
      );
    }
    const txRef = input.txRef ?? `mc-test-${crypto.randomUUID().replace(/-/g, '').slice(0, 12)}`;
    const returnUrl = appendQueryParam(returnBase, 'tx_ref', txRef);
    const baseUrl = normalizeChapaBaseUrl(this.config.baseUrl);
    let response: Awaited<ReturnType<FetchFn>>;
    try {
      response = await this.fetchFn(`${baseUrl}/payments/hosted`, {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${this.config.secretKey}`,
          'Idempotency-Key': txRef,
        },
        body: JSON.stringify({
          amount: Math.round(input.amountEtb * 100),
          currency: 'ETB',
          merchant_reference: txRef,
          customer: {
            first_name: input.firstName ?? 'Patient',
            last_name: input.lastName ?? 'MediConnect',
            email: input.email ?? 'patient@mediconnect.et',
          },
          callback_url: this.config.callbackUrl || undefined,
          return_url: returnUrl,
          customization: {
            title: input.title ?? 'MediConnect',
            description:
              input.description ?? `Appointment consultation fee (${txRef})`,
          },
        }),
      });
    } catch {
      throw new AppError(502, 'Chapa gateway is unreachable', 'PAYMENT_GATEWAY_ERROR');
    }
    const data = asRecord(await response.json().catch(() => ({})));
    const inner = asRecord(data.data);
    const checkoutUrl = firstString(inner, ['checkout_url', 'checkoutUrl']);
    if (!response.ok || data.status !== 'success' || !checkoutUrl) {
      const detail = firstString(data, ['message', 'error', 'detail']);
      console.error('Chapa hosted checkout failed', {
        url: `${baseUrl}/payments/hosted`,
        status: response.status,
        body: data,
      });
      throw new AppError(
        502,
        detail
          ? `Chapa rejected the payment initialization request: ${detail}`
          : `Chapa rejected the payment initialization request (HTTP ${response.status})`,
        'PAYMENT_GATEWAY_ERROR'
      );
    }
    // Chapa reference is the last path segment of the hosted checkout URL.
    const chapaRef = checkoutUrl.split('/').filter(Boolean).pop() ?? txRef;
    return { providerRef: chapaRef, checkoutUrl };
  }

  async verifyTransaction(reference: string): Promise<VerifiedTransaction> {
    const baseUrl = normalizeChapaBaseUrl(this.config.baseUrl);
    let response: Awaited<ReturnType<FetchFn>>;
    try {
      response = await this.fetchFn(
        `${baseUrl}/payments/${encodeURIComponent(reference)}/verify`,
        {
          method: 'GET',
          headers: {
            authorization: `Bearer ${this.config.secretKey}`,
          },
        }
      );
    } catch {
      throw new AppError(502, 'Chapa verification is unreachable', 'PAYMENT_GATEWAY_ERROR');
    }
    const body = asRecord(await response.json().catch(() => ({})));
    if (!response.ok) {
      console.error('Chapa verification failed', {
        status: response.status,
        body,
      });
      throw new AppError(502, 'Chapa verification failed', 'PAYMENT_VERIFY_FAILED');
    }
    const data = asRecord(body.data);
    const rawStatus = (firstString(data, ['status']) ?? '').toLowerCase();
    const mappedStatus: VerifiedTransaction['status'] =
      rawStatus === 'success'
        ? 'SUCCEEDED'
        : rawStatus === 'cancelled' || rawStatus === 'canceled'
          ? 'CANCELLED'
          : rawStatus === 'pending' || rawStatus === 'incomplete'
            ? 'PENDING'
            : 'FAILED';
    const rawMode = (firstString(data, ['mode', 'environment']) ?? 'test').toLowerCase();
    const amountRaw = Number(data.amount ?? 0);
    // Chapa's verification amount includes the gateway service fee, while the
    // payment record stores the merchant/order amount. Subtract the fee so the
    // amount check compares like with like.
    const rawServiceFee = Number(data.service_fee ?? 0);
    const serviceFeeRaw = Number.isFinite(rawServiceFee) && rawServiceFee > 0 ? rawServiceFee : 0;
    const orderAmountRaw = Number.isFinite(amountRaw)
      ? Math.max(0, amountRaw - serviceFeeRaw)
      : 0;
    return {
      txRef: firstString(data, ['merchant_reference', 'tx_ref', 'trx_ref']) ?? reference,
      chapaRef: firstString(data, ['chapa_reference', 'reference', 'chapaRef']),
      amount: orderAmountRaw / 100,
      currency: (firstString(data, ['currency']) ?? '').toUpperCase(),
      status: mappedStatus,
      environment: rawMode === 'test' || rawMode === '' ? 'test' : rawMode,
      paymentMethod: firstString(data, ['payment_method', 'paymentMethod']),
      raw: body,
    };
  }

  async verifyCallback(input: {
    headers: CallbackHeaders;
    rawBody?: string;
    body: unknown;
  }): Promise<VerifiedCallback> {
    const secret = this.config.webhookSecret;
    if (!secret) {
      throw new AppError(
        500,
        'Chapa webhook secret is not configured',
        'WEBHOOK_SECRET_MISSING'
      );
    }
    const rawBody = input.rawBody ?? JSON.stringify(input.body ?? {});
    const xHeader = input.headers['x-chapa-signature'];
    const xSignature = Array.isArray(xHeader) ? xHeader[0] : xHeader;
    const legacyHeader = input.headers['chapa-signature'];
    const legacySignature = Array.isArray(legacyHeader)
      ? legacyHeader[0]
      : legacyHeader;
    const payloadSignature = signPayload(rawBody, secret);
    const secretSignature = signPayload(secret, secret);
    const validX =
      !!xSignature && timingSafeEqualHex(xSignature, payloadSignature);
    const validLegacy =
      !!legacySignature &&
      (timingSafeEqualHex(legacySignature, payloadSignature) ||
        timingSafeEqualHex(legacySignature, secretSignature));
    if (!validX && !validLegacy) {
      throw new AppError(401, 'Invalid Chapa webhook signature', 'INVALID_SIGNATURE');
    }
    const body = asRecord(input.body);
    const providerRef = firstString(body, [
      'tx_ref',
      'trx_ref',
      'merchant_reference',
      'merchantReference',
      'chapa_reference',
      'providerRef',
      'reference',
    ]);
    if (!providerRef) {
      throw new AppError(400, 'Chapa webhook is missing tx_ref', 'INVALID_CALLBACK');
    }
    return {
      providerRef,
      succeeded: callbackSucceeded(body),
      raw: input.body,
    };
  }
}

export interface PaymentGatewayEnv {
  telebirrBaseUrl: string;
  telebirrAppId: string;
  telebirrSecret: string;
  cbeBirrBaseUrl: string;
  cbeBirrAppId: string;
  cbeBirrSecret: string;
  chapaSecretKey?: string;
  chapaWebhookSecret?: string;
  chapaBaseUrl?: string;
  chapaMode?: string;
  chapaCallbackUrl?: string;
  chapaReturnUrl?: string;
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
      : new UnconfiguredPaymentProvider('TELEBIRR');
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
      : new UnconfiguredPaymentProvider('CBE_BIRR');
  const chapa = gatewayEnv.chapaSecretKey
    ? new ChapaTestPaymentProvider(
        {
          secretKey: gatewayEnv.chapaSecretKey,
          webhookSecret: gatewayEnv.chapaWebhookSecret,
          baseUrl: gatewayEnv.chapaBaseUrl || 'https://api.chapa.global/v2',
          mode: (gatewayEnv.chapaMode || 'test').toLowerCase(),
          callbackUrl: gatewayEnv.chapaCallbackUrl,
          returnUrl: gatewayEnv.chapaReturnUrl,
        },
        fetchFn
      )
    : new UnconfiguredPaymentProvider('CHAPA');
  return {
    TELEBIRR: telebirr,
    CBE_BIRR: cbeBirr,
    CHAPA: chapa,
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
    email?: string;
  }): Promise<PaymentRecord> {
    const appointment = await this.assertOwnsAppointment(
      input.appointmentId,
      input.actorUserId
    );
    if (await this.paymentRepo.hasSucceededPayment(input.appointmentId)) {
      throw new AppError(409, 'This appointment has already been paid for', 'ALREADY_PAID');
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
    const approvalPolicy = appointment.approvalPolicy ?? 'MANUAL';
    const canPay =
      appointment.status === 'Approved' ||
      (appointment.status === 'Pending' && approvalPolicy === 'AUTO_CONFIRM');
    if (!canPay) {
      throw new AppError(
        409,
        'A consultation deposit can only be paid for a pending or approved appointment',
        'INVALID_STATE_TRANSITION'
      );
    }
    const gateway = this.gateways[input.provider];
    if (!gateway) {
      throw new AppError(
        400,
        'Unsupported payment provider',
        'UNSUPPORTED_PAYMENT_PROVIDER'
      );
    }
    const existing = await this.paymentRepo.findLatestByAppointment(
      input.appointmentId
    );
    if (
      existing &&
      existing.provider === gateway.provider &&
      (existing.status === 'PENDING' || existing.status === 'CREATED') &&
      existing.checkoutUrl &&
      existing.txRef
    ) {
      // Verify the existing checkout with the gateway before reusing it. If the
      // patient already completed it, show that result instead of reopening a
      // used Chapa checkout (which reports "Payment already completed").
      if (gateway.verifyTransaction) {
        const existingRef = existing.providerRef ?? existing.txRef;
        const verified = await gateway.verifyTransaction(existingRef);
        const checked = await this.applyGatewayVerification(
          existing,
          verified,
          'INITIALIZE_VERIFIED'
        );
        if (checked.status === 'SUCCEEDED') {
          return this.withAppointmentReference(checked);
        }
        if (checked.status === 'PENDING' || checked.status === 'CREATED') {
          await this.paymentRepo
            .recordEvent?.({
              paymentId: checked.paymentId,
              eventType: 'INITIALIZE_REUSED',
              payload: { provider: gateway.provider, txRef: checked.txRef },
            })
            .catch(() => undefined);
          return this.withAppointmentReference(checked);
        }
        // FAILED, CANCELLED, or EXPIRED: start a new payment below.
      } else {
        await this.paymentRepo
          .recordEvent?.({
            paymentId: existing.paymentId,
            eventType: 'INITIALIZE_REUSED',
            payload: { provider: gateway.provider, txRef: existing.txRef },
          })
          .catch(() => undefined);
        return existing;
      }
    }

    const txRef = `mc-test-${crypto.randomUUID()}`;
    const created = await this.paymentRepo.createPayment({
      appointmentId: input.appointmentId,
      userId: input.actorUserId,
      facilityId: appointment.facilityId,
      provider: gateway.provider,
      amountEtb: requirement.amountEtb,
      currency: 'ETB',
      environment: 'test',
      patientEmail: input.email ?? null,
      txRef,
    });
    try {
      const order = await gateway.createOrder({
        paymentId: created.paymentId,
        appointmentId: input.appointmentId,
        amountEtb: requirement.amountEtb,
        txRef,
        email: input.email,
      });
      const updated = await this.paymentRepo.updatePayment(created.paymentId, {
        status: 'PENDING',
        providerRef: order.providerRef,
        checkoutUrl: order.checkoutUrl,
      });
      await this.paymentRepo.recordEvent?.({
        paymentId: created.paymentId,
        eventType: 'INITIALIZED',
        payload: { provider: gateway.provider, txRef: order.providerRef, environment: 'test' },
      });
      return updated ?? created;
    } catch (err) {
      await this.paymentRepo
        .updatePayment(created.paymentId, { status: 'FAILED' })
        .catch(() => undefined);
      await this.paymentRepo.recordEvent?.({
        paymentId: created.paymentId,
        eventType: 'INITIALIZE_FAILED',
        payload: { provider: gateway.provider, txRef },
      }).catch(() => undefined);
      throw err;
    }
  }

  private async applyGatewayVerification(
    payment: PaymentRecord,
    verified: VerifiedTransaction,
    eventType: string
  ): Promise<PaymentRecord> {
    await this.paymentRepo.recordEvent?.({
      paymentId: payment.paymentId,
      eventType,
      payload: verified.raw,
    });
    if (verified.environment && verified.environment !== 'test') {
      throw new AppError(400, 'Payment environment mismatch', 'PAYMENT_ENVIRONMENT_MISMATCH');
    }
    if (verified.currency && verified.currency !== (payment.currency ?? 'ETB')) {
      throw new AppError(400, 'Payment currency mismatch', 'PAYMENT_CURRENCY_MISMATCH');
    }
    if (Math.abs(verified.amount - payment.amountEtb) > 0.01) {
      throw new AppError(400, 'Payment amount mismatch', 'PAYMENT_AMOUNT_MISMATCH');
    }
    // Idempotency: never downgrade a payment that is already successful.
    if (payment.status === 'SUCCEEDED') {
      return payment;
    }

    const patch: {
      status: PaymentStatus;
      chapaRef: string | null;
      verifiedAt: Date;
      paymentMethod: string;
      rawCallback: unknown;
      paidAt?: Date;
    } = {
      status: verified.status,
      chapaRef: verified.chapaRef ?? null,
      verifiedAt: new Date(),
      paymentMethod: verified.paymentMethod ?? payment.provider.toLowerCase(),
      rawCallback: verified.raw,
    };
    if (verified.status === 'SUCCEEDED') {
      patch.paidAt = new Date();
    }
    const updated =
      (await this.paymentRepo.updatePayment(payment.paymentId, patch)) ?? payment;

    if (verified.status === 'SUCCEEDED') {
      await this.confirmApprovedAppointment(updated);
      await this.notifyPaymentReceived(updated);
    } else if (verified.status === 'FAILED' || verified.status === 'CANCELLED') {
      await this.notifyPaymentFailed(updated);
    }
    return updated;
  }

  private async withAppointmentReference(
    payment: PaymentRecord
  ): Promise<PaymentRecord> {
    try {
      const appointment = await this.appointmentRepo.findById(
        payment.appointmentId
      );
      if (appointment) {
        return { ...payment, appointmentReference: appointment.referenceCode };
      }
    } catch {
      // Response enrichment is non-fatal.
    }
    return payment;
  }

  async verifyPayment(input: {
    paymentId: string;
    actorUserId: string;
  }): Promise<PaymentRecord> {
    if (!this.paymentRepo.findById) {
      throw new AppError(501, 'Payment verification lookup is not configured', 'PAYMENT_NOT_CONFIGURED');
    }
    const payment = await this.paymentRepo.findById(input.paymentId);
    if (!payment) {
      throw new AppError(404, 'Payment not found', 'PAYMENT_NOT_FOUND');
    }
    if (payment.userId !== input.actorUserId) {
      throw new AppError(403, 'You can only verify your own payments', 'FORBIDDEN_PAYMENT');
    }
    if (payment.status === 'SUCCEEDED') {
      return this.withAppointmentReference(payment);
    }

    const gateway = this.gateways[payment.provider];
    if (!gateway) {
      throw new AppError(
        400,
        'Unsupported payment provider',
        'UNSUPPORTED_PAYMENT_PROVIDER'
      );
    }
    const txRef = payment.providerRef ?? payment.txRef;
    if (!gateway.verifyTransaction || !txRef) {
      return this.withAppointmentReference(payment);
    }

    const verified = await gateway.verifyTransaction(txRef);
    const updated = await this.applyGatewayVerification(
      payment,
      verified,
      'VERIFIED'
    );
    return this.withAppointmentReference(updated);
  }

  async verifyByTxRef(input: {
    txRef: string;
    actorUserId: string;
  }): Promise<PaymentRecord> {
    const txRef = input.txRef?.trim();
    if (!txRef) {
      throw new AppError(400, 'Transaction reference is required', 'TX_REF_REQUIRED');
    }
    if (!this.paymentRepo.findByTxRef) {
      throw new AppError(501, 'Payment verification lookup is not configured', 'PAYMENT_NOT_CONFIGURED');
    }
    const payment = await this.paymentRepo.findByTxRef(txRef);
    if (!payment) {
      throw new AppError(404, 'Payment not found', 'PAYMENT_NOT_FOUND');
    }
    if (payment.userId !== input.actorUserId) {
      throw new AppError(403, 'You can only verify your own payments', 'FORBIDDEN_PAYMENT');
    }
    const verified = await this.verifyPayment({
      paymentId: payment.paymentId,
      actorUserId: input.actorUserId,
    });
    return this.withAppointmentReference(verified);
  }

  async handleChapaCallback(input: { txRef: string }): Promise<PaymentRecord> {
    const txRef = input.txRef?.trim();
    if (!txRef) {
      throw new AppError(400, 'Transaction reference is required', 'TX_REF_REQUIRED');
    }
    if (!this.paymentRepo.findByTxRef) {
      throw new AppError(501, 'Payment verification lookup is not configured', 'PAYMENT_NOT_CONFIGURED');
    }
    const payment = await this.paymentRepo.findByTxRef(txRef);
    if (!payment) {
      throw new AppError(404, 'Payment not found', 'PAYMENT_NOT_FOUND');
    }
    await this.paymentRepo.recordEvent?.({
      paymentId: payment.paymentId,
      eventType: 'CALLBACK_RECEIVED',
      payload: { txRef },
    });
    // Duplicate callback requests are idempotent and never re-process a
    // successful payment.
    if (payment.status === 'SUCCEEDED') {
      return this.withAppointmentReference(payment);
    }
    const gateway = this.gateways[payment.provider];
    if (!gateway) {
      throw new AppError(
        400,
        'Unsupported payment provider',
        'UNSUPPORTED_PAYMENT_PROVIDER'
      );
    }
    if (!gateway.verifyTransaction) {
      throw new AppError(
        400,
        'Payment provider cannot verify transactions',
        'VERIFY_NOT_SUPPORTED'
      );
    }
    const verified = await gateway.verifyTransaction(
      payment.providerRef ?? payment.txRef ?? txRef
    );
    const updated = await this.applyGatewayVerification(
      payment,
      verified,
      'CALLBACK_VERIFIED'
    );
    return this.withAppointmentReference(updated);
  }

  private async confirmApprovedAppointment(payment: PaymentRecord) {
    try {
      const appointment = await this.appointmentRepo.findById(payment.appointmentId);
      if (!appointment) return;
      const approvalPolicy = appointment.approvalPolicy ?? 'MANUAL';
      const shouldConfirm =
        appointment.status === 'Approved' ||
        (appointment.status === 'Pending' && approvalPolicy === 'AUTO_CONFIRM');
      if (shouldConfirm) {
        await this.appointmentRepo.updateStatus({
          appointmentId: appointment.appointmentId,
          status: 'Confirmed',
          releaseSlot: false,
          actorUserId: payment.userId,
        });
      }
    } catch {
      // Do not fail payment persistence if appointment status update races
    }
  }

  async handleCallback(input: {
    provider: PaymentProvider;
    headers: CallbackHeaders;
    rawBody?: string;
    body: unknown;
  }): Promise<PaymentRecord> {
    const gateway = this.gateways[input.provider];
    if (!gateway) {
      throw new AppError(
        400,
        'Unsupported payment provider',
        'UNSUPPORTED_PAYMENT_PROVIDER'
      );
    }
    const verified = await gateway.verifyCallback({
      headers: input.headers,
      rawBody: input.rawBody,
      body: input.body,
    });
    const payment =
      (await this.paymentRepo.findByProviderRef(
        gateway.provider,
        verified.providerRef
      )) ??
      (await this.paymentRepo.findByTxRef?.(verified.providerRef));
    if (!payment) {
      throw new AppError(404, 'Payment not found', 'PAYMENT_NOT_FOUND');
    }
    await this.paymentRepo.recordEvent?.({
      paymentId: payment.paymentId,
      eventType: 'WEBHOOK_RECEIVED',
      payload: verified.raw,
    });
    if (payment.status === 'SUCCEEDED') {
      return payment;
    }

    // For gateways supporting server-side verification (Chapa), never trust
    // webhook payload alone without verifying directly with the gateway.
    if (gateway.verifyTransaction && (payment.providerRef ?? payment.txRef)) {
      const checked = await gateway.verifyTransaction(
        payment.providerRef ?? payment.txRef!
      );
      return this.applyGatewayVerification(
        payment,
        checked,
        'WEBHOOK_VERIFIED'
      );
    }

    const updated =
      (await this.paymentRepo.updatePayment(payment.paymentId, {
        status: verified.succeeded ? 'SUCCEEDED' : 'FAILED',
        paidAt: verified.succeeded ? new Date() : undefined,
        rawCallback: verified.raw,
      })) ?? payment;

    if (verified.succeeded) {
      await this.confirmApprovedAppointment(updated);
      await this.notifyPaymentReceived(updated);
    } else {
      await this.notifyPaymentFailed(updated);
    }
    return updated;
  }

  private async notifyPaymentFailed(payment: PaymentRecord) {
    if (!this.notificationService) return;
    try {
      const appointment = await this.appointmentRepo.findById(payment.appointmentId);
      const reference = appointment?.referenceCode ?? payment.appointmentId;
      await this.notificationService.dispatch({
        recipientUserId: payment.userId,
        appointmentId: payment.appointmentId,
        titleEn: 'Payment failed',
        titleAm: 'ክፍያ አልተሳካም',
        bodyEn: `Your payment of ${payment.amountEtb} ETB for appointment ${reference} was not completed.`,
        bodyAm: `የቀጠሮ ${reference} ክፍያ ${payment.amountEtb} ብር አልተጠናቀቀም።`,
      });
    } catch {
      // Non-fatal
    }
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
