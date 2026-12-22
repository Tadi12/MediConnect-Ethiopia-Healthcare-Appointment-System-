import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { describe, it } from 'node:test';
import request from 'supertest';
import { createApp } from '../src/app';
import {
  AppointmentRecord,
  AppointmentRepository,
} from '../src/repositories/appointment.repository';
import {
  ChapaTestPaymentProvider,
  PaymentProvider,
  PaymentRecord,
  PaymentRepository,
  signPayload,
} from '../src/services/payment.service';
import { signAccessToken } from '../src/utils/crypto';

const facilityId = '11111111-1111-1111-1111-111111111111';
const patientUser = 'aaaa0000-0000-0000-0000-000000000001';
const patientId = 'aaaa0000-0000-0000-0000-000000000002';
const otherUser = 'aaaa0000-0000-0000-0000-000000000009';
const doctorId = 'bbbb0000-0000-0000-0000-000000000002';
const patientToken = signAccessToken({ sub: patientUser, role: 'PATIENT', email: 'p@test.et' });
const otherPatientToken = signAccessToken({ sub: otherUser, role: 'PATIENT', email: 'o@test.et' });
const webhookSecret = 'whsec_test_secret';

interface FakeAppointment extends AppointmentRecord {
  status: AppointmentRecord['status'];
}

function makeAppointment(status: AppointmentRecord['status']): FakeAppointment {
  return {
    appointmentId: crypto.randomUUID(),
    patientId,
    doctorId,
    facilityId,
    slotId: crypto.randomUUID(),
    referenceCode: 'MC-2026-000999',
    idempotencyKey: crypto.randomUUID(),
    appointmentDate: '2026-12-28',
    startTime: '10:00',
    endTime: '10:30',
    visitType: 'INITIAL',
    reasonForVisit: 'Checkup',
    rejectionReason: null,
    status,
    qrTokenHash: null,
    createdAt: new Date(),
  };
}

function appointmentRepoFor(appointment: FakeAppointment): AppointmentRepository {
  return {
    findById: async (id: string) =>
      id === appointment.appointmentId ? appointment : null,
    findPatientIdByUserId: async (userId: string) =>
      userId === patientUser ? patientId : null,
    updateStatus: async (input: {
      appointmentId: string;
      status: AppointmentRecord['status'];
    }) => {
      if (input.appointmentId === appointment.appointmentId) {
        appointment.status = input.status;
      }
      return appointment;
    },
  } as unknown as AppointmentRepository;
}

class FakePaymentRepo implements PaymentRepository {
  payments: PaymentRecord[] = [];
  events: { paymentId: string; eventType: string }[] = [];

  async getDepositRequirement() {
    return { depositRequired: true, amountEtb: 500 };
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
    const now = new Date();
    const rec: PaymentRecord = {
      paymentId: crypto.randomUUID(),
      appointmentId: input.appointmentId,
      userId: input.userId,
      facilityId: input.facilityId,
      provider: input.provider,
      amountEtb: input.amountEtb,
      currency: input.currency ?? 'ETB',
      environment: input.environment ?? 'test',
      patientEmail: input.patientEmail ?? null,
      txRef: input.txRef ?? null,
      chapaRef: null,
      status: 'CREATED',
      providerRef: null,
      checkoutUrl: null,
      paidAt: null,
      verifiedAt: null,
      paymentMethod: null,
      createdAt: now,
      updatedAt: now,
    };
    this.payments.push(rec);
    return rec;
  }

  async updatePayment(paymentId: string, patch: Partial<PaymentRecord>) {
    const rec = this.payments.find((p) => p.paymentId === paymentId);
    if (!rec) return null;
    Object.assign(rec, patch, { updatedAt: new Date() });
    return rec;
  }

  async findById(id: string) {
    return this.payments.find((p) => p.paymentId === id) ?? null;
  }

  async findByTxRef(txRef: string) {
    return (
      this.payments.find(
        (p) => p.txRef === txRef || p.providerRef === txRef
      ) ?? null
    );
  }

  async findLatestByAppointment(appointmentId: string) {
    return (
      [...this.payments]
        .reverse()
        .find((p) => p.appointmentId === appointmentId) ?? null
    );
  }

