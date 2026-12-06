import { NextFunction, Response, Router } from 'express';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
import { ReportService } from '../services/report.service';

const exportQuerySchema = z.object({
  format: z.enum(['csv', 'pdf']).default('csv'),
  from: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  to: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
});

export function createReportRouter(reportService: ReportService): Router {
  const router = Router();

  router.get(
    '/facility/:id/summary',
    requireAuth,
    requireRole('FACILITY_ADMIN', 'SYSTEM_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const from =
          typeof req.query.from === 'string' ? req.query.from : undefined;
        const to = typeof req.query.to === 'string' ? req.query.to : undefined;
        const summary = await reportService.getFacilitySummary(
          String(req.params.id),
          from,
          to
        );
        res.status(200).json(summary);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/facility/:id/export',
    requireAuth,
    requireRole('FACILITY_ADMIN', 'SYSTEM_ADMIN'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const query = exportQuerySchema.parse(req.query);
        const file = await reportService.exportFacilityReport({
          facilityId: String(req.params.id),
          actorUserId: req.user!.sub,
          format: query.format,
          fromDate: query.from,
          toDate: query.to,
        });
        res.setHeader('Content-Type', file.contentType);
        res.setHeader(
          'Content-Disposition',
          `attachment; filename="${file.filename}"`
        );
        res.status(200).send(file.content);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
