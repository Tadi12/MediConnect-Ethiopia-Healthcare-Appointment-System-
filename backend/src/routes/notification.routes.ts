import { NextFunction, Response, Router } from 'express';
import { z } from 'zod';
import { AuthenticatedRequest, requireAuth } from '../middleware/auth.middleware';
import { NotificationService } from '../services/notification.service';

const registerDeviceTokenSchema = z.object({
  deviceToken: z.string().trim().min(1).max(1024),
});

export function createNotificationRouter(
  notificationService: NotificationService
): Router {
  const router = Router();

  router.post(
    '/device-token',
    requireAuth,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = registerDeviceTokenSchema.parse(req.body);
        await notificationService.registerDeviceToken(
          req.user!.sub,
          body.deviceToken
        );
        res.status(200).json({ registered: true });
      } catch (err) {
        next(err);
      }
    }
  );

  router.delete(
    '/device-token',
    requireAuth,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        await notificationService.clearDeviceToken(req.user!.sub);
        res.status(200).json({ registered: false });
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/',
    requireAuth,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const unreadOnly = req.query.unreadOnly === 'true';
        const items = await notificationService.getInbox(
          req.user!.sub,
          unreadOnly
        );
        res.status(200).json({ items });
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/:id/read',
    requireAuth,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const updated = await notificationService.markAsRead(
          String(req.params.id),
          req.user!.sub
        );
        res.status(200).json({ updated });
      } catch (err) {
        next(err);
      }
    }
  );

  return router;
}
