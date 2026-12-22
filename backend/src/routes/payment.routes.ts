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
  provider: z.enum(['TELEBIRR', 'CBE_BIRR', 'CHAPA']).default('CHAPA'),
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

function isBrowserNavigation(req: Request): boolean {
  if (req.method !== 'GET') return false;
  const fetchMode = String(req.headers['sec-fetch-mode'] ?? '').toLowerCase();
  const accept = String(req.headers.accept ?? '').toLowerCase();
  return fetchMode === 'navigate' && accept.includes('text/html');
}

function renderChapaReturnPage(txRef: string, verified: boolean): string {
  const safeRef = /^[A-Za-z0-9._:-]{1,160}$/.test(txRef) ? txRef : '';
  const deepLink = safeRef
    ? `mediconnect://payment-result?tx_ref=${encodeURIComponent(safeRef)}`
    : 'mediconnect://payment-result';
  const heading = verified ? 'Payment verified' : 'Return to MediConnect';
  const message = verified
    ? 'Your payment was verified. Open MediConnect to see your appointment.'
    : 'Open MediConnect to check your payment status.';
  const href = deepLink.replace(/&/g, '&amp;').replace(/"/g, '&quot;');
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>MediConnect payment</title>
<style>body{font-family:system-ui,sans-serif;margin:0;padding:32px;text-align:center;color:#123;background:#f5fbfa}h1{font-size:22px}p{color:#456}a{display:inline-block;margin-top:20px;padding:12px 20px;border-radius:8px;background:#0d7c74;color:#fff;text-decoration:none;font-weight:600}</style>
</head>
<body>
<h1>${heading}</h1>
<p>${message}</p>
<a id="return-link" href="${href}">Return to MediConnect</a>
<script>setTimeout(function(){window.location.href=${JSON.stringify(deepLink)};},400);</script>
</body>
</html>`;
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
    const txRef = extractTxRef(req);
    const browserReturn = isBrowserNavigation(req);
    try {
      const payment = await paymentService.handleChapaCallback({ txRef });
      if (browserReturn) {
        res
          .status(200)
          .type('html')
          .send(renderChapaReturnPage(txRef, payment.status === 'SUCCEEDED'));
        return;
      }
      res.status(200).json(payment);
    } catch (err) {
      if (browserReturn) {
        // The app still verifies the final status with the backend. Do not
        // show gateway or verification details in the browser.
        console.error('Chapa browser return could not verify payment', err);
        res.status(200).type('html').send(renderChapaReturnPage(txRef, false));
        return;
      }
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