  async findByProviderRef(provider: PaymentProvider, ref: string) {
    return (
      this.payments.find(
        (p) => p.provider === provider && p.providerRef === ref
      ) ?? null
    );
  }

  async hasSucceededPayment(appointmentId: string) {
    return this.payments.some(
      (p) => p.appointmentId === appointmentId && p.status === 'SUCCEEDED'
    );
  }

  async recordEvent(input: { paymentId: string; eventType: string }) {
    this.events.push({
      paymentId: input.paymentId,
      eventType: input.eventType,
    });
  }
}

interface Harness {
  app: ReturnType<typeof createApp>;
  repo: FakePaymentRepo;
  appointment: FakeAppointment;
  remote: {
    status: string;
    amount: number;
    serviceFee: number;
    currency: string;
    mode: string;
  };
  calls: { initialize: number; verify: number; lastInitBody?: Record<string, unknown> };
}

function createHarness(status: AppointmentRecord['status'] = 'Approved'): Harness {
  const appointment = makeAppointment(status);
  const repo = new FakePaymentRepo();
      const remote = {
      status: 'success',
      amount: 500,
      serviceFee: 0,
      currency: 'ETB',
      mode: 'test',
    };
  const calls: Harness['calls'] = { initialize: 0, verify: 0 };
  const chapa = new ChapaTestPaymentProvider(
    {
      secretKey: 'CHAPA_TEST_unit',
      webhookSecret,
      baseUrl: 'https://api.chapa.global/v2',
      mode: 'test',
      callbackUrl: 'https://example.onrender.com/api/payments/chapa/callback',
      returnUrl: 'mediconnect://payment-result',
    },
    async (url, init) => {
      if (url.endsWith('/payments/hosted')) {
        calls.initialize += 1;
        calls.lastInitBody = JSON.parse(init?.body ?? '{}') as Record<
          string,
          unknown
        >;
        return {
          ok: true,
          status: 200,
          json: async () => ({
            status: 'success',
            data: { checkout_url: 'https://checkout.chapa.global/test/checkout-1' },
          }),
        };
      }
      if (url.includes('/payments/') && url.endsWith('/verify')) {
        calls.verify += 1;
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
              amount: remote.amount * 100 + remote.serviceFee * 100,
              service_fee: remote.serviceFee * 100,
              currency: remote.currency,
              status: remote.status,
              mode: remote.mode,
              payment_method: 'test',
            },
          }),
        };
      }
      throw new Error(`Unexpected Chapa URL: ${url}`);
    }
  );
  const app = createApp({
    appointmentRepo: appointmentRepoFor(appointment),
    paymentRepo: repo,
    paymentGateways: {
      CHAPA: chapa,
      TELEBIRR: chapa,
      CBE_BIRR: chapa,
    },
  });
  return { app, repo, appointment, remote, calls };
}

async function initialize(h: Harness) {
  return request(h.app)
    .post('/api/payments/chapa/initialize')
    .set('Authorization', `Bearer ${patientToken}`)
    .send({ appointmentId: h.appointment.appointmentId });
}

