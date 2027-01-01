// Attacks that the backend has to survive: no login, the wrong role, copied tokens, SQL and
// scripts in texts, made-up fields, and floods of requests.
// More of this is in the other tests: accounts, forgot-password, rides, offers, live-map and agent.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createApp } from '../src/app.ts';
import { hashPassword } from '../src/auth/passwords.ts';
import { createUser } from '../src/users/users.ts';
import { addressOf, bookAs, call, newDriver, newRider, placeId, query, signUp, trip, useBackend } from './helpers.ts';

useBackend();

const everyone = ['nobody', 'rider', 'driver', 'admin'];
const loggedIn = ['rider', 'driver', 'admin'];

/** Who may use which address. An address that is missing here, or too much, makes the test fail. */
const access: Record<string, string[]> = {
  'GET /health': everyone,
  'GET /config': everyone,
  'GET /connect': everyone,
  'POST /auth/signup': everyone,
  'POST /auth/login': everyone,
  'POST /auth/forgot': everyone,
  'POST /auth/reset': everyone,
  'GET /me': loggedIn,
  'PATCH /me': loggedIn,
  'PUT /me/phone': loggedIn,
  'PUT /me/vehicle': ['driver'],
  'GET /locations': loggedIn,
  'POST /fares/estimate': ['rider'],
  'POST /rides': ['rider'],
  'GET /rides': ['rider', 'driver'],
  'GET /rides/:id': loggedIn,
  'POST /rides/:id/cancel': ['rider', 'driver'],
  'PUT /rides/:id/rating': ['rider', 'driver'],
  'POST /rides/:id/accept': ['driver'],
  'POST /rides/:id/start': ['driver'],
  'POST /rides/:id/complete': ['driver'],
  'GET /offers': ['rider'],
  'POST /offers/:id/take': ['rider'],
  'GET /driver/offers': ['driver'],
  'POST /driver/offers': ['driver'],
  'DELETE /driver/offers/:id': ['driver'],
  'GET /driver/requests': ['driver'],
  'PUT /driver/online': ['driver'],
  'GET /driver/live': ['driver'],
  'PUT /driver/position': ['driver'],
  'GET /ai/status': ['rider'],
  'GET /ai/messages': ['rider'],
  'POST /ai/messages': ['rider'],
  'DELETE /ai/messages': ['rider'],
  'GET /admin/summary': ['admin'],
  'GET /admin/rides': ['admin'],
  'GET /admin/users': ['admin'],
  'POST /auth/logout': loggedIn, // last, because it ends the login
};

interface Layer {
  route?: { path: string; methods: Record<string, boolean> };
  handle?: { stack?: Layer[] };
}
const addressesIn = (layers: Layer[]): string[] =>
  layers.flatMap(({ route, handle }) => (route ? Object.keys(route.methods).map((method) => `${method.toUpperCase()} ${route.path}`) : addressesIn(handle?.stack ?? [])));

test('every address of the backend refuses everyone who should not be there', async () => {
  const all = addressesIn((createApp().router as unknown as { stack: Layer[] }).stack);
  assert.deepEqual(all.sort(), Object.keys(access).sort(), 'every address is in the list above');

  const boss = { email: 'boss@example.com', password: 'test-password' };
  await createUser({ name: 'Boss', phone: '0300-0000009', role: 'admin', email: boss.email, passwordHash: await hashPassword(boss.password) });
  const tokens: Record<string, string | undefined> = {
    nobody: undefined,
    rider: (await signUp(newRider())).token,
    driver: (await signUp(newDriver())).token,
    admin: (await call('POST', '/auth/login', boss)).body.token,
  };
  for (const [address, allowed] of Object.entries(access)) {
    const [method, path] = address.split(' ') as [string, string];
    for (const [who, token] of Object.entries(tokens)) {
      const { status, body } = await call(method, path.replace(':id', '1'), method === 'GET' ? undefined : {}, token).catch(() => ({ status: 400, body: null })); // "/connect" is a page
      if (allowed.includes(who)) assert.ok(status !== 401 && status !== 403 || body?.error.code === 'WRONG_LOGIN', `${who} may use ${address}, but got ${status}`);
      else assert.equal(status, who === 'nobody' ? 401 : 403, `${who} must not use ${address}`);
    }
  }
});

