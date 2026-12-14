import { NextFunction, Request, Response, Router } from 'express';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  createAuthRateLimiter,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
import { verifyAccessToken } from '../utils/crypto';
import { FacilityApplicationService } from '../services/facilityApplication.service';

const applicationFieldsSchema = z.object({
  facilityName: z.string().min(2).max(200).optional(),
  facilityNameAmharic: z.string().max(200).optional(),
  facilityType: z.string().min(2).max(80).optional(),
  description: z.string().max(3000).optional(),
  registrationNumber: z.string().max(100).optional(),
  licenseNumber: z.string().max(100).optional(),
  licenseIssuingAuthority: z.string().max(150).optional(),
  yearEstablished: z.number().int().min(1900).max(2100).optional(),
  officialEmail: z.string().trim().max(255).optional(),
  officialPhone: z.string().max(20).optional(),
  alternatePhone: z.string().max(20).optional(),
  website: z.string().max(255).optional(),
  region: z.string().min(2).max(100).optional(),
  zone: z.string().max(100).optional(),
  city: z.string().min(2).max(100).optional(),
  subCity: z.string().max(100).optional(),
  streetAddress: z.string().max(1000).optional(),
  latitude: z.number().min(-90).max(90).optional(),
  longitude: z.number().min(-180).max(180).optional(),
  services: z.string().max(3000).optional(),
  specialties: z.string().max(1000).optional(),
  departments: z.string().max(1000).optional(),
  operatingHours: z.string().max(150).optional(),
  emergencyServices: z.boolean().optional(),
  appointmentAvailability: z.boolean().optional(),
  representativeFullName: z.string().max(150).optional(),
  representativeTitle: z.string().max(100).optional(),
  representativePhone: z.string().max(20).optional(),
  representativeEmail: z.string().trim().max(255).optional(),
  representativeAuthorizationConfirmed: z.boolean().optional(),
  submissionConfirmed: z.boolean().optional(),
});

const createApplicationSchema = applicationFieldsSchema.extend({
  facilityName: z.string().min(2).max(200),
});

const uploadDocumentSchema = z.object({
  documentType: z.enum([
    'OPERATING_LICENSE',
    'REGISTRATION_CERTIFICATE',
    'AUTHORIZATION_LETTER',
    'OTHER',
  ]),
  fileName: z.string().min(1).max(255),
  mimeType: z.string().min(3).max(100),
  dataBase64: z.string().min(16),
});

const adminListQuerySchema = z.object({
  q: z.string().optional(),
  status: z
    .enum([
      'DRAFT',
      'SUBMITTED',
      'UNDER_REVIEW',
      'ADDITIONAL_INFO_REQUIRED',
      'APPROVED',
      'REJECTED',
    ])
    .optional(),
  facilityType: z.string().optional(),
  region: z.string().optional(),
  city: z.string().optional(),
  documentStatus: z
    .enum(['PENDING', 'VERIFIED', 'INVALID', 'EXPIRED', 'INFO_REQUIRED'])
    .optional(),
  submittedFrom: z.string().optional(),
  submittedTo: z.string().optional(),
  sort: z.enum(['newest', 'oldest', 'status']).optional(),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(20),
});

const verifyDocumentSchema = z.object({
  status: z.enum(['PENDING', 'VERIFIED', 'INVALID', 'EXPIRED', 'INFO_REQUIRED']),
  notes: z.string().max(2000).optional(),
});

const requestInfoSchema = z.object({
  message: z.string().min(5).max(3000),
  documentIds: z.array(z.string().uuid()).max(20).optional(),
});

const rejectSchema = z.object({
  reason: z.string().min(5).max(3000),
});

const invitationTokenSchema = z.object({
  token: z.string().min(10).max(512),
});

const acceptInvitationSchema = z.object({
  token: z.string().min(10).max(512),
  fullName: z.string().trim().min(2).max(150).optional(),
  title: z.string().trim().max(100).optional(),
  phone: z.string().trim().min(9).max(20).optional(),
  password: z.string().min(8).max(128).optional(),
});

