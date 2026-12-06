import { NextFunction, Request, Response, Router } from 'express';
import { z } from 'zod';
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
  facilityType: z.string().min(2).max(80),
  region: z.string().min(2).max(100).default('Addis Ababa'),
  city: z.string().min(2).max(100).default('Addis Ababa'),
  subCity: z.string().max(100).optional(),
  address: z.string().min(3),
  latitude: z.number().min(-90).max(90).optional(),
  longitude: z.number().min(-180).max(180).optional(),
  phone: z.string().max(20).optional(),
  operatingHours: z.string().max(150).optional(),
  approvalPolicy: z.enum(['MANUAL', 'AUTO_CONFIRM']).optional(),
  cancelWindowHours: z.number().int().min(0).max(168).optional(),
});

const verifySchema = z.object({
  verificationStatus: z.enum(['VERIFIED', 'SUSPENDED', 'REJECTED']),
});

const createDepartmentSchema = z.object({
  name: z.string().min(2).max(150),
  description: z.string().optional(),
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

  router.get('/:id', async (req: Request, res: Response, next: NextFunction) => {
    try {
      const result = await facilityService.getById(String(req.params.id));
      res.status(200).json(result);
    } catch (err) {
      next(err);
    }
  });

  router.post(
    '/',
    requireAuth,
    requireRole('FACILITY_ADMIN', 'SYSTEM_ADMIN'),
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = createFacilitySchema.parse(req.body);
        const created = await facilityService.submitFacility(body);
        res.status(201).json(created);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/departments',
    requireAuth,
    requireRole('FACILITY_ADMIN', 'SYSTEM_ADMIN'),
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = createDepartmentSchema.parse(req.body);
        const created = await facilityService.addDepartment(
          String(req.params.id),
          body.name,
          body.description
        );
        res.status(201).json(created);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}

export function createAdminFacilityRouter(facilityService: FacilityService): Router {
  const router = Router();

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
