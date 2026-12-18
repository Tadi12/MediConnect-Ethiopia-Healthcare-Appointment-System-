import { createApp } from './app';
import { env } from './config/env';
import { runMigrations } from './db/migrate';
import { pool } from './db/pool';
import { PostgresAppointmentRepository } from './repositories/appointment.repository';
import { PostgresWaitlistRepository } from './repositories/waitlist.repository';
import {
  createPushProvider,
  NotificationService,
  PostgresDeviceTokenStore,
  PostgresNotificationRepository,
} from './services/notification.service';
import {
  SchedulerService,
  schedulerRepositoryFrom,
} from './services/scheduler.service';
import { initSentry, reportError } from './services/sentry.service';

async function main() {
  if (
    initSentry({
      dsn: env.sentryDsn,
      environment: env.sentryEnvironment || env.nodeEnv,
      tracesSampleRate: env.sentryTracesSampleRate,
    })
  ) {
    console.log('Sentry error tracking enabled');
  }
  process.on('unhandledRejection', (reason) => {
    console.error('Unhandled rejection:', reason);
    reportError(reason, { source: 'unhandledRejection' });
  });
  process.on('uncaughtException', (err) => {
    console.error('Uncaught exception:', err);
    reportError(err, { source: 'uncaughtException' });
  });

  const applied = await runMigrations();
  if (applied.length > 0) {
    console.log(`Applied migrations: ${applied.join(', ')}`);
  }

  const deviceTokenStore = new PostgresDeviceTokenStore(pool);
  const pushProvider = createPushProvider({
    deviceTokens: deviceTokenStore,
    serviceAccountJson: env.firebaseServiceAccountJson,
  });

  const app = createApp({ pushProvider, deviceTokenStore });

  app.listen(env.port, '0.0.0.0', () => {
    console.log(`MediConnect API listening on http://0.0.0.0:${env.port}`);
    console.log(`Swagger UI available at http://0.0.0.0:${env.port}/api/docs`);
  });

  if (env.schedulerEnabled) {
    const scheduler = new SchedulerService(
      schedulerRepositoryFrom(new PostgresAppointmentRepository(pool)),
      new NotificationService(
        new PostgresNotificationRepository(pool),
        pushProvider,
        deviceTokenStore
      ),
      { missedGraceMinutes: env.missedGraceMinutes },
      new PostgresWaitlistRepository(pool)
    );
    scheduler.start(env.schedulerIntervalMs);
    console.log(
      `Background scheduler started (interval ${env.schedulerIntervalMs}ms, missed grace ${env.missedGraceMinutes}m)`
    );
    const shutdown = () => {
      scheduler.stop();
      process.exit(0);
    };
    process.on('SIGINT', shutdown);
    process.on('SIGTERM', shutdown);
  }
}

main().catch(async (err) => {
  console.error('Failed to start server:', err);
  await pool.end().catch(() => undefined);
  process.exit(1);
});
