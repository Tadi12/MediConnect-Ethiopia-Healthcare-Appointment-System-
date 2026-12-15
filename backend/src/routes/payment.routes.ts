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
  provider: z.enum(['TELEBIRR', 'CBE_BIRR', 'MOCK']).default('TELEBIRR'),
});

function providerFromParam(param: string): PaymentProvider {
  const normalized = param.toLowerCase().replace(/-/g, '_');
  if (normalized === 'telebirr') return 'TELEBIRR';
  if (normalized === 'cbe_birr' || normalized === 'cbebirr') return 'CBE_BIRR';
  if (normalized === 'mock') return 'MOCK';
  throw new AppError(404, 'Payment provider not found', 'PAYMENT_PROVIDER_NOT_FOUND');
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
