import { NextFunction, Response, Router } from 'express';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
import { AppointmentService } from '../services/appointment.service';

const completeSchema = z.object({
  consultationSummary: z.string().trim().min(3).max(5000),
  followUpRecommendation: z.enum(['NONE', '2_WEEKS', '1_MONTH']).optional(),
});

/**
 * Doctor consultation-only router. Doctors can view their own schedule and
 * checked-in waiting list, start consultations, and complete consultations.
 * They cannot approve, reject, or reschedule appointments.
 */
export function createDoctorAppointmentsRouter(
  appointmentService: AppointmentService
): Router {
  const router = Router();

  router.get(
    '/appointments',
    requireAuth,
    requireRole('DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const items = await appointmentService.listDoctorQueue({
          userId: req.user!.sub,
          date:
            typeof req.query.date === 'string' && req.query.date.length === 10
              ? req.query.date
              : undefined,
          q: typeof req.query.q === 'string' ? req.query.q : undefined,
        });
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/appointments/waiting',
    requireAuth,
    requireRole('DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const items = await appointmentService.listDoctorQueue({
          userId: req.user!.sub,
          status: 'Checked-In',
          date:
            typeof req.query.date === 'string' && req.query.date.length === 10
              ? req.query.date
              : undefined,
        });
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/appointments/:id/start',
    requireAuth,
    requireRole('DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const updated = await appointmentService.updateStatus({
          appointmentId: String(req.params.id),
          nextStatus: 'In-Consultation',
          actorUserId: req.user!.sub,
        });
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/appointments/:id/complete',
    requireAuth,
    requireRole('DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = completeSchema.parse(req.body ?? {});
        const updated = await appointmentService.updateStatus({
          appointmentId: String(req.params.id),
          nextStatus: 'Completed',
          consultationSummary: body.consultationSummary,
          followUpRecommendation: body.followUpRecommendation,
          actorUserId: req.user!.sub,
        });
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
