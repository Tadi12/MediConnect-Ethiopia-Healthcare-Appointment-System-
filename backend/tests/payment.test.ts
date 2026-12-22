import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { describe, it } from 'node:test';
import { AppointmentRepository } from '../src/repositories/appointment.repository';
import { AppError } from '../src/services/auth.service';
import {
  ChapaTestPaymentProvider,
  createPaymentGateways,
  FetchFn,
  HttpPaymentProvider,
  PaymentRecord,
  PaymentRepository,
  PaymentService,
  signPayload,
  UnconfiguredPaymentProvider,
} from '../src/services/payment.service';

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
  }): Promise<PaymentRecord> {
    const now = new Date();
    const record: PaymentRecord = {
      paymentId: crypto.randomUUID(),
      appointmentId: input.appointmentId,
      userId: input.userId,
      facilityId: input.facilityId,
      provider: input.provider,
      amountEtb: input.amountEtb,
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

const appointmentId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const patientUserId = '11111111-1111-1111-1111-111111111111';
const otherUserId = '22222222-2222-2222-2222-222222222222';

function appointmentStub(status: string) {
  return {
    findById: async () => ({
      appointmentId,
      patientId: patientUserId,
      doctorId: '33333333-3333-3333-3333-333333333333',
      facilityId: '44444444-4444-4444-4444-444444444444',
      slotId: '55555555-5555-5555-5555-555555555555',
      referenceCode: 'MC-TEST1234',
      idempotencyKey: '66666666-6666-6666-6666-666666666666',
      appointmentDate: '2026-12-20',
      startTime: '09:00',
      endTime: '09:30',
      visitType: 'INITIAL',
      reasonForVisit: null,
      rejectionReason: null,
      approvalPolicy: 'AUTO_CONFIRM',
      status,
      qrTokenHash: null,
      createdAt: new Date(),
    }),
    findPatientIdByUserId: async (userId: string) => userId,
  } as unknown as AppointmentRepository;
}

function chapaFetch(options: {
  checkoutUrl?: string;
  verifyStatus?: string;
  amount?: number;
  serviceFee?: number;
  currency?: string;
  mode?: string;
} = {}) {
  const calls: {
    url: string;
    init?: { method?: string; headers?: Record<string, string>; body?: string };
  }[] = [];
  const fetchFn: FetchFn = async (url, init) => {
    calls.push({ url, init });
    if (url.endsWith('/payments/hosted')) {
      return {
        ok: true,
        status: 200,
        json: async () => ({
          status: 'success',
          data: {
            checkout_url:
              options.checkoutUrl ?? 'https://checkout.chapa.co/test/checkout-1',
          },
        }),
      };
    }
    if (url.includes('/payments/') && url.endsWith('/verify')) {
      const _parts = url.split('/');
      const txRef = decodeURIComponent(_parts[_parts.length - 2] ?? '');
      return {
        ok: true,
        status: 200,
        json: async () => ({
          status: 'success',
          data: {
            tx_ref: txRef,
            reference: 'CH-REF-1',
            amount: options.amount ?? 50000,
            service_fee: options.serviceFee ?? 0,
            currency: options.currency ?? 'ETB',
            status: options.verifyStatus ?? 'success',
            mode: options.mode ?? 'test',
            payment_method: 'test',
          },
        }),
      };
    }
    throw new Error(`Unexpected payment URL: ${url}`);
  };
  return { fetchFn, calls };
}

function chapaConfig() {
  return {
    secretKey: 'CHAPA_TEST_unit',
    webhookSecret: 'whsec_test',
    baseUrl: 'https://api.chapa.global/v2',
    mode: 'test',
    callbackUrl: 'https://api.example.com/api/payments/chapa/callback',
    returnUrl: 'mediconnect://payment-result',
  };
}

function emptyGatewayConfig() {
  return {
    telebirrBaseUrl: '',
    telebirrAppId: '',
    telebirrSecret: '',
    cbeBirrBaseUrl: '',
    cbeBirrAppId: '',
    cbeBirrSecret: '',
  };
}

describe('UnconfiguredPaymentProvider', () => {
  it('fails clearly instead of generating a mock checkout URL', async () => {
    const provider = new UnconfiguredPaymentProvider('CHAPA');
    await assert.rejects(
      () =>
        provider.createOrder({
          paymentId: 'p1',
          appointmentId,
          amountEtb: 500,
        }),
      (err: unknown) =>
        err instanceof AppError &&
        err.statusCode === 503 &&
        err.code === 'PAYMENT_NOT_CONFIGURED'
    );
    await assert.rejects(
      () => provider.verifyCallback({ headers: {}, body: {} }),
      /not configured on the server/
    );
  });
});

describe('ChapaTestPaymentProvider', () => {
  it('uses checkout_url returned by Chapa and sends callback and return URLs', async () => {
    const { fetchFn, calls } = chapaFetch();
    const provider = new ChapaTestPaymentProvider(chapaConfig(), fetchFn);
    const order = await provider.createOrder({
      paymentId: 'p1',
      appointmentId,
      amountEtb: 500,
      txRef: 'mc-test-abc',
      email: 'patient@mediconnect.et',
    });
    assert.equal(order.providerRef, 'checkout-1');
    assert.equal(order.checkoutUrl, 'https://checkout.chapa.co/test/checkout-1');
    assert.equal(calls[0].url, 'https://api.chapa.global/v2/payments/hosted');
    assert.equal(calls[0].init?.headers?.authorization, 'Bearer CHAPA_TEST_unit');
    const body = JSON.parse(calls[0].init?.body ?? '{}');
    assert.equal(body.merchant_reference, 'mc-test-abc');
    assert.equal(body.amount, 50000);
    assert.equal(body.currency, 'ETB');
    assert.equal(
      body.callback_url,
      'https://api.example.com/api/payments/chapa/callback'
    );
    assert.equal(
      body.return_url,
      'https://api.example.com/api/payments/chapa/callback?tx_ref=mc-test-abc'
    );
  });

  it('rejects a Chapa response without checkout_url instead of building one manually', async () => {
    const fetchFn: FetchFn = async () => ({
      ok: true,
      status: 200,
      json: async () => ({ status: 'success', data: {} }),
    });
    const provider = new ChapaTestPaymentProvider(chapaConfig(), fetchFn);
    await assert.rejects(
      () =>
        provider.createOrder({
          paymentId: 'p1',
          appointmentId,
          amountEtb: 500,
        }),
      /Chapa rejected the payment initialization request/
    );
  });

  it('subtracts the Chapa service fee from the verified amount', async () => {
    const { fetchFn } = chapaFetch({ amount: 51250, serviceFee: 1250 });
    const provider = new ChapaTestPaymentProvider(chapaConfig(), fetchFn);
    const verified = await provider.verifyTransaction('TEST-ref-1');
    assert.equal(verified.amount, 500);
    assert.equal(verified.status, 'SUCCEEDED');
  });

  it('refuses to initialize without a Chapa test secret key', () => {
    assert.throws(
      () =>
        new ChapaTestPaymentProvider(
          { ...chapaConfig(), secretKey: 'CHAPA_LIVE_unit' },
          chapaFetch().fetchFn
        ),
      /non-test secret key/i
    );
  });
});

describe('HttpPaymentProvider', () => {
  const secret = 'test-secret';

  it('creates an order through the gateway API', async () => {
    const calls: { url: string; body: unknown }[] = [];
    const fetchFn = async (url: string, init?: { body?: string }) => {
      calls.push({ url, body: JSON.parse(init?.body ?? '{}') });
      return {
        ok: true,
        status: 200,
        json: async () => ({
          transactionId: 'txn-123',
          paymentUrl: 'https://pay.example/checkout/txn-123',
        }),
      };
    };
    const provider = new HttpPaymentProvider(
      'TELEBIRR',
      { baseUrl: 'https://telebirr.example/', appId: 'app1', secret },
      fetchFn as never
    );
    const order = await provider.createOrder({
      paymentId: 'p1',
      appointmentId,
      amountEtb: 750,
    });
    assert.equal(order.providerRef, 'txn-123');
    assert.equal(order.checkoutUrl, 'https://pay.example/checkout/txn-123');
    assert.equal(calls[0].url, 'https://telebirr.example/checkout');
    assert.deepEqual(
      (calls[0].body as Record<string, unknown>).amount,
      750
    );
  });

  it('verifies HMAC signatures and rejects bad ones', async () => {
    const provider = new HttpPaymentProvider('CBE_BIRR', {
      baseUrl: 'https://cbe.example',
      appId: 'app2',
      secret,
    });
    const body = { providerRef: 'txn-9', status: 'PAID' };
    const rawBody = JSON.stringify(body);
    const verified = await provider.verifyCallback({
      headers: { 'x-signature': signPayload(rawBody, secret) },
      rawBody,
      body,
    });
    assert.equal(verified.succeeded, true);
    await assert.rejects(
      () =>
        provider.verifyCallback({
          headers: { 'x-signature': 'deadbeef' },
          rawBody,
          body,
        }),
      /Invalid payment callback signature/
    );
  });
});

describe('createPaymentGateways', () => {
  it('uses unconfigured gateways when provider config is missing and never a mock provider', async () => {
    const gateways = createPaymentGateways(emptyGatewayConfig());
    assert.equal(gateways.TELEBIRR.provider, 'TELEBIRR');
    assert.equal(gateways.CBE_BIRR.provider, 'CBE_BIRR');
    assert.equal(gateways.CHAPA.provider, 'CHAPA');
    assert.equal('MOCK' in gateways, false);
    for (const provider of ['TELEBIRR', 'CBE_BIRR', 'CHAPA'] as const) {
      assert.ok(gateways[provider] instanceof UnconfiguredPaymentProvider);
      await assert.rejects(
        () =>
          gateways[provider].createOrder({
            paymentId: 'p1',
            appointmentId,
            amountEtb: 500,
          }),
        (err: unknown) =>
          err instanceof AppError &&
          err.statusCode === 503 &&
          err.code === 'PAYMENT_NOT_CONFIGURED'
      );
    }
  });

  it('uses HTTP gateways when provider config is complete and Chapa when its test key is set', () => {
    const gateways = createPaymentGateways({
      telebirrBaseUrl: 'https://telebirr.example',
      telebirrAppId: 'app1',
      telebirrSecret: 's1',
      cbeBirrBaseUrl: '',
      cbeBirrAppId: '',
      cbeBirrSecret: '',
      chapaSecretKey: 'CHAPA_TEST_unit',
      chapaWebhookSecret: 'whsec_test',
      chapaBaseUrl: 'https://api.chapa.global/v2',
      chapaMode: 'test',
      chapaCallbackUrl: 'https://api.example.com/api/payments/chapa/callback',
      chapaReturnUrl: 'mediconnect://payment-result',
    });
    assert.equal(gateways.TELEBIRR.provider, 'TELEBIRR');
    assert.equal(gateways.TELEBIRR instanceof HttpPaymentProvider, true);
    assert.equal(gateways.CBE_BIRR.provider, 'CBE_BIRR');
    assert.ok(gateways.CBE_BIRR instanceof UnconfiguredPaymentProvider);
    assert.equal(gateways.CHAPA.provider, 'CHAPA');
    assert.ok(gateways.CHAPA instanceof ChapaTestPaymentProvider);
  });
});

describe('PaymentService.initiate', () => {
  function chapaGateways() {
    return createPaymentGateways(
      {
        ...emptyGatewayConfig(),
        chapaSecretKey: 'CHAPA_TEST_unit',
        chapaWebhookSecret: 'whsec_test',
        chapaBaseUrl: 'https://api.chapa.global/v2',
        chapaMode: 'test',
        chapaCallbackUrl: 'https://api.example.com/api/payments/chapa/callback',
        chapaReturnUrl: 'mediconnect://payment-result',
      },
      chapaFetch().fetchFn
    );
  }

  function service(
    repo: FakePaymentRepository,
    status = 'Pending'
  ) {
    return new PaymentService(
      repo,
      appointmentStub(status),
      chapaGateways()
    );
  }

  it('creates a pending Chapa payment with the checkout URL returned by Chapa', async () => {
    const repo = new FakePaymentRepository();
    const payment = await service(repo).initiate({
      appointmentId,
      actorUserId: patientUserId,
      provider: 'CHAPA',
    });
    assert.equal(payment.status, 'PENDING');
    assert.equal(payment.amountEtb, 500);
    assert.equal(payment.provider, 'CHAPA');
    assert.equal(payment.providerRef, 'checkout-1');
    assert.equal(
      payment.checkoutUrl,
      'https://checkout.chapa.co/test/checkout-1'
    );
  });

  it('fails clearly when Chapa is not configured and never returns a mock checkout URL', async () => {
    const repo = new FakePaymentRepository();
    const svc = new PaymentService(
      repo,
      appointmentStub('Pending'),
      createPaymentGateways(emptyGatewayConfig())
    );
    await assert.rejects(
      () =>
        svc.initiate({
          appointmentId,
          actorUserId: patientUserId,
          provider: 'CHAPA',
        }),
      (err: unknown) =>
        err instanceof AppError &&
        err.statusCode === 503 &&
        err.code === 'PAYMENT_NOT_CONFIGURED'
    );
    assert.equal(repo.payments.length, 1);
    assert.equal(repo.payments[0].status, 'FAILED');
    assert.equal(repo.payments[0].checkoutUrl, null);
  });

  it('rejects initiation by a non-owner', async () => {
    const repo = new FakePaymentRepository();
    await assert.rejects(
      () =>
        service(repo).initiate({
          appointmentId,
          actorUserId: otherUserId,
          provider: 'CHAPA',
        }),
      /only pay for your own appointments/
    );
  });

  it('rejects initiation for a non-pending appointment', async () => {
    const repo = new FakePaymentRepository();
    await assert.rejects(
      () =>
        service(repo, 'Confirmed').initiate({
          appointmentId,
          actorUserId: patientUserId,
          provider: 'CHAPA',
        }),
      /pending or approved appointment/
    );
  });

  it('rejects when no deposit is required', async () => {
    const repo = new FakePaymentRepository();
    repo.requirement = { depositRequired: false, amountEtb: 500 };
    await assert.rejects(
      () =>
        service(repo).initiate({
          appointmentId,
          actorUserId: patientUserId,
          provider: 'CHAPA',
        }),
      /does not require a consultation deposit/
    );
  });

  it('rejects a second deposit after one succeeded', async () => {
    const repo = new FakePaymentRepository();
    await repo.createPayment({
      appointmentId,
      userId: patientUserId,
      facilityId: '44444444-4444-4444-4444-444444444444',
      provider: 'CHAPA',
      amountEtb: 500,
    });
    const existing = repo.payments[0];
    existing.status = 'SUCCEEDED';
    await assert.rejects(
      () =>
        service(repo).initiate({
          appointmentId,
          actorUserId: patientUserId,
          provider: 'CHAPA',
        }),
      /already been paid/
    );
  });
});

describe('PaymentService.handleCallback', () => {
  const telebirrSecret = 'test-secret';

  function service(repo: FakePaymentRepository) {
    return new PaymentService(
      repo,
      appointmentStub('Pending'),
      createPaymentGateways({
        ...emptyGatewayConfig(),
        telebirrBaseUrl: 'https://telebirr.example',
        telebirrAppId: 'app1',
        telebirrSecret,
      })
    );
  }

  async function pendingTelebirrPayment(repo: FakePaymentRepository) {
    const created = await repo.createPayment({
      appointmentId,
      userId: patientUserId,
      facilityId: '44444444-4444-4444-4444-444444444444',
      provider: 'TELEBIRR',
      amountEtb: 500,
    });
    created.status = 'PENDING';
    created.providerRef = 'txn-123';
    return created;
  }

  it('marks the payment succeeded and is idempotent', async () => {
    const repo = new FakePaymentRepository();
    await pendingTelebirrPayment(repo);
    const svc = service(repo);
    const body = { providerRef: 'txn-123', status: 'PAID' };
    const rawBody = JSON.stringify(body);
    const callback = {
      provider: 'TELEBIRR' as const,
      headers: { 'x-signature': signPayload(rawBody, telebirrSecret) },
      rawBody,
      body,
    };
    const first = await svc.handleCallback(callback);
    assert.equal(first.status, 'SUCCEEDED');
    assert.ok(first.paidAt);
    const second = await svc.handleCallback(callback);
    assert.equal(second.status, 'SUCCEEDED');
    assert.equal(repo.payments.length, 1);
  });

  it('rejects an unknown provider reference', async () => {
    const repo = new FakePaymentRepository();
    const svc = service(repo);
    const body = { providerRef: 'txn_missing', status: 'PAID' };
    const rawBody = JSON.stringify(body);
    await assert.rejects(
      () =>
        svc.handleCallback({
          provider: 'TELEBIRR',
          headers: { 'x-signature': signPayload(rawBody, telebirrSecret) },
          rawBody,
          body,
        }),
      /Payment not found/
    );
  });
});
