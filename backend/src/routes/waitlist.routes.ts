import { NextFunction, Request, Response, Router } from 'express';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
import { AppointmentService } from '../services/appointment.service';

const joinWaitlistSchema = z.object({
  doctorId: z.string().uuid(),
  facilityId: z.string().uuid(),
  visitType: z.enum(['INITIAL', 'FOLLOW_UP']).default('INITIAL'),
  reasonForVisit: z.string().max(1000).optional(),
});

export function createWaitlistRouter(
  appointmentService: AppointmentService
): Router {
  const router = Router();

  router.post(
    '/',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = joinWaitlistSchema.parse(req.body);
        const entry = await appointmentService.joinWaitlist({
          userId: req.user!.sub,
          doctorId: body.doctorId,
          facilityId: body.facilityId,
          visitType: body.visitType,
          reasonForVisit: body.reasonForVisit,
        });
        res.status(201).json(entry);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/my',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const items = await appointmentService.listMyWaitlist(req.user!.sub);
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/accept',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const result = await appointmentService.acceptWaitlistOffer({
          waitlistId: String(req.params.id),
          userId: req.user!.sub,
        });
        res.status(201).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/decline',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const entry = await appointmentService.declineWaitlistOffer({
          waitlistId: String(req.params.id),
          userId: req.user!.sub,
        });
        res.status(200).json(entry);
      } catch (err) {
        next(err);
      }
    }
  );

  router.delete(
    '/:id',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const entry = await appointmentService.leaveWaitlist({
          waitlistId: String(req.params.id),
          userId: req.user!.sub,
        });
        res.status(200).json(entry);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
