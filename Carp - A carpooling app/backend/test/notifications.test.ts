// Runs against a pretend Google server on this PC, which writes down every message.

import assert from 'node:assert/strict';
import { createVerify, generateKeyPairSync } from 'node:crypto';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import type { AddressInfo } from 'node:net';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, beforeEach, test } from 'node:test';
import { bookAs, call, newRider, onlineDriver, placeId, query, signUp, step, useBackend, type Person } from './helpers.ts';

const { pushState, readFirebase, retryAfter, startPush } = await import('../src/notify/firebase.ts');
const { allSent } = await import('../src/notify/notify.ts');
const { cancelExpiredRides } = await import('../src/rides/status.ts');
retryAfter.splice(0, 2, 5, 5); // no long waits in the tests

const { publicKey, privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const sent: { fid: string; notification: { title: string; body: string }; data: Record<string, string> }[] = [];
let tokens = 0;
let problems: { status: number; errorCode?: string }[] = []; // the next answers

const google = createServer((req, res) => {
  let body = '';
  req.on('data', (chunk) => (body += chunk));
  req.on('end', () => {
    const answer = (status: number, json: object) => res.writeHead(status, { 'Content-Type': 'application/json' }).end(JSON.stringify(json));
    if (req.url === '/token') {
      const [head, claims, signature] = new URLSearchParams(body).get('assertion')!.split('.') as [string, string, string];
      const isReal = createVerify('RSA-SHA256').update(`${head}.${claims}`).verify(publicKey, signature, 'base64url');
      tokens += 1;
      return isReal ? answer(200, { access_token: 'let-me-in', expires_in: 3600 }) : answer(400, { error: 'invalid_grant' });
    }
    assert.equal(req.url, '/v1/projects/carp-test/messages:send');
    assert.equal(req.headers.authorization, 'Bearer let-me-in');
    const problem = problems.shift();
    if (problem) return answer(problem.status, { error: { message: 'No', details: [{ errorCode: problem.errorCode }] } });
    sent.push(JSON.parse(body).message);
    answer(200, { name: 'ok' });
  });
});
await new Promise<void>((resolve) => google.listen(0, '127.0.0.1', resolve));
const url = `http://127.0.0.1:${(google.address() as AddressInfo).port}`;

const folder = mkdtempSync(join(tmpdir(), 'carp-firebase-'));
after(() => {
  google.closeAllConnections();
  google.close();
  rmSync(folder, { recursive: true });
});
const appFile = (packageName = 'pk.edu.comsats.carp_app') => ({
  project_info: { project_number: '1234', project_id: 'carp-test' },
  client: [{ client_info: { mobilesdk_app_id: '1:1234:android:ab', android_client_info: { package_name: packageName } }, api_key: [{ current_key: 'public-key' }] }],
});
const keyFile = (changes: object = {}) => ({
  type: 'service_account', project_id: 'carp-test', client_email: 'carp@test', token_uri: `${url}/token`,
  private_key: privateKey.export({ type: 'pkcs8', format: 'pem' }), ...changes,
});
const save = (name: string, json: object) => writeFileSync(join(folder, name), JSON.stringify(json));

let rider: Person;
let driver: Person;
/** Logs a phone in for notifications. */
const phone = (person: Person, pushId: string | null) => call('PUT', '/me/phone', { pushId }, person.token);

useBackend(async () => {
  save('google-services.json', appFile());
  save('carp-key.json', keyFile());
  await startPush(folder, url);
  [rider, driver] = await Promise.all([signUp(newRider({ name: 'Sara Malik' })), onlineDriver({ name: 'Kashif Gill' })]);
  await phone(rider, 'phone-of-rider');
  await phone(driver, 'phone-of-driver');
});
beforeEach(() => {
  sent.length = 0;
  problems = [];
});
/** Who got what since the last look. */
async function news() {
  await allSent();
  return sent.splice(0).map((message) => `${message.fid}: ${message.notification.title}`);
}

test('every step of a ride reaches the right person', async () => {
  assert.equal(pushState(), 'ready');
  const ride = await bookAs(rider);
  await allSent();
  assert.deepEqual(sent[0]!.data, { open: 'requests' });
  assert.match(sent[0]!.notification.body, /^G-11 Markaz to COMSATS University, /);
  assert.match((await news()).join(), /^phone-of-driver: New request, Rs [\d,]+$/);
  await step(ride, 'accept', driver);
  await allSent();
  assert.deepEqual(sent[0]!.data, { open: 'ride', ride: String(ride.id) });
  assert.deepEqual(await news(), ['phone-of-rider: Kashif Gill takes your ride']);
  await step(ride, 'start', driver);
  assert.deepEqual(await news(), ['phone-of-rider: Your ride has started']);
  await step(ride, 'complete', driver);
  assert.deepEqual(await news(), ['phone-of-rider: You have arrived']);
  assert.equal(tokens, 1); // access is asked for once, not for every message
});

test('cancelled rides are reported to the other person', async () => {
  const other = await onlineDriver();
  await phone(other, 'phone-of-other');
  const ride = await bookAs(rider);
  await step(ride, 'accept', driver);
  await news();
  await step(ride, 'cancel', driver);
  const told = await news();
  assert.ok(told.includes('phone-of-rider: Your driver had to cancel'));
  assert.ok(told.some((line) => line.startsWith('phone-of-other: New request')));
  assert.ok(!told.some((line) => line.startsWith('phone-of-driver'))); // not the one who gave it back
  await step(ride, 'accept', other);
  await news();
  await step(ride, 'cancel', rider);
  assert.deepEqual(await news(), ['phone-of-other: Sara Malik cancelled the ride']);

  const late = await bookAs(rider);
  await step(late, 'accept', driver);
  const lonely = await bookAs(rider);
  await query("UPDATE rides SET pickup_at = now() - interval '20 minutes' - make_interval(secs => id) WHERE id = ANY($1)", [[late.id, lonely.id]]);
  await news();
  await step(late, 'cancel', driver);
  assert.deepEqual(await news(), ['phone-of-rider: Your driver cancelled the ride']);
  await cancelExpiredRides();
  assert.deepEqual(await news(), ['phone-of-rider: No driver found']);
  await phone(other, null);
});

test('a driver hears that somebody takes the offered ride', async () => {
  const pickupAt = new Date(Date.now() + 20 * 24 * 3_600_000).toISOString();
  const { offer } = (await call('POST', '/driver/offers', { pickupId: placeId('Soan Garden'), dropoffId: placeId('NUST'), pickupAt }, driver.token)).body;
  await call('POST', `/offers/${offer.id}/take`, { passengers: 2, requestKey: 'take-this-offer' }, rider.token);
  await allSent();
  assert.match(sent[0]!.notification.body, /^Soan Garden to NUST, .+, 2 passengers\.$/);
  assert.deepEqual(await news(), ['phone-of-driver: Sara Malik takes the ride you offered']);
});

test('drivers who are offline or have the wrong vehicle hear nothing', async () => {
  await bookAs(rider, { vehicleType: 'bike' });
  assert.deepEqual(await news(), []);
  await call('PUT', '/driver/online', { online: false }, driver.token);
  await bookAs(rider);
  assert.deepEqual(await news(), []);
  await call('PUT', '/driver/online', { online: true }, driver.token);
});

test('a phone only gets messages for the last person who logged in, and none after logging out', async () => {
  const next = await signUp(newRider());
  await phone(next, 'phone-of-rider');
  await step(await bookAs(rider), 'accept', driver);
  assert.deepEqual((await news()).filter((line) => line.startsWith('phone-of-rider')), []);
  await step(await bookAs(next), 'accept', driver);
  assert.ok((await news()).includes('phone-of-rider: Kashif Gill takes your ride'));
  const ride = await bookAs(next);
  await call('POST', '/auth/logout', {}, next.token);
  await step(ride, 'accept', driver);
  assert.deepEqual((await news()).filter((line) => line.startsWith('phone-of-rider')), []);
  await phone(rider, 'phone-of-rider');
});

test('Google may be busy, and a phone without Carp is forgotten', async () => {
  const ride = await bookAs(rider);
  await news();
  problems = [{ status: 503, errorCode: 'UNAVAILABLE' }, { status: 429 }];
  await step(ride, 'accept', driver);
  assert.deepEqual(await news(), ['phone-of-rider: Kashif Gill takes your ride']);
  problems = [{ status: 404, errorCode: 'UNREGISTERED' }];
  await step(ride, 'start', driver);
  assert.deepEqual(await news(), []);
  await step(ride, 'complete', driver);
  assert.deepEqual(await news(), []); // it is not asked again
  await phone(rider, 'phone-of-rider');
  problems = [{ status: 400 }, { status: 400 }];
  assert.equal((await step(await bookAs(rider), 'accept', driver)).status, 200); // rides work without notifications too
  await news();
});

test('bad IDs and strangers are refused, and the app gets no secret', async () => {
  assert.equal((await phone(rider, 'no spaces please')).status, 400);
  assert.equal((await call('PUT', '/me/phone', { pushId: 'phone-of-nobody' })).status, 401);
  const { body } = await call('GET', '/config');
  assert.deepEqual(body.firebase, { apiKey: 'public-key', appId: '1:1234:android:ab', projectId: 'carp-test', messagingSenderId: '1234' });
  assert.ok(!JSON.stringify(body).includes('PRIVATE KEY'));
});

test('wrong files are explained, and without files notifications are off', async () => {
  assert.equal(readFirebase(join(folder, 'nothing-here')), null);
  save('carp-key.json', keyFile({ project_id: 'another' }));
  assert.throws(() => readFirebase(folder), /different Firebase projects/);
  save('google-services.json', appFile('com.example.other'));
  assert.throws(() => readFirebase(folder), /belongs to another app/);
  save('google-services.json', { something: 'else' });
  assert.throws(() => readFirebase(folder), /google-services.json is missing/);
  save('google-services.json', appFile());
  save('carp-key.json', {});
  assert.throws(() => readFirebase(folder), /service account key is missing/);
  await startPush(folder, url);
  assert.equal(pushState(), 'failed');
  await startPush(join(folder, 'nothing-here'), url);
  assert.equal(pushState(), 'off');
  assert.equal((await call('GET', '/config')).body.firebase, null);
});
