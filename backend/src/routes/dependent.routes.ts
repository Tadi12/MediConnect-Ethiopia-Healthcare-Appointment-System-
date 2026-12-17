import { NextFunction, Response, Router } from 'express';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
import { DependentRepository } from '../repositories/dependent.repository';
import { AppError } from '../services/auth.service';

const createDependentSchema = z.object({
  fullName: z.string().trim().min(2).max(150),
  dateOfBirth: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Use YYYY-MM-DD format'),
  gender: z.enum(['MALE', 'FEMALE', 'OTHER']).optional(),
  relationship: z.enum(['CHILD', 'PARENT', 'SPOUSE', 'OTHER']),
});

export function createDependentRouter(
  dependentRepo: DependentRepository
): Router {
  const router = Router();

  router.get(
    '/',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const patientId =
          (await dependentRepo.findPatientIdByUserId(req.user!.sub)) ??
          req.user!.sub;
        const items = await dependentRepo.listByPatient(patientId);
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = createDependentSchema.parse(req.body);
        const patientId = await dependentRepo.findPatientIdByUserId(
          req.user!.sub
        );
        if (!patientId) {
          throw new AppError(404, 'Patient profile not found', 'PATIENT_NOT_FOUND');
        }
        const created = await dependentRepo.create({
          patientId,
          fullName: body.fullName,
          dateOfBirth: body.dateOfBirth,
          gender: body.gender ?? null,
          relationship: body.relationship,
        });
        res.status(201).json(created);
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
        const patientId = await dependentRepo.findPatientIdByUserId(
          req.user!.sub
        );
        if (!patientId) {
          throw new AppError(404, 'Patient profile not found', 'PATIENT_NOT_FOUND');
        }
        const deleted = await dependentRepo.delete(
          String(req.params.id),
          patientId
        );
        if (!deleted) {
          throw new AppError(404, 'Dependent not found', 'DEPENDENT_NOT_FOUND');
        }
        res.status(200).json({ deleted: true });
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
