// Shared by all tests: an empty test database and a running backend.
// Tests use the database "carp_test", so they never touch the real data.

process.env.PGDATABASE = 'carp_test';

import { randomUUID } from 'node:crypto';
import type { AddressInfo } from 'node:net';
import { after, before } from 'node:test';

const { createApp } = await import('../src/app.ts');
const { pool, query } = await import('../src/db.ts');
const { loadPlaces } = await import('../src/locations/load-places.ts');
const { migrate } = await import('../src/migrate.ts');

export { pool, query };

let base = '';

/**
 * Call this once at the top of a test file. Each file gets its own tables, so files can run
 * side by side. [prepare] runs when the backend is ready, before the first test.
 */
export function useBackend(prepare?: () => Promise<void>): void {
  const schema = `test_${randomUUID().replaceAll('-', '')}`;
  let server: ReturnType<ReturnType<typeof createApp>['listen']>;

  before(async () => {
    pool.options.options = `-c search_path=${schema}`;
    await query(`CREATE SCHEMA ${schema}`);
    await migrate();
    await loadPlaces();
    server = createApp().listen(0, '127.0.0.1');
    await new Promise((resolve) => server.once('listening', resolve));
    base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    await prepare?.();
  });

  after(async () => {
    server.closeAllConnections();
    server.close();
    await query(`DROP SCHEMA ${schema} CASCADE`);
    await pool.end();
  });
}

export interface Answer {
  status: number;
  body: any;
}

/** Sends a request like the app does. */
export async function call(method: string, path: string, body?: unknown, token?: string): Promise<Answer> {
  const response = await fetch(base + path, {
    method,
    headers: {
      ...(body === undefined ? {} : { 'Content-Type': 'application/json' }),
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: response.status, body: await response.json() };
}

let count = 0;

export function newRider(changes: object = {}) {
  count += 1;
  return {
    name: `Test Rider ${count}`,
    email: `rider${count}@example.com`,
    phone: '0300-0000001',
    password: 'test-password',
    role: 'rider',
    ...changes,
  };
}

export function newDriver(changes: object = {}) {
  count += 1;
  return {
    name: `Test Driver ${count}`,
    email: `driver${count}@example.com`,
    phone: '0300-0000002',
    password: 'test-password',
    role: 'driver',
    vehicle: { type: 'car', model: 'Suzuki Alto', color: 'White', plate: `TST-${1000 + count}`, seats: 4 },
    ...changes,
  };
}

/** Signs up an account and returns its token and id. */
export async function signUp(account: object): Promise<{ token: string; id: number }> {
  const { status, body } = await call('POST', '/auth/signup', account);
  if (status !== 201) throw new Error(`Sign up failed: ${JSON.stringify(body)}`);
  return { token: body.token, id: body.user.id };
}
