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
  phone: z.string().min(9).max(20),
  email: z.string().email().max(255),
  password: z.string().min(8).max(128),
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

const refreshTokenSchema = z.object({
  refreshToken: z.string().min(10),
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
        ? 5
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

  router.get('/me', requireAuth, (req: AuthenticatedRequest, res: Response) => {
    res.status(200).json({ user: req.user });
  });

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
