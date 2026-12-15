import compression from 'compression';
import cors from 'cors';
import express, { NextFunction, Request, Response } from 'express';
import helmet from 'helmet';
import path from 'path';
import swaggerUi from 'swagger-ui-express';
import { ZodError } from 'zod';
import { env } from './config/env';
import { pool } from './db/pool';
import {
  AppointmentRepository,
  PostgresAppointmentRepository,
} from './repositories/appointment.repository';
import { AuthRepository, PostgresAuthRepository } from './repositories/auth.repository';
import { DoctorRepository, PostgresDoctorRepository } from './repositories/doctor.repository';
import {
  FacilityApplicationRepository,
  PostgresFacilityApplicationRepository,
} from './repositories/facilityApplication.repository';
import { FacilityRepository, PostgresFacilityRepository } from './repositories/facility.repository';
import { PostgresQrRepository, QrRepository } from './repositories/qr.repository';
import { createAppointmentRouter } from './routes/appointment.routes';
import { createAuthRouter } from './routes/auth.routes';
import { createDoctorRouter } from './routes/doctor.routes';
import {
  createAdminFacilityApplicationRouter,
  createFacilityApplicationRouter,
} from './routes/facilityApplication.routes';
import {
  createAdminFacilityRouter,
  createFacilityRouter,
} from './routes/facility.routes';
import { createCheckInRouter, createQrRouter } from './routes/qr.routes';
import { createNotificationRouter } from './routes/notification.routes';
import { createReportRouter } from './routes/report.routes';
import { createSyncRouter } from './routes/sync.routes';
import { AppointmentService } from './services/appointment.service';
import { AppError, AuthService } from './services/auth.service';
import { DoctorService } from './services/doctor.service';
import { FacilityApplicationService } from './services/facilityApplication.service';
import { FacilityService } from './services/facility.service';
import {
  createPushProvider,
  DeviceTokenStore,
  NotificationRepository,
  NotificationService,
  PostgresDeviceTokenStore,
  PostgresNotificationRepository,
  PushProvider,
} from './services/notification.service';
import { createOtpProvider, OtpProvider } from './services/otp.service';
import { QrService } from './services/qr.service';
import {
  PostgresReportRepository,
  ReportRepository,
  ReportService,
} from './services/report.service';
import { reportError } from './services/sentry.service';
import { SyncService } from './services/sync.service';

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
  facilityRepo?: FacilityRepository;
  doctorRepo?: DoctorRepository;
  appointmentRepo?: AppointmentRepository;
  qrRepo?: QrRepository;
  notificationRepo?: NotificationRepository;
  deviceTokenStore?: DeviceTokenStore;
  facilityApplicationRepo?: FacilityApplicationRepository;
  pushProvider?: PushProvider;
  reportRepo?: ReportRepository;
  otpProvider?: OtpProvider;
  authRateLimitMax?: number;
}

export function createApp(deps?: AppDependencies) {
  const app = express();

  app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
  app.use(cors());
  app.use(compression());
  app.use(express.json({ limit: '12mb' }));
  app.use('/uploads', express.static(path.resolve(process.cwd(), 'uploads')));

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

  const facilityRepo = deps?.facilityRepo ?? new PostgresFacilityRepository(pool);
  const facilityService = new FacilityService(facilityRepo);
  app.use('/api/v1/facilities', createFacilityRouter(facilityService));
  app.use('/api/v1/admin', createAdminFacilityRouter(facilityService));

  const doctorRepo = deps?.doctorRepo ?? new PostgresDoctorRepository(pool);
  const doctorService = new DoctorService(doctorRepo);
  app.use('/api/v1/doctors', createDoctorRouter(doctorService));

  const notificationRepo =
    deps?.notificationRepo ?? new PostgresNotificationRepository(pool);
  const deviceTokenStore =
    deps?.deviceTokenStore ?? new PostgresDeviceTokenStore(pool);
  const pushProvider =
    deps?.pushProvider ??
    createPushProvider({
      deviceTokens: deviceTokenStore,
      serviceAccountJson: env.firebaseServiceAccountJson,
    });
  const notificationService = new NotificationService(
    notificationRepo,
    pushProvider,
    deviceTokenStore
  );
  app.use('/api/v1/notifications', createNotificationRouter(notificationService));

  const facilityApplicationRepo =
    deps?.facilityApplicationRepo ??
    new PostgresFacilityApplicationRepository(pool);
  const facilityApplicationService = new FacilityApplicationService(
    facilityApplicationRepo,
    notificationService,
    authRepo
  );
  app.use(
    '/api/v1/facility-applications',
    createFacilityApplicationRouter(facilityApplicationService)
  );
  app.use(
    '/api/v1/admin',
    createAdminFacilityApplicationRouter(facilityApplicationService)
  );

  const appointmentRepo =
    deps?.appointmentRepo ?? new PostgresAppointmentRepository(pool);
  const appointmentService = new AppointmentService(
    appointmentRepo,
    notificationService,
    doctorRepo
  );
  app.use('/api/v1/appointments', createAppointmentRouter(appointmentService));

  const qrRepo = deps?.qrRepo ?? new PostgresQrRepository(pool);
  const qrService = new QrService(qrRepo, notificationService, doctorRepo);
  app.use('/api/v1/qr', createQrRouter(qrService));
  app.use('/api/v1/check-ins', createCheckInRouter(qrService));

  const syncService = new SyncService(appointmentService);
  app.use('/api/v1/sync', createSyncRouter(syncService));

  const reportRepo = deps?.reportRepo ?? new PostgresReportRepository(pool);
  const reportService = new ReportService(reportRepo);
  app.use('/api/v1/reports', createReportRouter(reportService));

  // Centralized error handler
  app.use((err: unknown, req: Request, res: Response, _next: NextFunction) => {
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
    reportError(err, { path: req.path, method: req.method });
    console.error('Unhandled error:', err);
    res.status(500).json({ error: 'Internal server error' });
  });

  return app;
}
