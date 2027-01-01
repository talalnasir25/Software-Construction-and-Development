// Shared by all tests: an empty test database and a running backend.
// Tests use the database "carp_test", so they never touch the real data.

process.env.PGDATABASE = 'carp_test';

import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { AddressInfo } from 'node:net';
import { after, before } from 'node:test';

const { passwordCost } = await import('../src/auth/passwords.ts');
export const realPasswordCost = { ...passwordCost };
Object.assign(passwordCost, { N: 1024, p: 1 }); // the tests create hundreds of accounts

const { createApp } = await import('../src/app.ts');
const { pool, query } = await import('../src/db.ts');
const { loadPlaces } = await import('../src/locations/load-places.ts');
const { migrate } = await import('../src/migrate.ts');

export { pool, query };

let base = '';
const placeIds = new Map<string, number>();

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
    for (const place of await query<{ id: number; name: string }>('SELECT id, name FROM locations')) placeIds.set(place.name, place.id);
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

/** The full address of a path, for tests that need more than call() gives. */
export const addressOf = (path: string): string => base + path;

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

export interface Person {
  token: string;
  id: number;
}

/** Signs up an account and returns its token and id. */
export async function signUp(account: object): Promise<Person> {
  const { status, body } = await call('POST', '/auth/signup', account);
  if (status !== 201) throw new Error(`Sign up failed: ${JSON.stringify(body)}`);
  return { token: body.token, id: body.user.id };
}

export async function onlineDriver(changes: object = {}): Promise<Person> {
  const person = await signUp(newDriver(changes));
  await call('PUT', '/driver/online', { online: true }, person.token);
  return person;
}

export function placeId(name: string): number {
  const id = placeIds.get(name);
  assert.ok(id, `${name} is in the list of places`);
  return id;
}

let hour = 24;

/** A valid booking. Every call uses another hour, so rides don't get in each other's way. */
export function trip(changes: object = {}) {
  hour += 2;
  return {
    pickupId: placeId('G-11 Markaz'),
    dropoffId: placeId('COMSATS University'),
    pickupAt: new Date(Date.now() + hour * 3_600_000).toISOString(),
    passengers: 1,
    vehicleType: 'car',
    requestKey: randomUUID(),
    ...changes,
  };
}

export async function bookAs(rider: Person, changes: object = {}) {
  const { status, body } = await call('POST', '/rides', trip(changes), rider.token);
  assert.equal(status, 201, JSON.stringify(body));
  return body.ride;
}

/** Accepts, starts, completes or cancels a ride. */
export const step = (ride: { id: number }, name: string, person: Person) => call('POST', `/rides/${ride.id}/${name}`, {}, person.token);
