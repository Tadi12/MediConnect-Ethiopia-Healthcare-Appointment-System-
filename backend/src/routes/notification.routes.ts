import { NextFunction, Response, Router } from 'express';
import { AuthenticatedRequest, requireAuth } from '../middleware/auth.middleware';
import { NotificationService } from '../services/notification.service';

export function createNotificationRouter(
  notificationService: NotificationService
): Router {
  const router = Router();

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