test('a made-up, changed, expired or logged-out token is worthless', async () => {
  const { token, id } = await signUp(newRider());
  const me = (value: string) => fetch(addressOf('/me'), { headers: { Authorization: value } }).then((answer) => answer.status);
  assert.equal(await me(`Bearer ${token}`), 200);
  for (const wrong of ['', 'Bearer', 'Bearer ', token, `Basic ${token}`, `Bearer ${token}x`, `Bearer ${token.slice(1)}`, `Bearer ${token.toLowerCase()}`, "Bearer ' OR '1'='1", 'Bearer null', 'Bearer undefined']) {
    assert.equal(await me(wrong), 401, wrong);
  }
  // The fingerprint from a stolen database is no token either.
  const [saved] = await query<{ hash: string }>('SELECT token_hash AS hash FROM sessions WHERE user_id = $1', [id]);
  assert.equal(await me(`Bearer ${saved!.hash}`), 401);

  await query(`UPDATE sessions SET expires_at = now() - interval '1 second' WHERE user_id = $1`, [id]);
  assert.equal(await me(`Bearer ${token}`), 401, 'expired');

  const other = await signUp(newRider());
  assert.equal((await call('POST', '/auth/logout', {}, other.token)).status, 200);
  assert.equal((await call('GET', '/me', undefined, other.token)).status, 401, 'logged out');
});

test('nobody can give himself a role, a price or a driver', async () => {
  assert.equal((await call('POST', '/auth/signup', newRider({ role: 'admin' }))).status, 400);
  const rider = await signUp(newRider({ isAdmin: true, is_active: true, id: 1, rating: { average: 5, count: 99 } }));
  const before = (await call('GET', '/me', undefined, rider.token)).body.user;
  assert.equal(before.role, 'rider');
  assert.equal(before.rating, null);

  const { body } = await call('PATCH', '/me', { name: 'New Name', phone: '0300-0000003', role: 'admin', email: 'boss@example.com', id: 1 }, rider.token);
  assert.deepEqual(body.user, { ...before, name: 'New Name', phone: '0300-0000003' });

  const driver = await signUp(newDriver());
  const ride = await bookAs(rider, { estimatedFare: 1, finalFare: 1, fare: 1, status: 'completed', driverId: driver.id, riderId: driver.id, distanceKm: 0.1 });
  const [saved] = await query<object>('SELECT rider_id, driver_id, status, final_fare, estimated_fare > 500 AS "realFare", distance_km > 10 AS "realDistance" FROM rides WHERE id = $1', [ride.id]);
  assert.deepEqual(saved, { rider_id: rider.id, driver_id: null, status: 'requested', final_fare: null, realFare: true, realDistance: true });
});

test('SQL in a text or a number is only a text', async () => {
  const attacks = ["' OR '1'='1", "'; DROP TABLE users; --", "1; DELETE FROM rides", "' UNION SELECT password_hash FROM users --", '$1', '%', '\\', '\u0000'];
  const rider = await signUp(newRider());
  const count = async () => (await query<object>('SELECT (SELECT count(*) FROM users) AS users, (SELECT count(*) FROM rides) AS rides, (SELECT count(*) FROM locations) AS places'))[0];
  const before = await count();
  for (const attack of attacks) {
    const text = encodeURIComponent(attack);
    const answers = {
      login: await call('POST', '/auth/login', { email: attack, password: attack }),
      'login with a real email': await call('POST', '/auth/login', { email: 'rider1@example.com', password: attack }),
      'forgot password': await call('POST', '/auth/forgot', { email: attack }),
      'search for a place': await call('GET', `/locations?search=${text}`, undefined, rider.token),
      'list of rides': await call('GET', `/rides?list=${text}`, undefined, rider.token),
      'one ride': await call('GET', `/rides/${text}`, undefined, rider.token),
      booking: await call('POST', '/rides', trip({ pickupId: attack, requestKey: `${attack}-12345678` }), rider.token),
      'offers nearby': await call('GET', `/offers?pickupId=${text}&dropoffId=${text}`, undefined, rider.token),
    };
    for (const [name, { status, body }] of Object.entries(answers)) {
      assert.ok(status === 200 || (status >= 400 && status < 500), `${name}: ${attack} gives ${status}`);
      assert.doesNotMatch(JSON.stringify(body), /scrypt|syntax|SELECT|relation/, name);
    }
    assert.notEqual(answers['login with a real email'].status, 200);
    if (attack.includes('OR')) assert.deepEqual(answers['search for a place'].body.places ?? [], [], 'a search never returns everything by a trick');
  }
  assert.deepEqual(await count(), before);

  // A name may look like SQL. It is saved exactly as it was typed.
  const name = "Robert'); DROP TABLE users;--";
  const { body } = await call('PATCH', '/me', { name, phone: '0300-0000003' }, rider.token);
  assert.equal(body.user.name, name);
});

