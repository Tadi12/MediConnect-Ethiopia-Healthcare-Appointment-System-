import { NextFunction, Request, Response, Router } from 'express';
import { z } from 'zod';
import { writeFacilityImageFile } from '../utils/avatar';
import {
  AuthenticatedRequest,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
import { FacilityService } from '../services/facility.service';

const listQuerySchema = z.object({
  q: z.string().optional(),
  facilityType: z.string().optional(),
  region: z.string().optional(),
  city: z.string().optional(),
  subCity: z.string().optional(),
  specializationId: z.string().uuid().optional(),
  maxFeeEtb: z.coerce.number().nonnegative().optional(),
  lat: z.coerce.number().min(-90).max(90).optional(),
  lng: z.coerce.number().min(-180).max(180).optional(),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(20),
});

const createFacilitySchema = z.object({
  name: z.string().min(2).max(200),
  nameAmharic: z.string().max(200).optional(),
  efdaLicenseNumber: z.string().max(100).optional(),
  facilityType: z.string().min(2).max(80),
  region: z.string().min(2).max(100).default('Addis Ababa'),
  city: z.string().min(2).max(100).default('Addis Ababa'),
  subCity: z.string().max(100).optional(),
  address: z.string().min(3),
  latitude: z.number().min(-90).max(90).optional(),
  longitude: z.number().min(-180).max(180).optional(),
  phone: z.string().max(20).optional(),
  operatingHours: z.string().max(150).optional(),
  logoUrl: z.string().max(2000).optional(),
  coverImageUrl: z.string().max(2000).optional(),
  about: z.string().max(3000).optional(),
  email: z.string().email().optional(),
  services: z.string().max(2000).optional(),
  departments: z.array(z.object({ name: z.string().min(2).max(150) })).max(30).optional(),
  approvalPolicy: z.enum(['MANUAL', 'AUTO_CONFIRM']).optional(),
  cancelWindowHours: z.number().int().min(0).max(168).optional(),
  missedGraceMinutes: z.number().int().min(0).max(1440).nullable().optional(),
  noShowCooldownThreshold: z.number().int().min(1).max(100).nullable().optional(),
  noShowCooldownWindowHours: z.number().int().min(1).max(8760).nullable().optional(),
  depositRequired: z.boolean().optional(),
  admin: z
    .object({
      fullName: z.string().min(2).max(150),
      title: z.string().max(100).optional(),
      email: z.string().email(),
      phone: z.string().min(9).max(20),
      password: z.string().min(8),
    })
    .optional(),
});

const updateFacilitySchema = z.object({
  name: z.string().min(2).max(200).optional(),
  facilityType: z.string().min(2).max(80).optional(),
  region: z.string().min(2).max(100).optional(),
  city: z.string().min(2).max(100).optional(),
  subCity: z.string().max(100).nullable().optional(),
  address: z.string().min(3).optional(),
  phone: z.string().max(20).nullable().optional(),
  operatingHours: z.string().max(150).nullable().optional(),
  logoUrl: z.string().max(2000).nullable().optional(),
  coverImageUrl: z.string().max(2000).nullable().optional(),
  about: z.string().max(3000).nullable().optional(),
  email: z.string().email().nullable().optional(),
  services: z.string().max(2000).nullable().optional(),
  missedGraceMinutes: z.number().int().min(0).max(1440).nullable().optional(),
  noShowCooldownThreshold: z.number().int().min(1).max(100).nullable().optional(),
  noShowCooldownWindowHours: z.number().int().min(1).max(8760).nullable().optional(),
  depositRequired: z.boolean().optional(),
  approvalPolicy: z.enum(['MANUAL', 'AUTO_CONFIRM']).optional(),
});

const activeSchema = z.object({
  isActive: z.boolean(),
});

const assignAdminSchema = z.object({
  fullName: z.string().min(2).max(150),
  title: z.string().max(100).optional(),
  email: z.string().email(),
  phone: z.string().min(9).max(20),
  password: z.string().min(8),
});

const verifySchema = z.object({
  verificationStatus: z.enum(['VERIFIED', 'SUSPENDED', 'REJECTED']),
});

const createDepartmentSchema = z.object({
  name: z.string().min(2).max(150),
  description: z.string().max(1000).optional(),
});

const updateDepartmentSchema = z.object({
  name: z.string().min(2).max(150).optional(),
  description: z.string().max(1000).nullable().optional(),
  isActive: z.boolean().optional(),
}).refine((body) => Object.keys(body).length > 0, {
  message: 'At least one department field must be provided',
});

export function createFacilityRouter(facilityService: FacilityService): Router {
  const router = Router();

  router.get('/', async (req: Request, res: Response, next: NextFunction) => {
    try {
      const filter = listQuerySchema.parse(req.query);
      const result = await facilityService.listVerified(filter);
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
    '/my-facility',
    requireAuth,
    requireRole('FACILITY_ADMIN', 'CHECK_IN_STAFF'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const result = await facilityService.getMyFacility(req.user!.sub);
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/:id/departments',
    requireAuth,
    requireRole('FACILITY_ADMIN', 'SYSTEM_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        if (req.user!.role === 'SYSTEM_ADMIN') {
          const departments = await facilityService.listFacilityDepartmentsForSystemAdmin(String(req.params.id));
          res.status(200).json({ items: departments });
          return;
        }
        const data = await facilityService.listDepartmentsForAdmin(req.user!.sub);
        if (String(req.params.id) !== data.facilityId) {
          res.status(403).json({ error: 'You can only view departments for your assigned facility', code: 'FORBIDDEN_FACILITY' });
          return;
        }
        res.status(200).json({ items: data.departments });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get('/:id', async (req: Request, res: Response, next: NextFunction) => {
    try {
      const result = await facilityService.getById(String(req.params.id));
      res.status(200).json(result);
    } catch (err) {
      next(err);
    }
  });

  router.post(
    '/upload-image',
    requireAuth,
    requireRole('FACILITY_ADMIN', 'SYSTEM_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const schema = z.object({
          mimeType: z.enum(['image/jpeg', 'image/png', 'image/webp']),
          dataBase64: z.string().min(1),
        });
        const body = schema.parse(req.body);
        const cleanBase64 = body.dataBase64.replace(
          /^data:image\/[a-zA-Z0-9+.-]+;base64,/,
          ''
        );
        const buffer = Buffer.from(cleanBase64, 'base64');
        if (buffer.length === 0 || buffer.length > 3 * 1024 * 1024) {
          res.status(400).json({ error: 'Image must be between 1 byte and 3 MB' });
          return;
        }
        const url = writeFacilityImageFile(body.mimeType, buffer);
        res.status(201).json({ url });
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/',
    requireAuth,
    requireRole('FACILITY_ADMIN', 'SYSTEM_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = createFacilitySchema.parse(req.body);
        const created =
          req.user!.role === 'SYSTEM_ADMIN'
            ? await facilityService.createFacilityWithAdmin({
                ...body,
                verifiedBy: req.user!.sub,
              })
            : await facilityService.submitFacility(body);
        res.status(201).json(created);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/:id',
    requireAuth,
    requireRole('FACILITY_ADMIN', 'SYSTEM_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = updateFacilitySchema.parse(req.body);
        const updated = await facilityService.updateFacility(
          String(req.params.id),
          body,
          { userId: req.user!.sub, role: req.user!.role }
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/departments',
    requireAuth,
    requireRole('FACILITY_ADMIN', 'SYSTEM_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = createDepartmentSchema.parse(req.body);
        const created = await facilityService.addDepartment(
          String(req.params.id),
          body.name,
          body.description,
          { userId: req.user!.sub, role: req.user!.role }
        );
        res.status(201).json(created);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/:id/departments/:departmentId',
    requireAuth,
    requireRole('FACILITY_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = updateDepartmentSchema.parse(req.body);
        const department = await facilityService.updateDepartment({
          facilityId: String(req.params.id),
          departmentId: String(req.params.departmentId),
          ...body,
        }, req.user!.sub);
        res.status(200).json(department);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}

export function createAdminFacilityRouter(facilityService: FacilityService): Router {
  const router = Router();

  router.get(
    '/facilities',
    requireAuth,
    requireRole('SYSTEM_ADMIN'),
    async (_req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const items = await facilityService.listAllForAdmin();
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/facilities/:id/overview',
    requireAuth,
    requireRole('SYSTEM_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const overview = await facilityService.getFacilityAdminOverview(String(req.params.id));
        res.status(200).json(overview);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/facilities/:id/active',
    requireAuth,
    requireRole('SYSTEM_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = activeSchema.parse(req.body);
        const updated = await facilityService.setFacilityActive(
          String(req.params.id),
          body.isActive
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/facilities/:id/assign-admin',
    requireAuth,
    requireRole('SYSTEM_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = assignAdminSchema.parse(req.body);
        const created = await facilityService.assignFacilityAdmin(
          String(req.params.id),
          body
        );
        res.status(201).json(created);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/facilities/:id/verify',
    requireAuth,
    requireRole('SYSTEM_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = verifySchema.parse(req.body);
        const updated = await facilityService.verifyFacility(
          String(req.params.id),
          body.verificationStatus,
          req.user!.sub
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
