import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { describe, it } from 'node:test';
import { AppointmentRepository } from '../src/repositories/appointment.repository';
import {
  createPaymentGateways,
  HttpPaymentProvider,
  MockPaymentProvider,
  PaymentRecord,
  PaymentRepository,
  PaymentService,
  signPayload,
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
      status,
      qrTokenHash: null,
      createdAt: new Date(),
    }),
    findPatientIdByUserId: async (userId: string) => userId,
  } as unknown as AppointmentRepository;
}

describe('MockPaymentProvider', () => {
  it('creates a mock checkout order', async () => {
    const provider = new MockPaymentProvider();
    const order = await provider.createOrder({
      paymentId: 'p1',
      appointmentId,
      amountEtb: 500,
    });
    assert.match(order.providerRef, /^mock_mock_p1_/);
    assert.match(order.checkoutUrl, /mock-pay\.mediconnect\.et\/checkout\//);
  });

  it('verifies a succeeded callback without a signature', async () => {
    const provider = new MockPaymentProvider();
    const verified = await provider.verifyCallback({
      headers: {},
      body: { providerRef: 'mock_x', status: 'SUCCEEDED' },
    });
    assert.equal(verified.providerRef, 'mock_x');
    assert.equal(verified.succeeded, true);
  });

  it('rejects a callback without a provider reference', async () => {
    const provider = new MockPaymentProvider();
    await assert.rejects(
      () => provider.verifyCallback({ headers: {}, body: { status: 'SUCCEEDED' } }),
      /missing a provider reference/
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
  it('falls back to mock gateways when provider config is missing', () => {
    const gateways = createPaymentGateways({
      telebirrBaseUrl: '',
      telebirrAppId: '',
      telebirrSecret: '',
      cbeBirrBaseUrl: '',
      cbeBirrAppId: '',
      cbeBirrSecret: '',
    });
    assert.equal(gateways.TELEBIRR.provider, 'MOCK');
    assert.equal(gateways.CBE_BIRR.provider, 'MOCK');
    assert.equal(gateways.MOCK.provider, 'MOCK');
  });

  it('uses HTTP gateways when provider config is complete', () => {
    const gateways = createPaymentGateways({
      telebirrBaseUrl: 'https://telebirr.example',
      telebirrAppId: 'app1',
      telebirrSecret: 's1',
      cbeBirrBaseUrl: '',
      cbeBirrAppId: '',
      cbeBirrSecret: '',
    });
    assert.equal(gateways.TELEBIRR.provider, 'TELEBIRR');
    assert.equal(gateways.CBE_BIRR.provider, 'MOCK');
  });
});

describe('PaymentService.initiate', () => {
  function service(
    repo: FakePaymentRepository,
    status = 'Pending'
  ) {
    return new PaymentService(
      repo,
      appointmentStub(status),
      createPaymentGateways({
        telebirrBaseUrl: '',
        telebirrAppId: '',
        telebirrSecret: '',
        cbeBirrBaseUrl: '',
        cbeBirrAppId: '',
        cbeBirrSecret: '',
      })
    );
  }

  it('creates a pending payment for the deposit amount', async () => {
    const repo = new FakePaymentRepository();
    const payment = await service(repo).initiate({
      appointmentId,
      actorUserId: patientUserId,
      provider: 'TELEBIRR',
    });
    assert.equal(payment.status, 'PENDING');
    assert.equal(payment.amountEtb, 500);
    assert.equal(payment.provider, 'MOCK');
    assert.ok(payment.providerRef);
    assert.ok(payment.checkoutUrl);
  });

  it('rejects initiation by a non-owner', async () => {
    const repo = new FakePaymentRepository();
    await assert.rejects(
      () =>
        service(repo).initiate({
          appointmentId,
          actorUserId: otherUserId,
          provider: 'TELEBIRR',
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
          provider: 'TELEBIRR',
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
          provider: 'TELEBIRR',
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
      provider: 'MOCK',
      amountEtb: 500,
    });
    const existing = repo.payments[0];
    existing.status = 'SUCCEEDED';
    await assert.rejects(
      () =>
        service(repo).initiate({
          appointmentId,
          actorUserId: patientUserId,
          provider: 'CBE_BIRR',
        }),
      /already been paid/
    );
  });
});

describe('PaymentService.handleCallback', () => {
  it('marks the payment succeeded and is idempotent', async () => {
    const repo = new FakePaymentRepository();
    const svc = new PaymentService(
      repo,
      appointmentStub('Pending'),
      createPaymentGateways({
        telebirrBaseUrl: '',
        telebirrAppId: '',
        telebirrSecret: '',
        cbeBirrBaseUrl: '',
        cbeBirrAppId: '',
        cbeBirrSecret: '',
      })
    );
    const payment = await svc.initiate({
      appointmentId,
      actorUserId: patientUserId,
      provider: 'TELEBIRR',
    });
    const callback = {
      provider: 'TELEBIRR' as const,
      headers: {},
      body: { providerRef: payment.providerRef, status: 'SUCCEEDED' },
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
    const svc = new PaymentService(
      repo,
      appointmentStub('Pending'),
      createPaymentGateways({
        telebirrBaseUrl: '',
        telebirrAppId: '',
        telebirrSecret: '',
        cbeBirrBaseUrl: '',
        cbeBirrAppId: '',
        cbeBirrSecret: '',
      })
    );
    await assert.rejects(
      () =>
        svc.handleCallback({
          provider: 'MOCK',
          headers: {},
          body: { providerRef: 'mock_missing', status: 'SUCCEEDED' },
        }),
      /Payment not found/
    );
  });
});
