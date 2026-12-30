// The admin view: lists and totals match the database, and nobody else can open it.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { hashPassword } from '../src/auth/passwords.ts';
import { fillDemoData } from '../src/demo/fill.ts';
import { createUser } from '../src/users/users.ts';
import { call, newDriver, newRider, query, signUp, useBackend } from './helpers.ts';

let admin = '';
useBackend(async () => {
  await fillDemoData({ withAdmin: false });
  const login = { email: 'boss@example.com', password: 'test-password' };
  await createUser({ name: 'Boss', phone: '0300-0000009', role: 'admin', email: login.email, passwordHash: await hashPassword(login.password) });
  admin = (await call('POST', '/auth/login', login)).body.token;
});

const get = async (path: string) => (await call('GET', path, undefined, admin)).body;
const count = async (sql: string) => (await query<{ count: number }>(`SELECT count(*) AS count FROM ${sql}`))[0]!.count;

test('the totals match the database', async () => {
  const { users, rides, money } = await get('/admin/summary');
  assert.equal(users.riders, 25);
  assert.equal(users.drivers, 10);
  assert.equal(users.driversOnline, await count('driver_profiles WHERE is_online'));
  assert.equal(rides.total, await count('rides'));
  assert.equal(rides.byChat, await count(`rides WHERE booked_by = 'ai'`));
  const statuses = ['requested', 'accepted', 'started', 'completed', 'cancelled'];
  for (const status of statuses) assert.equal(rides[status], await count(`rides WHERE status = '${status}'`), status);
  assert.equal(rides.total, statuses.reduce((sum, status) => sum + rides[status], 0));
  const [sums] = await query<{ fares: number; commission: number }>('SELECT sum(final_fare) AS fares, sum(commission) AS commission FROM rides');
  assert.ok(money.commission > 0);
  assert.deepEqual(money, sums);
});

test('the ride list shows everything, newest first, and can be filtered', async () => {
  const total = await count('rides');
  const all = await get('/admin/rides?limit=500');
  assert.equal(all.total, total);
  assert.equal(all.rides.length, total);
  const ids = all.rides.map((ride: any) => ride.id);
  assert.deepEqual(ids, [...ids].sort((a, b) => b - a));

  const first = await get('/admin/rides');
  assert.deepEqual(first.rides, all.rides.slice(0, 50));
  assert.equal(first.total, total);

  const completed = await get('/admin/rides?status=completed&limit=500');
  assert.equal(completed.total, await count(`rides WHERE status = 'completed'`));
  assert.ok(completed.rides.length === completed.total && completed.rides.every((ride: any) => ride.status === 'completed' && ride.driver.phone && ride.commission > 0));
});

test('the user list shows riders and drivers with their rides, but no password', async () => {
  const all = await get('/admin/users?limit=500');
  assert.equal(all.total, 35);
  assert.equal(all.users.length, 35);
  assert.equal(all.users.filter((user: any) => user.role === 'driver' && user.vehicle).length, 10);
  assert.doesNotMatch(JSON.stringify(all), /password/i);
  for (const user of all.users.slice(0, 5)) assert.equal(user.rideCount, await count(`rides WHERE ${user.id} IN (rider_id, driver_id)`));
  const drivers = await get('/admin/users?role=driver');
  assert.deepEqual([drivers.total, drivers.users.length], [10, 10]);
});

test('the admin can open any ride, but can not book, cancel or drive', async () => {
  const [ride] = (await get('/admin/rides?status=requested')).rides;
  const opened = await call('GET', `/rides/${ride.id}`, undefined, admin);
  assert.equal(opened.status, 200);
  assert.equal(opened.body.ride.rider.phone, ride.rider.phone);
  assert.equal((await call('POST', `/rides/${ride.id}/cancel`, undefined, admin)).status, 403);
  assert.equal((await call('POST', `/rides/${ride.id}/accept`, undefined, admin)).status, 403);
  assert.equal((await call('GET', '/rides?list=upcoming', undefined, admin)).status, 403);
});

test('riders, drivers and strangers are refused', async () => {
  const people = [await signUp(newRider()), await signUp(newDriver())];
  for (const path of ['/admin/summary', '/admin/rides', '/admin/users', '/admin/anything']) {
    assert.equal((await call('GET', path)).status, 401, path);
    for (const { token } of people) assert.equal((await call('GET', path, undefined, token)).status, 403, path);
  }
  assert.equal((await call('GET', '/admin/rides?status=nonsense', undefined, admin)).status, 400);
  assert.equal((await call('GET', '/admin/rides?limit=9999', undefined, admin)).status, 400);
});
