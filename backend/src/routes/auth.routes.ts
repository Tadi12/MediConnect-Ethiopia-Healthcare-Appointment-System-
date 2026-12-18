import { NextFunction, Request, Response, Router } from 'express';
import { z } from 'zod';
import {
  AuthenticatedRequest,
  createAuthRateLimiter,
  requireAuth,
  requireRole,
} from '../middleware/auth.middleware';
import { AuthService } from '../services/auth.service';

const registerSchema = z.object({
  fullName: z.string().min(2).max(150),
  phone: z.string().min(9).max(20).optional(),
  email: z.string().email(),
  password: z.string().min(8).max(128),
  role: z.enum(['PATIENT', 'APPLIER']).optional(),
  dateOfBirth: z.string().optional(),
  gender: z.string().max(20).optional(),
});

const verifyOtpSchema = z.object({
  email: z.string().email(),
  otpCode: z.string().length(6),
});

const resendOtpSchema = z.object({
  email: z.string().email(),
  purpose: z.enum(['REGISTER', 'PASSWORD_RESET']).optional(),
});

const loginSchema = z.object({
  identifier: z.string().min(3),
  password: z.string().min(1),
});

const forgotPasswordSchema = z.object({
  email: z.string().email(),
});

const resetPasswordSchema = z.object({
  email: z.string().email(),
  otpCode: z.string().length(6),
  newPassword: z.string().min(8).max(128),
});

const changePasswordSchema = z.object({
  currentPassword: z.string().min(1),
  newPassword: z.string().min(8).max(128),
});

const refreshTokenSchema = z.object({
  refreshToken: z.string().min(10),
});

const updateMyProfileSchema = z.object({
  fullName: z.string().trim().min(2).max(150).optional(),
  phone: z.string().trim().min(9).max(20).optional(),
  email: z.string().trim().email().max(255).optional(),
  preferredLang: z.enum(['en', 'am']).optional(),
  gender: z.string().trim().max(20).nullable().optional(),
  dateOfBirth: z
    .string()
    .regex(/^\d{4}-\d{2}-\d{2}$/)
    .nullable()
    .optional(),
  address: z.string().trim().max(500).nullable().optional(),
  emergencyContactName: z.string().trim().max(100).nullable().optional(),
  emergencyContactPhone: z.string().trim().max(30).nullable().optional(),
  jobTitle: z.string().trim().max(100).nullable().optional(),
  profilePictureUrl: z.string().trim().max(2000).nullable().optional(),
});

const uploadAvatarSchema = z.object({
  mimeType: z.enum(['image/jpeg', 'image/png', 'image/webp']),
  dataBase64: z.string().min(16).max(4500000),
});

export function createAuthRouter(
  authService: AuthService,
  options?: { rateLimitMax?: number }
): Router {
  const router = Router();
  const envMax = Number(process.env.AUTH_RATE_LIMIT_MAX);
  const defaultMax =
    Number.isFinite(envMax) && envMax > 0
      ? envMax
      : process.env.NODE_ENV === 'production'
        ? 30
        : 100;
  const limiter = createAuthRateLimiter(options?.rateLimitMax ?? defaultMax);

  router.post(
    '/register',
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = registerSchema.parse(req.body);
        const result = await authService.register(body);
        res.status(201).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/verify-otp',
    limiter,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = verifyOtpSchema.parse(req.body);
        const result = await authService.verifyEmailOtp(body.email, body.otpCode);
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/resend-otp',
    limiter,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = resendOtpSchema.parse(req.body);
        const result = await authService.resendOtp(body.email, body.purpose);
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/login',
    limiter,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = loginSchema.parse(req.body);
        const result = await authService.login(body.identifier, body.password);
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/forgot-password',
    limiter,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = forgotPasswordSchema.parse(req.body);
        const result = await authService.forgotPassword(body.email);
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/reset-password',
    limiter,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = resetPasswordSchema.parse(req.body);
        const result = await authService.resetPassword(
          body.email,
          body.otpCode,
          body.newPassword
        );
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/change-password',
    requireAuth,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = changePasswordSchema.parse(req.body);
        const result = await authService.changePassword(
          req.user!.sub,
          body.currentPassword,
          body.newPassword
        );
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/refresh',
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = refreshTokenSchema.parse(req.body);
        const result = await authService.refresh(body.refreshToken);
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/logout',
    requireAuth,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const body = refreshTokenSchema.parse(req.body);
        const result = await authService.logout(body.refreshToken);
        res.status(200).json(result);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/me',
    requireAuth,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const session = await authService.getSessionUser(req.user!.sub);
        res.status(200).json(session);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/me/profile',
    requireAuth,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const profile = await authService.getMyProfile(req.user!.sub);
        res.status(200).json(profile);
      } catch (err) {
        next(err);
      }
    }
  );

  router.patch(
    '/me/profile',
    requireAuth,
    async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
      try {
        const body = updateMyProfileSchema.parse(req.body);
        const updated = await authService.updateMyProfile(req.user!.sub, body);
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.post(
    '/me/avatar',
    requireAuth,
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
        const host = req.get('host');
        const originBase = host ? `${req.protocol}://${host}` : null;
        const updated = await authService.uploadMyAvatar(
          req.user!.sub,
          body.mimeType,
          buffer,
          originBase
        );
        res.status(200).json(updated);
      } catch (err) {
        next(err);
      }
    }
  );

  router.get(
    '/admin-ping',
    requireAuth,
    requireRole('SYSTEM_ADMIN'),
    (_req: Request, res: Response) => {
      res.status(200).json({ ok: true });
    }
  );

  return router;
}
