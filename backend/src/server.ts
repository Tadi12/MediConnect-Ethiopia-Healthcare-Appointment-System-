import { createApp } from './app';
import { env } from './config/env';
import { runMigrations } from './db/migrate';
import { pool } from './db/pool';

async function main() {
  const applied = await runMigrations();
  if (applied.length > 0) {
    console.log(`Applied migrations: ${applied.join(', ')}`);
  }

  const app = createApp();

  app.listen(env.port, () => {
    console.log(`MediConnect API listening on http://localhost:${env.port}`);
    console.log(`Swagger UI available at http://localhost:${env.port}/api/docs`);
  });
}

main().catch(async (err) => {
  console.error('Failed to start server:', err);
  await pool.end().catch(() => undefined);
  process.exit(1);
});
