import { NextFunction, Response, Router } from 'express';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
import { QrService } from '../services/qr.service';

const verifyQrSchema = z.object({
  appointmentId: z.string().uuid(),
  referenceCode: z.string().min(3),
  patientId: z.string().uuid(),
  facilityId: z.string().uuid(),
  exp: z.number().int().positive(),
  hmac: z.string().min(32),
  staffFacilityId: z.string().uuid().optional(),
});

const checkInSchema = z.object({
  appointmentId: z.string().uuid(),
  method: z.enum(['QR_SCAN', 'MANUAL_FALLBACK']).default('QR_SCAN'),
  staffFacilityId: z.string().uuid().optional(),
});

const queueQuerySchema = z.object({
  facilityId: z.string().uuid(),
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
});

export function createQrRouter(qrService: QrService): Router {
  const router = Router();

  router.post(
    '/verify',
    requireAuth,
    requireRole('CHECK_IN_STAFF', 'DOCTOR', 'FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = verifyQrSchema.parse(req.body);
        const result = await qrService.verifyQr({
          payload: {
            appointmentId: body.appointmentId,
            referenceCode: body.referenceCode,
            patientId: body.patientId,
            facilityId: body.facilityId,
            exp: body.exp,
          },
          hmac: body.hmac,
          staffUserId: req.user!.sub,
          staffFacilityId: body.staffFacilityId,
        });
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}

export function createCheckInRouter(qrService: QrService): Router {
  const router = Router();

  router.post(
    '/',
    requireAuth,
    requireRole('CHECK_IN_STAFF', 'DOCTOR', 'FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = checkInSchema.parse(req.body);
        const checkIn = await qrService.checkIn({
          appointmentId: body.appointmentId,
          method: body.method,
          staffUserId: req.user!.sub,
          staffFacilityId: body.staffFacilityId,
        });
        res.status(201).json(checkIn);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/queue',
    requireAuth,
    requireRole('CHECK_IN_STAFF', 'DOCTOR', 'FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const query = queueQuerySchema.parse(req.query);
        const items = await qrService.getDailyQueue(query.facilityId, query.date);
        res.status(200).json({ date: query.date, items });
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
