// Brings the database up to date: runs every file in db/migrations that has not run yet.

import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { backendDir } from './config.ts';
import { inTransaction, query } from './db.ts';

export async function migrate(): Promise<string[]> {
  const folder = join(backendDir, 'db', 'migrations');
  const files = readdirSync(folder)
    .filter((file) => file.endsWith('.sql'))
    .sort();

  return inTransaction(async (db) => {
    await db.query('SELECT pg_advisory_xact_lock(3000)'); // only one backend at a time
    await db.query(`CREATE TABLE IF NOT EXISTS schema_migrations (
      version    text PRIMARY KEY,
      applied_at timestamptz NOT NULL DEFAULT now()
    )`);
    const done = await query<{ version: string }>('SELECT version FROM schema_migrations', [], db);
    const missing = files.filter((file) => !done.some((row) => row.version === file));
    for (const file of missing) {
      await db.query(readFileSync(join(folder, file), 'utf8'));
      await db.query('INSERT INTO schema_migrations (version) VALUES ($1)', [file]);
    }
    return missing;
  });
}
