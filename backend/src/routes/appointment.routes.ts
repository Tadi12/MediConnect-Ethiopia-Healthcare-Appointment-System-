import { NextFunction, Request, Response, Router } from 'express';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
import type { StaffFacilityResolver } from '../repositories/staffFacility.repository';
import { AppointmentService } from '../services/appointment.service';
import type { VideoService } from '../services/video.service';

const bookSchema = z.object({
  doctorId: z.string().uuid(),
  facilityId: z.string().uuid(),
  slotId: z.string().uuid(),
  idempotencyKey: z.string().uuid(),
  visitType: z.enum(['INITIAL', 'FOLLOW_UP']).default('INITIAL'),
  consultationMode: z.enum(['IN_PERSON', 'VIDEO']).default('IN_PERSON'),
  reasonForVisit: z.string().max(1000).optional(),
  dependentId: z.string().uuid().optional(),
});

const myQuerySchema = z.object({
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
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(20),
});

const statusUpdateSchema = z.object({
  status: z.enum(['In-Consultation', 'Completed', 'Missed']),
  rejectionReason: z.string().max(500).optional(),
  consultationSummary: z.string().trim().min(3).max(5000).optional(),
  followUpRecommendation: z.enum(['NONE', '2_WEEKS', '1_MONTH']).optional(),
});

const rescheduleSchema = z.object({
  newSlotId: z.string().uuid(),
  reason: z.string().trim().min(3).max(500).optional(),
});

const reviewSchema = z.object({
  rating: z.number().int().min(1).max(5),
  comment: z.string().max(1000).optional(),
});

const cancelSchema = z.object({
  reason: z.string().trim().min(3).max(500).optional(),
});

export function createAppointmentRouter(
  appointmentService: AppointmentService,
  resolveStaffFacility?: StaffFacilityResolver,
  videoService?: VideoService
): Router {
  const router = Router();

  router.post(
    '/',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = bookSchema.parse(req.body);
        const result = await appointmentService.bookAppointment({
          userId: req.user!.sub,
          ...body,
        });
        res.status(result.deduplicated ? 200 : 201).json(result.appointment);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/my',
    requireAuth,
    requireRole('PATIENT', 'DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const query = myQuerySchema.parse(req.query);
        const result = await appointmentService.listMy({
          userId: req.user!.sub,
          role: req.user!.role as 'PATIENT' | 'DOCTOR',
          status: query.status,
          page: query.page,
          limit: query.limit,
        });
        res.status(200).json({
          page: query.page,
          limit: query.limit,
          total: result.total,
          items: result.items,
        });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/staff-queue',
    requireAuth,
    requireRole('DOCTOR', 'FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const items = await appointmentService.listStaffQueue({
          userId: req.user!.sub,
          role: req.user!.role as 'DOCTOR' | 'FACILITY_ADMIN',
        });
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/doctor-queue',
    requireAuth,
    requireRole('DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const items = await appointmentService.listDoctorQueue({
          userId: req.user!.sub,
          status:
            typeof req.query.status === 'string' && req.query.status.length > 0
              ? (req.query.status as never)
              : undefined,
          q: typeof req.query.q === 'string' ? req.query.q : undefined,
          date:
            typeof req.query.date === 'string' && req.query.date.length === 10
              ? req.query.date
              : undefined,
          visitType:
            req.query.visitType === 'INITIAL' ||
            req.query.visitType === 'FOLLOW_UP'
              ? req.query.visitType
              : undefined,
        });
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/facility-monitor',
    requireAuth,
    requireRole('FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const data = await appointmentService.listFacilityMonitor({
          adminUserId: req.user!.sub,
          doctorId:
            typeof req.query.doctorId === 'string'
              ? req.query.doctorId
              : undefined,
          departmentId:
            typeof req.query.departmentId === 'string'
              ? req.query.departmentId
              : undefined,
          date:
            typeof req.query.date === 'string' && req.query.date.length === 10
              ? req.query.date
              : undefined,
          status:
            typeof req.query.status === 'string' && req.query.status.length > 0
              ? (req.query.status as never)
              : undefined,
          q: typeof req.query.q === 'string' ? req.query.q : undefined,
        });
        res.status(200).json(data);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/:id/status',
    requireAuth,
    requireRole('DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = statusUpdateSchema.parse(req.body);
        const updated = await appointmentService.updateStatus({
          appointmentId: String(req.params.id),
          nextStatus: body.status,
          rejectionReason: body.rejectionReason,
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

  router.patch(
    '/:id/cancel',
    requireAuth,
    requireRole('PATIENT', 'FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = cancelSchema.parse(req.body ?? {});
        const role = req.user!.role as 'PATIENT' | 'FACILITY_ADMIN';
        let actorFacilityId: string | null = null;
        if (role === 'FACILITY_ADMIN') {
          actorFacilityId = resolveStaffFacility
            ? await resolveStaffFacility(req.user!.sub)
            : null;
          if (!actorFacilityId) {
            res.status(403).json({
              error: 'No active facility assignment found for this account',
              code: 'NO_FACILITY_ASSIGNMENT',
            });
            return;
          }
        }
        const updated = await appointmentService.cancelAppointment({
          appointmentId: String(req.params.id),
          actorUserId: req.user!.sub,
          actorRole: role,
          actorFacilityId,
          reason: body.reason,
        });
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/reschedule-request',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = rescheduleSchema.parse(req.body);
        const request = await appointmentService.requestReschedule(
          String(req.params.id),
          body.newSlotId,
          req.user!.sub,
          body.reason
        );
        res.status(201).json(request);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/reschedule-requests',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = rescheduleSchema.parse(req.body);
        const request = await appointmentService.requestReschedule(
          String(req.params.id),
          body.newSlotId,
          req.user!.sub,
          body.reason
        );
        res.status(201).json(request);
      } catch (err) {
        next(err);
      }
    }
  );

  router.delete(
    '/:id/reschedule-requests/:requestId',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const result = await appointmentService.cancelRescheduleRequest(
          String(req.params.id),
          String(req.params.requestId),
          req.user!.sub
        );
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/:id/queue-status',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const status = await appointmentService.getQueueStatus({
          appointmentId: String(req.params.id),
          userId: req.user!.sub,
        });
        res.status(200).json(status);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/video-token',
    requireAuth,
    requireRole('PATIENT', 'DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        if (!videoService) {
          res.status(503).json({
            error: 'Video consultation is not configured',
            code: 'VIDEO_NOT_CONFIGURED',
          });
          return;
        }
        const token = await videoService.createToken({
          appointmentId: String(req.params.id),
          userId: req.user!.sub,
          role: req.user!.role as 'PATIENT' | 'DOCTOR',
        });
        res.status(200).json(token);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/reviews',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = reviewSchema.parse(req.body);
        const created = await appointmentService.submitReview({
          appointmentId: String(req.params.id),
          userId: req.user!.sub,
          rating: body.rating,
          comment: body.comment,
        });
        res.status(201).json(created);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
