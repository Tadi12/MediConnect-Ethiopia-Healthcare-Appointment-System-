import { NextFunction, Request, Response, Router } from 'express';
import { z } from 'zod';
import { requireAuth, requireRole } from '../middleware/auth.middleware';
import { DoctorService } from '../services/doctor.service';

const listDoctorsQuerySchema = z.object({
  q: z.string().optional(),
  facilityId: z.string().uuid().optional(),
  specializationId: z.string().uuid().optional(),
  maxFeeEtb: z.coerce.number().nonnegative().optional(),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(20),
});

const scheduleBodySchema = z.object({
  dayOfWeek: z.number().int().min(0).max(6),
  startTime: z.string().regex(/^\d{2}:\d{2}$/),
  endTime: z.string().regex(/^\d{2}:\d{2}$/),
  breakStart: z.string().regex(/^\d{2}:\d{2}$/).optional(),
  breakEnd: z.string().regex(/^\d{2}:\d{2}$/).optional(),
  slotDurationMin: z.union([z.literal(15), z.literal(20), z.literal(30)]),
  maxPatients: z.number().int().positive().optional(),
});

const exceptionBodySchema = z.object({
  exceptionDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
  isAvailable: z.boolean().default(false),
  customStartTime: z.string().regex(/^\d{2}:\d{2}$/).optional(),
  customEndTime: z.string().regex(/^\d{2}:\d{2}$/).optional(),
  reason: z.string().max(500).optional(),
});

const slotsQuerySchema = z.object({
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
});

export function createDoctorRouter(doctorService: DoctorService): Router {
  const router = Router();

  router.get('/', async (req: Request, res: Response, next: NextFunction) => {
    try {
      const filter = listDoctorsQuerySchema.parse(req.query);
      const result = await doctorService.listDoctors(filter);
      res.status(200).json({
        page: filter.page,
        limit: filter.limit,
        total: result.total,
        items: result.items,
      });
    } catch (err) {
      next(err);
    }
  });

  router.get('/:id', async (req: Request, res: Response, next: NextFunction) => {
    try {
      const result = await doctorService.getById(String(req.params.id));
      res.status(200).json(result);
    } catch (err) {
      next(err);
    }
  });

  router.get(
    '/:id/slots',
    requireAuth,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const query = slotsQuerySchema.parse(req.query);
        const slots = await doctorService.getAvailableSlots(
          String(req.params.id),
          query.date
        );
        res.status(200).json({
          doctorId: String(req.params.id),
          date: query.date,
          timezone: 'Africa/Addis_Ababa',
          slots,
        });
      } catch (err) {
        next(err);
      }
    }
  );

  router.put(
    '/:id/schedules',
    requireAuth,
    requireRole('DOCTOR', 'FACILITY_ADMIN'),
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = scheduleBodySchema.parse(req.body);
        const created = await doctorService.configureSchedule({
          doctorId: String(req.params.id),
          ...body,
        });
        res.status(200).json(created);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/exceptions',
    requireAuth,
    requireRole('DOCTOR', 'FACILITY_ADMIN'),
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = exceptionBodySchema.parse(req.body);
        const result = await doctorService.addException({
          doctorId: String(req.params.id),
          ...body,
        });
        res.status(201).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
