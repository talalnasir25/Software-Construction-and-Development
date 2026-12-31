// The connection to PostgreSQL. Everything that needs the database goes through here.

import pg from 'pg';
import './config.ts'; // loads backend/.env first

// PostgreSQL sends these number types as text. We want normal numbers.
pg.types.setTypeParser(pg.types.builtins.INT8, Number);
pg.types.setTypeParser(pg.types.builtins.NUMERIC, Number);

// Reads PGHOST, PGPORT, PGUSER, PGPASSWORD and PGDATABASE by itself.
export const pool = new pg.Pool({ max: 10, connectionTimeoutMillis: 5000 });
pool.on('error', (error) => console.error('Database connection lost:', error.message));

/** Either the shared pool or one connection inside a transaction. */
export type Db = pg.Pool | pg.PoolClient;

/** Runs one SQL statement. Values are always passed separately ($1, $2, ...), never pasted into the SQL. */
export async function query<Row extends object>(sql: string, values: unknown[] = [], db: Db = pool): Promise<Row[]> {
  const result = await db.query(sql, values);
  return result.rows as Row[];
}

/** Runs several statements together: either all of them are saved or none. */
export async function inTransaction<Result>(work: (db: pg.PoolClient) => Promise<Result>): Promise<Result> {
  const client = await pool.connect();
  let broken = false;
  // Without this, a connection that is lost in the middle would stop the whole backend.
  const onError = (error: Error) => {
    broken = true;
    console.error('Database connection lost:', error.message);
  };
  client.on('error', onError);
  try {
    await client.query('BEGIN');
    const result = await work(client);
    await client.query('COMMIT');
    return result;
  } catch (error) {
    await client.query('ROLLBACK').catch(() => (broken = true));
    throw error;
  } finally {
    client.off('error', onError);
    client.release(broken);
  }
}

/** Did the database refuse this because the value already exists? */
export function isDuplicate(error: unknown, constraint: string): boolean {
  const problem = error as { code?: string; constraint?: string };
  return problem?.code === '23505' && problem.constraint === constraint;
}
