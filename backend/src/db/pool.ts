import { Pool, PoolClient, QueryResult, QueryResultRow, types } from 'pg';
import { env } from '../config/env';

// Keep PostgreSQL DATE columns as their raw YYYY-MM-DD text. The default parser
// returns a JS Date, which stringifies as "Wed Dec 23" when sliced.
types.setTypeParser(1082, (value: string) => value);

function resolveSslConfig(connectionString: string): boolean | { rejectUnauthorized: boolean } | undefined {
  try {
    const url = new URL(connectionString);
    const isLocal =
      url.hostname === 'localhost' ||
      url.hostname === '127.0.0.1' ||
      url.hostname === '::1';
    if (isLocal) return false;
    return { rejectUnauthorized: true };
  } catch {
    return env.nodeEnv === 'production' ? { rejectUnauthorized: true } : undefined;
  }
}

export const pool = new Pool({
  connectionString: env.databaseUrl,
  max: Number(process.env.PG_POOL_MAX || 10),
  idleTimeoutMillis: Number(process.env.PG_IDLE_TIMEOUT_MS || 30_000),
  connectionTimeoutMillis: Number(process.env.PG_CONNECTION_TIMEOUT_MS || 10_000),
  ssl: resolveSslConfig(env.databaseUrl),
});

pool.on('error', (err) => {
  console.error('Unexpected PostgreSQL pool error:', err.message);
});

export async function query<T extends QueryResultRow = QueryResultRow>(
  text: string,
  params?: unknown[]
): Promise<QueryResult<T>> {
  return pool.query<T>(text, params);
}

export async function withTransaction<T>(
  fn: (client: PoolClient) => Promise<T>
): Promise<T> {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}