test('HTML and scripts stay plain text', async () => {
  const name = '<script>alert(1)</script><img src=x onerror=alert(1)>';
  const { token } = await signUp(newRider({ name }));
  const answer = await fetch(addressOf('/me'), { headers: { Authorization: `Bearer ${token}` } });
  assert.match(answer.headers.get('content-type')!, /^application\/json/);
  assert.equal(((await answer.json()) as any).user.name, name);
});

test('answers have safety headers and do not tell what the backend is made of', async () => {
  for (const path of ['/health', '/connect', '/me', '/nothing-here']) {
    const { headers } = await fetch(addressOf(path));
    assert.equal(headers.get('x-powered-by'), null);
    assert.equal(headers.get('server'), null);
    assert.equal(headers.get('x-content-type-options'), 'nosniff');
    assert.equal(headers.get('x-frame-options'), 'SAMEORIGIN');
    assert.match(headers.get('content-security-policy')!, /script-src 'self'/);
    assert.equal(headers.get('access-control-allow-origin'), null, 'other websites can not read the answers');
  }
});

test('errors explain what the user did wrong, and nothing about the inside', async () => {
  const { token } = await signUp(newRider());
  const send = async (init: RequestInit) => {
    const answer = await fetch(addressOf('/rides'), { method: 'POST', ...init, headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}`, ...init.headers } });
    return { status: answer.status, text: await answer.text() };
  };
  const answers = [
    await send({ body: '{"pickupId": ' }),
    await send({ body: '[]' }),
    await send({ body: 'null' }),
    await send({ body: '"text"' }),
    await send({ body: JSON.stringify({ __proto__: { isAdmin: true }, constructor: { prototype: { isAdmin: true } } }) }),
    await send({ body: '['.repeat(9000) }),
    await send({ body: 'pickupId=1', headers: { 'Content-Type': 'application/x-www-form-urlencoded' } }),
    await send({ body: JSON.stringify(trip({ pickupId: 1e99 })) }),
    await send({ body: JSON.stringify(trip({ passengers: -1 })) }),
    await send({ body: JSON.stringify(trip({ pickupAt: 'tomorrow' })) }),
  ];
  for (const { status, text } of answers) {
    assert.equal(status, 400, text);
    assert.deepEqual(Object.keys(JSON.parse(text)), ['error']);
    assert.doesNotMatch(text, /node_modules|\.ts|at .+:\d+|SELECT|postgres/i);
  }
  const big = await send({ body: JSON.stringify(trip({ note: 'x'.repeat(21_000) })) });
  assert.equal(big.status, 413);
  assert.equal(({} as any).isAdmin, undefined);
});

test('IDs that do not exist, or are no IDs, find nothing', async () => {
  const rider = await signUp(newRider());
  for (const id of ['0', '-1', '999999', '2147483648', '99999999999999999999', '1.5', '1e3', 'abc', '..%2F..%2Fetc%2Fpasswd', '%00']) {
    const { status } = await call('GET', `/rides/${id}`, undefined, rider.token);
    assert.equal(status, 404, id);
  }
  const { status } = await call('POST', '/rides', trip({ pickupId: 999_999, dropoffId: placeId('NUST') }), rider.token);
  assert.ok(status >= 400 && status < 500);
});

test('one network can not try a few passwords on very many accounts', async () => {
  const tryOne = async (network: string, login: object) => {
    const answer = await fetch(addressOf('/auth/login'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Forwarded-For': network },
      body: JSON.stringify(login),
    });
    return answer.status;
  };
  const account = newRider();
  await signUp(account);
  // A right login does not count, because a whole class can share one network.
  for (let i = 0; i < 5; i++) assert.equal(await tryOne('203.0.113.10', account), 200);
  const answers = await Promise.all(Array.from({ length: 110 }, (_, index) => tryOne('203.0.113.10', { email: `victim${index}@example.com`, password: '12345678' })));
  assert.equal(answers.filter((status) => status === 401).length, 100);
  assert.equal(answers.filter((status) => status === 429).length, 10);
  assert.equal(await tryOne('203.0.113.11', account), 200, 'other networks are not affected');
});

test('a phone that floods the backend is stopped, the others are not', async () => {
  const from = (phone: string) => fetch(addressOf('/connect'), { headers: { 'X-Forwarded-For': phone } }).then(({ status }) => status);
  const answers: number[] = [];
  for (let i = 0; i < 13; i++) answers.push(...(await Promise.all(Array.from({ length: 100 }, () => from('203.0.113.1')))));
  assert.equal(answers.filter((status) => status === 200).length, 1200);
  assert.equal(answers.filter((status) => status === 429).length, 100);
  assert.equal(await from('203.0.113.2'), 200);
});
