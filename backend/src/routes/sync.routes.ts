import { NextFunction, Response, Router } from 'express';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
import { SyncService } from '../services/sync.service';

const pushSchema = z.object({
  items: z
    .array(
      z.object({
        id: z.string().uuid(),
        actionType: z.enum(['BOOKING_DRAFT', 'CANCEL_REQUEST']),
        payload: z.record(z.unknown()),
      })
    )
    .max(50),
});

export function createSyncRouter(syncService: SyncService): Router {
  const router = Router();

  router.post(
    '/push',
    requireAuth,
    requireRole('PATIENT'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = pushSchema.parse(req.body);
        const result = await syncService.pushBatch(req.user!.sub, body.items);
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/pull',
    requireAuth,
    requireRole('PATIENT', 'DOCTOR'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const since =
          typeof req.query.since === 'string' ? req.query.since : undefined;
        const result = await syncService.pullDelta(
          req.user!.sub,
          req.user!.role as 'PATIENT' | 'DOCTOR',
          since
        );
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
