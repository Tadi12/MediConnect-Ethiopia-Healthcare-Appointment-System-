import { NextFunction, Response, Router } from 'express';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  requireAuth,
  requireRole,
  requireStaffFacility,
} from '../middleware/auth.middleware';
import type { StaffFacilityResolver } from '../repositories/staffFacility.repository';
import { AppointmentService } from '../services/appointment.service';
import type { QrService } from '../services/qr.service';

const listQuerySchema = z.object({
  status: z
    .enum([
      'Pending',
      'Approved',
      'Confirmed',
      'Rejected',
      'Cancelled',
      'Checked-In',
      'In-Consultation',
      'Completed',
      'Missed',
      'Expired',
    ])
    .optional(),
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  q: z.string().max(120).optional(),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(20),
});

const rejectSchema = z.object({
  rejectionReason: z.string().trim().min(3).max(500),
});

const cancelSchema = z.object({
  reason: z.string().trim().min(3).max(500),
});

const rescheduleListQuerySchema = z.object({
  status: z.enum(['Pending', 'Approved', 'Rejected', 'Cancelled']).optional(),
});

const rescheduleDecisionSchema = z.object({
  status: z.enum(['Approved', 'Rejected']),
  rejectionReason: z.string().trim().min(3).max(500).optional(),
});

const directRescheduleSchema = z.object({
  newSlotId: z.string().uuid(),
  reason: z.string().trim().min(3).max(500),
});

const verifyQrSchema = z.object({
  appointmentId: z.string().uuid(),
  referenceCode: z.string().min(3),
  patientId: z.string().uuid(),
  facilityId: z.string().uuid(),
  exp: z.number().int().positive(),
  hmac: z.string().min(32),
});

const verifyReferenceSchema = z.object({
  referenceCode: z.string().trim().min(3).max(40),
});

const checkInSchema = z.object({
  appointmentId: z.string().uuid(),
  method: z.enum(['QR_SCAN', 'MANUAL_FALLBACK']).default('QR_SCAN'),
});

/**
 * Reception-scoped appointment administration. Every route derives the
 * facility from the authenticated CHECK_IN_STAFF member's database-backed
 * assignment, so another facility's appointments can never be reached by
 * editing an identifier in a request.
 */
