import { createApp } from './app';
import { env } from './config/env';
import { runMigrations } from './db/migrate';
import { pool } from './db/pool';
import { PostgresAppointmentRepository } from './repositories/appointment.repository';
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

async function main() {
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

  app.listen(env.port, () => {
    console.log(`MediConnect API listening on http://localhost:${env.port}`);
    console.log(`Swagger UI available at http://localhost:${env.port}/api/docs`);
  });

  if (env.schedulerEnabled) {
    const scheduler = new SchedulerService(
      schedulerRepositoryFrom(new PostgresAppointmentRepository(pool)),
      new NotificationService(
        new PostgresNotificationRepository(pool),
        pushProvider,
        deviceTokenStore
      ),
      { missedGraceMinutes: env.missedGraceMinutes }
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
