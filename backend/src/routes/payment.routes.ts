import { NextFunction, Request, Response, Router } from 'express';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
import { AppError } from '../services/auth.service';
import {
  PaymentProvider,
  PaymentService,
} from '../services/payment.service';

const initiateSchema = z.object({
  provider: z.enum(['TELEBIRR', 'CBE_BIRR', 'CHAPA', 'MOCK']).default('CHAPA'),
  email: z.string().email().optional(),
});

const chapaInitSchema = z.object({
  appointmentId: z.string().uuid(),
  email: z.string().email().optional(),
});

function providerFromParam(param: string): PaymentProvider {
  const normalized = param.toLowerCase().replace(/-/g, '_');
  if (normalized === 'telebirr') return 'TELEBIRR';
  if (normalized === 'cbe_birr' || normalized === 'cbebirr') return 'CBE_BIRR';
  if (normalized === 'chapa') return 'CHAPA';
  if (normalized === 'mock') return 'MOCK';
  throw new AppError(404, 'Payment provider not found', 'PAYMENT_PROVIDER_NOT_FOUND');
}

function extractTxRef(req: Request): string {
  const query = req.query as Record<string, unknown>;
  const body = (req.body ?? {}) as Record<string, unknown>;
  const candidates = [
    query.tx_ref,
    query.trx_ref,
    query.reference,
    body.tx_ref,
    body.trx_ref,
    body.reference,
  ];
  for (const value of candidates) {
    if (typeof value === 'string' && value.trim().length > 0) {
      return value.trim();
    }
  }
  return '';
}

export function createPaymentRouter(paymentService: PaymentService): Router {
  const router = Router();

  router.post(
    '/appointments/:id/payments',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = initiateSchema.parse(req.body ?? {});
        const payment = await paymentService.initiate({
          appointmentId: String(req.params.id),
          actorUserId: req.user!.sub,
          provider: body.provider,
          email: body.email ?? req.user?.email,
        });
        res.status(201).json(payment);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/appointments/:id/payment',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const payment = await paymentService.getForAppointment(
          String(req.params.id),
          req.user!.sub
        );
        res.status(200).json(payment ?? { payment: null });
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/payments/chapa/initialize',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = chapaInitSchema.parse(req.body ?? {});
        const payment = await paymentService.initiate({
          appointmentId: body.appointmentId,
          actorUserId: req.user!.sub,
          provider: 'CHAPA',
          email: body.email ?? req.user?.email,
        });
        res.status(201).json(payment);
      } catch (err) {
        next(err);
      }
    }
  );

  const chapaCallbackHandler = async (
    req: Request,
    res: Response,
    next: NextFunction
  ) => {
    try {
      const txRef = extractTxRef(req);
      const payment = await paymentService.handleChapaCallback({ txRef });
      res.status(200).json(payment);
    } catch (err) {
      next(err);
    }
  };

  router.get('/payments/chapa/callback', chapaCallbackHandler);
  router.post('/payments/chapa/callback', chapaCallbackHandler);

  router.post(
    '/payments/chapa/webhook',
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const rawBody =
          (req as Request & { rawBody?: string }).rawBody ??
          JSON.stringify(req.body ?? {});
        const payment = await paymentService.handleCallback({
          provider: 'CHAPA',
          headers: req.headers,
          rawBody,
          body: req.body,
        });
        res.status(200).json(payment);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/payments/chapa/verify/:tx_ref',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const payment = await paymentService.verifyByTxRef({
          txRef: String(req.params.tx_ref ?? ''),
          actorUserId: req.user!.sub,
        });
        res.status(200).json(payment);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/payments/:id/verify',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const payment = await paymentService.verifyPayment({
          paymentId: String(req.params.id),
          actorUserId: req.user!.sub,
        });
        res.status(200).json(payment);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/payments/webhooks/:provider',
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const provider = providerFromParam(String(req.params.provider));
        const rawBody =
          (req as Request & { rawBody?: string }).rawBody ??
          JSON.stringify(req.body ?? {});
        const payment = await paymentService.handleCallback({
          provider,
          headers: req.headers,
          rawBody,
          body: req.body,
        });
        res.status(200).json(payment);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
