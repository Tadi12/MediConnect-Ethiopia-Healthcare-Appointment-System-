import compression from 'compression';
import cors from 'cors';
import express, { Request, Response } from 'express';
import helmet from 'helmet';
import swaggerUi from 'swagger-ui-express';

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
      get: {
        summary: 'Service health check',
        responses: {
          '200': {
            description: 'API is healthy',
          },
        },
      },
    },
  },
};

export function createApp() {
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

  return app;
}
