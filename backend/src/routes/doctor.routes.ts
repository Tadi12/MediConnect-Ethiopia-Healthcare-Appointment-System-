import { NextFunction, Request, Response, Router } from 'express';
import fs from 'fs';
import path from 'path';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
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
  scheduleId: z.string().uuid().optional(),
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

const slotAvailabilitySchema = z.object({
  isBlocked: z.boolean(),
});

const updateMyProfileSchema = z.object({
  fullName: z.string().min(2).max(150).optional(),
  qualification: z.string().max(150).nullable().optional(),
  bio: z.string().max(2000).nullable().optional(),
  consultationFeeEtb: z.number().nonnegative().optional(),
  spokenLanguages: z.string().max(150).optional(),
  profilePictureUrl: z.string().max(2000).nullable().optional(),
  yearsExperience: z.number().int().min(0).max(80).optional(),
  notificationPreferences: z.object({
    appointmentRequests: z.boolean(),
    patientCheckinAlerts: z.boolean(),
  }).optional(),
});

const uploadAvatarSchema = z.object({
  mimeType: z.enum(['image/jpeg', 'image/png', 'image/webp']),
  dataBase64: z.string().min(16).max(4500000),
});

const createDoctorSchema = z.object({
  email: z.string().email(),
  phone: z.string().min(9).max(20),
  password: z.string().min(8),
  facilityId: z.string().uuid(),
  departmentId: z.string().uuid().optional(),
  specializationId: z.string().uuid(),
  fullName: z.string().min(2).max(150),
  qualification: z.string().max(150).optional(),
  licenseNumber: z.string().min(3).max(100),
  consultationFeeEtb: z.number().nonnegative().default(0),
  bio: z.string().max(2000).optional(),
  spokenLanguages: z.string().max(150).optional(),
});

const doctorStatusSchema = z.object({
  isActive: z.boolean(),
});

const createReceptionistSchema = z.object({
  email: z.string().email(),
  phone: z.string().min(9).max(20),
  password: z.string().min(8),
  facilityId: z.string().uuid(),
  fullName: z.string().min(2).max(150),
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

  router.get(
    '/specializations',
    async (_req: Request, res: Response, next: NextFunction) => {
      try {
        const items = await doctorService.listSpecializations();
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/me',
    requireAuth,
    requireRole('DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const profile = await doctorService.getMyProfile(req.user!.sub);
        res.status(200).json(profile);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/me',
    requireAuth,
    requireRole('DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = updateMyProfileSchema.parse(req.body);
        const updated = await doctorService.updateMyProfile(
          req.user!.sub,
          body
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/me/avatar',
    requireAuth,
    requireRole('DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = uploadAvatarSchema.parse(req.body);
        const cleanBase64 = body.dataBase64.replace(
          /^data:image\/[a-zA-Z0-9+.-]+;base64,/,
          ''
        );
        const buffer = Buffer.from(cleanBase64, 'base64');
        if (buffer.length === 0 || buffer.length > 3 * 1024 * 1024) {
          res.status(400).json({ error: 'Image must be between 1 byte and 3 MB' });
          return;
        }
        const ext =
          body.mimeType === 'image/png'
            ? 'png'
            : body.mimeType === 'image/webp'
              ? 'webp'
              : 'jpg';
        const avatarsDir = path.resolve(process.cwd(), 'uploads', 'avatars');
        fs.mkdirSync(avatarsDir, { recursive: true });
        const filename = `${req.user!.sub}-${Date.now()}.${ext}`;
        fs.writeFileSync(path.join(avatarsDir, filename), buffer);

        const host = req.get('host');
        const profilePictureUrl = host
          ? `${req.protocol}://${host}/uploads/avatars/${filename}`
          : `/uploads/avatars/${filename}`;
        const updated = await doctorService.updateMyProfile(req.user!.sub, {
          profilePictureUrl,
        });
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/staff',
    requireAuth,
    requireRole('FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const q = typeof req.query.q === 'string' ? req.query.q : undefined;
        const items = await doctorService.listFacilityStaffForAdmin(
          req.user!.sub,
          q
        );
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/',
    requireAuth,
    requireRole('FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = createDoctorSchema.parse(req.body);
        const created = await doctorService.createDoctorAccount(
          body,
          req.user!.sub
        );
        res.status(201).json(created);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/receptionists',
    requireAuth,
    requireRole('FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = createReceptionistSchema.parse(req.body);
        const created = await doctorService.createReceptionistAccount(
          body,
          req.user!.sub
        );
        res.status(201).json(created);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/staff/:userId/status',
    requireAuth,
    requireRole('FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = doctorStatusSchema.parse(req.body);
        const updated = await doctorService.setStaffActive(
          String(req.params.userId),
          body.isActive,
          req.user!.sub
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/:id/status',
    requireAuth,
    requireRole('FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = doctorStatusSchema.parse(req.body);
        const updated = await doctorService.setDoctorActive(
          String(req.params.id),
          body.isActive,
          req.user!.sub
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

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

  router.patch(
    '/:id/slots/:slotId',
    requireAuth,
    requireRole('DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = slotAvailabilitySchema.parse(req.body);
        const result = await doctorService.setSlotBlocked({
          userId: req.user!.sub,
          doctorId: String(req.params.id),
          slotId: String(req.params.slotId),
          isBlocked: body.isBlocked,
        });
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.delete(
    '/:id/schedules/:dayOfWeek',
    requireAuth,
    requireRole('DOCTOR', 'FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const dayOfWeek = Number(req.params.dayOfWeek);
        if (!Number.isInteger(dayOfWeek) || dayOfWeek < 0 || dayOfWeek > 6) {
          res.status(400).json({ error: 'Invalid day of week' });
          return;
        }
        const result = await doctorService.setScheduleDayActive({
          userId: req.user!.sub,
          role: req.user!.role as 'DOCTOR' | 'FACILITY_ADMIN',
          doctorId: String(req.params.id),
          dayOfWeek,
          isActive: false,
        });
        res.status(200).json({ updated: result });
      } catch (err) {
        next(err);
      }
    }
  );

  router.put(
    '/:id/schedules',
    requireAuth,
    requireRole('DOCTOR', 'FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = scheduleBodySchema.parse(req.body);
        const created = await doctorService.configureSchedule({
          userId: req.user!.sub,
          role: req.user!.role as 'DOCTOR' | 'FACILITY_ADMIN',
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
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = exceptionBodySchema.parse(req.body);
        const result = await doctorService.addException({
          userId: req.user!.sub,
          role: req.user!.role as 'DOCTOR' | 'FACILITY_ADMIN',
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
