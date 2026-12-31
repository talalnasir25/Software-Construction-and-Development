// The demo data must follow the same rules as real data.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { fillDemoData } from '../src/demo/fill.ts';
import { call, query, useBackend } from './helpers.ts';

useBackend(async () => {
  await fillDemoData({ withAdmin: false });
});

const count = async (sql: string) => (await query<{ count: number }>(`SELECT count(*) AS count FROM ${sql}`))[0]!.count;

test('creates riders, drivers with vehicles and 200 past rides', async () => {
  assert.equal(await count(`users WHERE role = 'rider'`), 25);
  assert.equal(await count(`users u JOIN vehicles v ON v.driver_id = u.id WHERE u.role = 'driver'`), 10);
  assert.equal(await count(`rides WHERE status IN ('completed', 'cancelled')`), 200);
  assert.ok((await count(`rides WHERE status = 'requested' AND pickup_at > now()`)) >= 5);
  assert.equal(await count(`users WHERE role = 'admin'`), 0);
});

test('every ride has a complete history in the right order', async () => {
  assert.equal(await count(`rides r WHERE NOT EXISTS (SELECT 1 FROM ride_events e WHERE e.ride_id = r.id AND e.to_status = r.status)`), 0);
  assert.equal(await count(`ride_events a JOIN ride_events b ON a.ride_id = b.ride_id AND a.id < b.id AND a.created_at > b.created_at`), 0);
  assert.equal(await count(`rides WHERE status = 'completed' AND (driver_id IS NULL OR commission IS NULL OR pickup_at > now())`), 0);
});

test('no driver has two rides at the same time', async () => {
  const overlaps = await count(
    `rides a JOIN rides b ON a.driver_id = b.driver_id AND a.id < b.id AND abs(extract(epoch FROM a.pickup_at - b.pickup_at)) < 3600`,
  );
  assert.equal(overlaps, 0);
});

test('only completed rides are rated, by the two people who were there, and nearly all ratings are good', async () => {
  const wrong = `ratings t JOIN rides r ON r.id = t.ride_id WHERE r.status <> 'completed' OR t.created_at < r.updated_at
    OR (t.rated_by, t.rated_user) NOT IN ((r.rider_id, r.driver_id), (r.driver_id, r.rider_id))`;
  assert.equal(await count(wrong), 0);
  assert.ok((await count('ratings')) > 150);
  assert.equal(await count(`user_ratings s JOIN driver_profiles p ON p.user_id = s.user_id WHERE s.average BETWEEN 4 AND 5`), 10);
});

test('the login screen gets the demo logins, and they work', async () => {
  const { body } = await call('GET', '/config');
  assert.equal(body.demoLogins.length, 4);
  for (const { email, password } of body.demoLogins) {
    const login = await call('POST', '/auth/login', { email, password });
    assert.equal(login.status, 200);
    const rides = await call('GET', '/rides?list=past', undefined, login.body.token);
    assert.ok(rides.body.rides.length > 5, `${email} has a history`);
    const newest = rides.body.rides.find((ride: { status: string }) => ride.status === 'completed');
    assert.deepEqual(newest.ratings, { byRider: null, byDriver: null }, `${email} can still rate the newest ride`);
  }
});
