import compression from 'compression';
import cors from 'cors';
import express, { NextFunction, Request, Response } from 'express';
import helmet from 'helmet';
import swaggerUi from 'swagger-ui-express';
import { ZodError } from 'zod';
import { pool } from './db/pool';
import { AuthRepository, PostgresAuthRepository } from './repositories/auth.repository';
import { createAuthRouter } from './routes/auth.routes';
import { AppError, AuthService } from './services/auth.service';
import { createOtpProvider, OtpProvider } from './services/otp.service';

const openApiSpec = {
  openapi: '3.0.3',
  info: {
    title: 'MediConnect Ethiopia API',
    version: '1.0.0',
    description: 'Healthcare Appointment & QR Check-In REST API (/api/v1)',
  },
  servers: [{ url: '/api/v1' }],
  paths: {
    '/health': {
      get: { summary: 'Service health check', responses: { '200': { description: 'OK' } } },
    },
    '/auth/register': {
      post: { summary: 'Register Patient (unique phone + email + Brevo OTP)' },
    },
    '/auth/verify-otp': {
      post: { summary: 'Verify 6-digit email OTP' },
    },
    '/auth/login': {
      post: { summary: 'Authenticate with email/phone + password' },
    },
    '/auth/refresh': {
      post: { summary: 'Rotate JWT refresh token' },
    },
    '/auth/logout': {
      post: { summary: 'Revoke refresh token' },
    },
  },
};

export interface AppDependencies {
  authRepo?: AuthRepository;
  otpProvider?: OtpProvider;
  authRateLimitMax?: number;
}

export function createApp(deps?: AppDependencies) {
  const app = express();

  app.use(helmet());
  app.use(cors());
  app.use(compression());
  app.use(express.json({ limit: '1mb' }));

  app.use('/api/docs', swaggerUi.serve, swaggerUi.setup(openApiSpec));

  app.get('/api/v1/health', (_req: Request, res: Response) => {
    res.status(200).json({
      status: 'ok',
      service: 'mediconnect-api',
      timestampUtc: new Date().toISOString(),
    });
  });

  const authRepo = deps?.authRepo ?? new PostgresAuthRepository(pool);
  const otpProvider = deps?.otpProvider ?? createOtpProvider();
  const authService = new AuthService(authRepo, otpProvider);

  app.use(
    '/api/v1/auth',
    createAuthRouter(authService, { rateLimitMax: deps?.authRateLimitMax })
  );

  // Centralized error handler
  app.use((err: unknown, _req: Request, res: Response, _next: NextFunction) => {
    if (err instanceof ZodError) {
      res.status(400).json({
        error: 'Validation failed',
        details: err.issues.map((i) => ({ path: i.path.join('.'), message: i.message })),
      });
      return;
    }
    if (err instanceof AppError) {
      res.status(err.statusCode).json({ error: err.message, code: err.code });
      return;
    }
    console.error('Unhandled error:', err);
    res.status(500).json({ error: 'Internal server error' });
  });

  return app;
}