describe('Chapa deep-link payment flow', () => {
  it('initializes a test checkout with callback and deep-link return URLs', async () => {
    const h = createHarness();
    const res = await initialize(h);
    assert.equal(res.status, 201);
    assert.equal(res.body.checkoutUrl, 'https://checkout.chapa.global/test/checkout-1');
    assert.match(res.body.txRef, /^mc-test-/);
    assert.equal(
      h.calls.lastInitBody?.return_url,
      `https://example.onrender.com/api/payments/chapa/callback?tx_ref=${res.body.txRef}`
    );
    assert.equal(
      h.calls.lastInitBody?.callback_url,
      'https://example.onrender.com/api/payments/chapa/callback'
    );
  });

  it('reuses an active pending payment instead of creating a duplicate', async () => {
    const h = createHarness();
    h.remote.status = 'pending';
    const first = await initialize(h);
    const second = await initialize(h);
    assert.equal(second.status, 201);
    assert.equal(second.body.paymentId, first.body.paymentId);
    assert.equal(second.body.txRef, first.body.txRef);
    assert.equal(second.body.status, 'PENDING');
    assert.equal(h.repo.payments.length, 1);
    assert.equal(h.calls.initialize, 1);
  });

  it('verifies an existing pending payment before reusing its checkout', async () => {
    const h = createHarness('Approved');
    const first = await initialize(h);
    const second = await initialize(h);
    assert.equal(second.status, 201);
    assert.equal(second.body.paymentId, first.body.paymentId);
    assert.equal(second.body.status, 'SUCCEEDED');
    assert.equal(h.calls.initialize, 1);
    assert.equal(h.repo.payments.length, 1);
    assert.equal(h.appointment.status, 'Confirmed');
  });

  it('creates a new checkout when an existing pending payment failed at Chapa', async () => {
    const h = createHarness('Approved');
    const first = await initialize(h);
    h.remote.status = 'failed';
    const second = await initialize(h);
    assert.equal(second.status, 201);
    assert.notEqual(second.body.paymentId, first.body.paymentId);
    assert.equal(second.body.status, 'PENDING');
    assert.equal(h.calls.initialize, 2);
    assert.equal(h.repo.payments.length, 2);
  });

  it('verifies a successful payment, confirms an approved appointment, and is idempotent', async () => {
    const h = createHarness('Approved');
    const init = await initialize(h);
    const first = await request(h.app)
      .get(`/api/payments/chapa/verify/${init.body.txRef}`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(first.status, 200);
    assert.equal(first.body.status, 'SUCCEEDED');
    assert.ok(first.body.paidAt);
    assert.ok(first.body.verifiedAt);
    assert.equal(first.body.paymentMethod, 'test');
    assert.equal(first.body.appointmentReference, 'MC-2026-000999');
    assert.equal(h.appointment.status, 'Confirmed');

    const second = await request(h.app)
      .get(`/api/payments/chapa/verify/${init.body.txRef}`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(second.status, 200);
    assert.equal(second.body.status, 'SUCCEEDED');
    assert.equal(h.repo.payments.length, 1);
  });

  it('accepts a Chapa verification amount that includes the gateway service fee', async () => {
    const h = createHarness('Approved');
    h.remote.serviceFee = 12.5;
    const init = await initialize(h);
    const res = await request(h.app)
      .get(`/api/payments/chapa/verify/${init.body.txRef}`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(res.status, 200);
    assert.equal(res.body.status, 'SUCCEEDED');
    assert.equal(h.appointment.status, 'Confirmed');
  });

  it('does not allow payment for a pending reception-review appointment', async () => {
    const h = createHarness('Pending');
    const res = await initialize(h);
    assert.equal(res.status, 409);
    assert.equal(h.appointment.status, 'Pending');
  });

  it('records failed and cancelled payments without marking them paid', async () => {
    for (const [remoteStatus, expected] of [
      ['failed', 'FAILED'],
      ['cancelled', 'CANCELLED'],
    ] as const) {
      const h = createHarness('Approved');
      h.remote.status = remoteStatus;
      const init = await initialize(h);
      const res = await request(h.app)
        .get(`/api/payments/chapa/verify/${init.body.txRef}`)
        .set('Authorization', `Bearer ${patientToken}`);
      assert.equal(res.status, 200);
      assert.equal(res.body.status, expected);
      assert.equal(res.body.paidAt, null);
      assert.equal(h.appointment.status, 'Approved');
    }
  });

  it('holds pending payments as PENDING', async () => {
    const h = createHarness('Approved');
    h.remote.status = 'pending';
    const init = await initialize(h);
    const res = await request(h.app)
      .get(`/api/payments/chapa/verify/${init.body.txRef}`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(res.status, 200);
    assert.equal(res.body.status, 'PENDING');
    assert.equal(h.appointment.status, 'Approved');
  });

  it('rejects verification of another patient transaction', async () => {
    const h = createHarness();
    const init = await initialize(h);
    const res = await request(h.app)
      .get(`/api/payments/chapa/verify/${init.body.txRef}`)
      .set('Authorization', `Bearer ${otherPatientToken}`);
    assert.equal(res.status, 403);
    assert.equal(res.body.code, 'FORBIDDEN_PAYMENT');
    assert.equal(h.repo.payments[0].status, 'PENDING');
  });

  it('rejects verification of an unknown transaction reference', async () => {
    const h = createHarness();
    const res = await request(h.app)
      .get('/api/payments/chapa/verify/mc-test-missing')
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(res.status, 404);
    assert.equal(res.body.code, 'PAYMENT_NOT_FOUND');
  });

  it('rejects a verified amount or currency mismatch', async () => {
    const h = createHarness();
    const init = await initialize(h);
    h.remote.amount = 10;
    const badAmount = await request(h.app)
      .get(`/api/payments/chapa/verify/${init.body.txRef}`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(badAmount.status, 400);
    assert.equal(badAmount.body.code, 'PAYMENT_AMOUNT_MISMATCH');
    assert.equal(h.repo.payments[0].status, 'PENDING');

    h.remote.amount = 500;
    h.remote.currency = 'USD';
    const badCurrency = await request(h.app)
      .get(`/api/payments/chapa/verify/${init.body.txRef}`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(badCurrency.status, 400);
    assert.equal(badCurrency.body.code, 'PAYMENT_CURRENCY_MISMATCH');
  });

  it('verifies callback requests independently and handles duplicates', async () => {
    const h = createHarness('Approved');
    const init = await initialize(h);
    const callback = () =>
      request(h.app).get(
        `/api/payments/chapa/callback?trx_ref=${encodeURIComponent(init.body.txRef)}&status=success`
      );
    const first = await callback();
    assert.equal(first.status, 200);
    assert.equal(first.body.status, 'SUCCEEDED');
    const second = await callback();
    assert.equal(second.status, 200);
    assert.equal(second.body.status, 'SUCCEEDED');
    assert.equal(h.repo.payments.length, 1);
  });

  it('returns a browser page that opens the MediConnect payment result link', async () => {
    const h = createHarness('Approved');
    const init = await initialize(h);
    const res = await request(h.app)
      .get(`/api/payments/chapa/callback?tx_ref=${encodeURIComponent(init.body.txRef)}`)
      .set('Accept', 'text/html,application/xhtml+xml')
      .set('Sec-Fetch-Mode', 'navigate');
    assert.equal(res.status, 200);
    assert.match(res.headers['content-type'], /text\/html/);
    assert.match(res.text, /Payment verified/);
    assert.ok(
      res.text.includes(
        `mediconnect://payment-result?tx_ref=${init.body.txRef}`
      )
    );
    assert.equal(h.repo.payments[0].status, 'SUCCEEDED');
    assert.equal(h.appointment.status, 'Confirmed');
  });

  it('never trusts webhook payload success without Chapa verification', async () => {
    const h = createHarness('Approved');
    const init = await initialize(h);
    h.remote.status = 'pending';
    const payload = JSON.stringify({
      event: 'charge.success',
      tx_ref: init.body.txRef,
      status: 'success',
    });
    const signature = signPayload(payload, webhookSecret);
    const res = await request(h.app)
      .post('/api/payments/chapa/webhook')
      .set('Content-Type', 'application/json')
      .set('x-chapa-signature', signature)
      .send(payload);
    assert.equal(res.status, 200);
    assert.equal(res.body.status, 'PENDING');
    assert.equal(h.appointment.status, 'Approved');
  });

  it('verifies webhook signatures and processes duplicate webhooks idempotently', async () => {
    const h = createHarness('Approved');
    const init = await initialize(h);
    const payload = JSON.stringify({
      event: 'charge.success',
      tx_ref: init.body.txRef,
    });
    const signature = signPayload(payload, webhookSecret);
    const post = (sig: string) =>
      request(h.app)
        .post('/api/payments/chapa/webhook')
        .set('Content-Type', 'application/json')
        .set('x-chapa-signature', sig)
        .send(payload);

    const invalid = await post('deadbeef');
    assert.equal(invalid.status, 401);
    assert.equal(h.repo.payments[0].status, 'PENDING');

    const first = await post(signature);
    assert.equal(first.status, 200);
    assert.equal(first.body.status, 'SUCCEEDED');
    const second = await post(signature);
    assert.equal(second.status, 200);
    assert.equal(second.body.status, 'SUCCEEDED');
    assert.equal(h.repo.payments.length, 1);
  });
});