export function createReceptionRouter(
  appointmentService: AppointmentService,
  resolveStaffFacility: StaffFacilityResolver,
  qrService?: QrService
): Router {
  const router = Router();
  const facility = () => requireStaffFacility(resolveStaffFacility);

  router.get(
    '/appointments/pending',
    requireAuth,
    requireRole('CHECK_IN_STAFF'),
    facility(),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const items = await appointmentService.listPendingReceptionAppointments(
          req.staffFacilityId!
        );
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/appointments',
    requireAuth,
    requireRole('CHECK_IN_STAFF'),
    facility(),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const query = listQuerySchema.parse(req.query);
        const result = await appointmentService.listReceptionAppointments({
          staffFacilityId: req.staffFacilityId!,
          status: query.status,
          date: query.date,
          q: query.q,
          page: query.page,
          limit: query.limit,
        });
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/appointments/:id',
    requireAuth,
    requireRole('CHECK_IN_STAFF'),
    facility(),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const appointment = await appointmentService.getReceptionAppointment(
          String(req.params.id),
          req.staffFacilityId!
        );
        res.status(200).json(appointment);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/appointments/:id/approve',
    requireAuth,
    requireRole('CHECK_IN_STAFF'),
    facility(),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const updated = await appointmentService.approveAppointment({
          appointmentId: String(req.params.id),
          staffUserId: req.user!.sub,
          staffFacilityId: req.staffFacilityId!,
        });
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/appointments/:id/reject',
    requireAuth,
    requireRole('CHECK_IN_STAFF'),
    facility(),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = rejectSchema.parse(req.body ?? {});
        const updated = await appointmentService.rejectAppointment({
          appointmentId: String(req.params.id),
          staffUserId: req.user!.sub,
          staffFacilityId: req.staffFacilityId!,
          rejectionReason: body.rejectionReason,
        });
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/appointments/:id/cancel',
    requireAuth,
    requireRole('CHECK_IN_STAFF'),
    facility(),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = cancelSchema.parse(req.body ?? {});
        const updated = await appointmentService.cancelAppointment({
          appointmentId: String(req.params.id),
          actorUserId: req.user!.sub,
          actorRole: 'CHECK_IN_STAFF',
          actorFacilityId: req.staffFacilityId!,
          reason: body.reason,
        });
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/appointments/:id/reschedule',
    requireAuth,
    requireRole('CHECK_IN_STAFF'),
    facility(),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = directRescheduleSchema.parse(req.body);
        const updated = await appointmentService.directReschedule({
          appointmentId: String(req.params.id),
          newSlotId: body.newSlotId,
          reason: body.reason,
          staffUserId: req.user!.sub,
          staffFacilityId: req.staffFacilityId!,
        });
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/reschedule-requests',
    requireAuth,
    requireRole('CHECK_IN_STAFF'),
    facility(),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const query = rescheduleListQuerySchema.parse(req.query ?? {});
        const items = await appointmentService.listRescheduleRequestsForFacility(
          req.staffFacilityId!,
          query.status
        );
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/reschedule-requests/:requestId',
    requireAuth,
    requireRole('CHECK_IN_STAFF'),
    facility(),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = rescheduleDecisionSchema.parse(req.body);
        const result = await appointmentService.decideRescheduleRequest({
          requestId: String(req.params.requestId),
          decision: body.status,
          staffUserId: req.user!.sub,
          staffFacilityId: req.staffFacilityId!,
          rejectionReason: body.rejectionReason,
        });
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/reschedule-requests/:requestId/approve',
    requireAuth,
    requireRole('CHECK_IN_STAFF'),
    facility(),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const result = await appointmentService.decideRescheduleRequest({
          requestId: String(req.params.requestId),
          decision: 'Approved',
          staffUserId: req.user!.sub,
          staffFacilityId: req.staffFacilityId!,
        });
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/reschedule-requests/:requestId/reject',
    requireAuth,
    requireRole('CHECK_IN_STAFF'),
    facility(),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = rejectSchema.parse(req.body ?? {});
        const result = await appointmentService.decideRescheduleRequest({
          requestId: String(req.params.requestId),
          decision: 'Rejected',
          staffUserId: req.user!.sub,
          staffFacilityId: req.staffFacilityId!,
          rejectionReason: body.rejectionReason,
        });
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  if (qrService) {
    router.post(
      '/appointments/verify/qr',
      requireAuth,
      requireRole('CHECK_IN_STAFF'),
      facility(),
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
            staffFacilityId: req.staffFacilityId!,
          });
          res.status(200).json(result);
        } catch (err) {
          next(err);
        }
      }
    );

    router.post(
      '/appointments/verify/reference',
      requireAuth,
      requireRole('CHECK_IN_STAFF'),
      facility(),
      async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
        try {
          const body = verifyReferenceSchema.parse(req.body);
          const result = await qrService.verifyReference({
            referenceCode: body.referenceCode,
            staffUserId: req.user!.sub,
            staffFacilityId: req.staffFacilityId!,
          });
          res.status(200).json(result);
        } catch (err) {
          next(err);
        }
      }
    );

    router.post(
      '/appointments/check-in',
      requireAuth,
      requireRole('CHECK_IN_STAFF'),
      facility(),
      async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
        try {
          const body = checkInSchema.parse(req.body);
          const checkIn = await qrService.checkIn({
            appointmentId: body.appointmentId,
            method: body.method,
            staffUserId: req.user!.sub,
            staffFacilityId: req.staffFacilityId!,
          });
          res.status(201).json(checkIn);
        } catch (err) {
          next(err);
        }
      }
    );
  }

  return router;
}