async function sendDocumentDownload(
  service: FacilityApplicationService,
  actor: { userId: string; role: string },
  applicationId: string,
  documentId: string,
  res: Response,
  next: NextFunction
) {
  try {
    const { buffer, mimeType, fileName } = await service.downloadDocument(
      actor,
      applicationId,
      documentId
    );
    const safeName = fileName.replace(/["\r\n]/g, '_');
    res.setHeader('Content-Type', mimeType);
    res.setHeader(
      'Content-Disposition',
      `attachment; filename="${safeName}"`
    );
    res.setHeader('Content-Length', String(buffer.length));
    res.status(200).send(buffer);
  } catch (err) {
    next(err);
  }
}

export function createFacilityApplicationRouter(
  service: FacilityApplicationService
): Router {
  const router = Router();
  const createLimiter = createAuthRateLimiter(10, 60 * 60_000);
  const uploadLimiter = createAuthRateLimiter(60, 60 * 60_000);
  const invitationLimiter = createAuthRateLimiter(20, 15 * 60_000);

  router.post(
    '/invitations/verify',
    invitationLimiter,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const { token } = invitationTokenSchema.parse(req.body);
        const preview = await service.previewInvitation(token);
        res.status(200).json(preview);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/invitations/accept',
    invitationLimiter,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = acceptInvitationSchema.parse(req.body);
        const authHeader = req.headers.authorization;
        if (authHeader?.startsWith('Bearer ')) {
          let userId: string;
          try {
            userId = verifyAccessToken(authHeader.slice(7).trim()).sub;
          } catch {
            res
              .status(401)
              .json({ error: 'Invalid or expired access token', code: 'INVALID_TOKEN' });
            return;
          }
          const result = await service.acceptInvitation(body.token, {
            kind: 'link',
            userId,
          });
          res.status(200).json(result);
          return;
        }
        if (!body.fullName || !body.phone || !body.password) {
          res.status(400).json({
            error: 'fullName, phone and password are required to create an account',
            code: 'VALIDATION_FAILED',
          });
          return;
        }
        const result = await service.acceptInvitation(body.token, {
          kind: 'signup',
          fullName: body.fullName,
          phone: body.phone,
          password: body.password,
          title: body.title,
        });
        res.status(201).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/',
    requireAuth,
    requireRole('APPLIER'),
    createLimiter,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = createApplicationSchema.parse(req.body);
        const created = await service.createApplication(req.user!.sub, body);
        res.status(201).json(created);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/',
    requireAuth,
    requireRole('APPLIER'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const items = await service.listOwnApplications(req.user!.sub);
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/:id',
    requireAuth,
    requireRole('APPLIER'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const application = await service.getOwnApplication(
          req.user!.sub,
          String(req.params.id)
        );
        res.status(200).json(application);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/:id',
    requireAuth,
    requireRole('APPLIER'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = applicationFieldsSchema.parse(req.body);
        const updated = await service.updateOwnApplication(
          req.user!.sub,
          String(req.params.id),
          body
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/submit',
    requireAuth,
    requireRole('APPLIER'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const submitted = await service.submitApplication(
          req.user!.sub,
          String(req.params.id)
        );
        res.status(200).json(submitted);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/resubmit',
    requireAuth,
    requireRole('APPLIER'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const submitted = await service.submitApplication(
          req.user!.sub,
          String(req.params.id)
        );
        res.status(200).json(submitted);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/:id/documents',
    requireAuth,
    requireRole('APPLIER'),
    uploadLimiter,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = uploadDocumentSchema.parse(req.body);
        const document = await service.uploadDocument(
          req.user!.sub,
          String(req.params.id),
          body
        );
        res.status(201).json(document);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/:id/documents',
    requireAuth,
    requireRole('APPLIER'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const currentOnly = req.query.currentOnly !== 'false';
        const items = await service.listDocumentsForActor(
          { userId: req.user!.sub, role: req.user!.role },
          String(req.params.id),
          currentOnly
        );
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/:id/documents/:documentId/download',
    requireAuth,
    requireRole('APPLIER'),
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      await sendDocumentDownload(
        service,
        { userId: req.user!.sub, role: req.user!.role },
        String(req.params.id),
        String(req.params.documentId),
        res,
        next
      );
    }
  );

  return router;
}

export function createAdminFacilityApplicationRouter(
  service: FacilityApplicationService
): Router {
  const router = Router();
  const adminOnly = [requireAuth, requireRole('SYSTEM_ADMIN')];

  router.get(
    '/facility-applications/stats',
    ...adminOnly,
    async (_req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const stats = await service.getApplicationStats();
        res.status(200).json(stats);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/facility-applications/audit',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const items = await service.listAudit({
          applicationId: req.query.applicationId as string | undefined,
          facilityId: req.query.facilityId as string | undefined,
          limit: Number(req.query.limit ?? 50),
        });
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/facility-applications',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const filter = adminListQuerySchema.parse(req.query);
        const result = await service.listApplicationsForAdmin(filter);
        res.status(200).json({
          page: filter.page,
          limit: filter.limit,
          total: result.total,
          items: result.items,
        });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/facility-applications/:id',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const application = await service.getApplicationForAdmin(
          String(req.params.id)
        );
        res.status(200).json(application);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/facility-applications/:id/start-review',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const updated = await service.startReview(
          req.user!.sub,
          String(req.params.id)
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/facility-applications/:id/documents',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const currentOnly = req.query.currentOnly !== 'false';
        const items = await service.listDocumentsForActor(
          { userId: req.user!.sub, role: 'SYSTEM_ADMIN' },
          String(req.params.id),
          currentOnly
        );
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/facility-applications/:id/documents/:documentId/download',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      await sendDocumentDownload(
        service,
        { userId: req.user!.sub, role: 'SYSTEM_ADMIN' },
        String(req.params.id),
        String(req.params.documentId),
        res,
        next
      );
    }
  );

  router.patch(
    '/facility-applications/:id/documents/:documentId/verification',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = verifyDocumentSchema.parse(req.body);
        const updated = await service.verifyDocument(
          req.user!.sub,
          String(req.params.id),
          String(req.params.documentId),
          body.status,
          body.notes
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/facility-applications/:id/request-info',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = requestInfoSchema.parse(req.body);
        const updated = await service.requestAdditionalInfo(
          req.user!.sub,
          String(req.params.id),
          body
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/facility-applications/:id/reject',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = rejectSchema.parse(req.body);
        const updated = await service.rejectApplication(
          req.user!.sub,
          String(req.params.id),
          body.reason
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/facility-applications/:id/approve',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const result = await service.approveApplication(
          req.user!.sub,
          String(req.params.id)
        );
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/facility-applications/:id/invitations',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const items = await service.listInvitationsForApplication(
          String(req.params.id)
        );
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/facility-applications/:id/invitations/resend',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const result = await service.resendInvitation(
          req.user!.sub,
          String(req.params.id)
        );
        res.status(201).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/facility-applications/:id/invitations/:invitationId/revoke',
    ...adminOnly,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const result = await service.revokeInvitation(
          req.user!.sub,
          String(req.params.id),
          String(req.params.invitationId)
        );
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
