// What happens when something breaks: the backend is killed in the middle of its work, or the
// database is gone for a while. Nothing may get lost, nothing may be there twice.

import assert from 'node:assert/strict';
import { once } from 'node:events';
import { connect, createServer, type AddressInfo, type Server, type Socket } from 'node:net';
import { after, test } from 'node:test';
import { newRider, onlineDriver, pool, query, signUp, trip, useBackend, type Person } from './helpers.ts';
import { startBackend, type RealBackend } from './real-backend.ts';

useBackend();

const running: RealBackend[] = [];
after(() => Promise.all(running.map((backend) => backend.kill())));
async function start(settings?: Record<string, string>): Promise<RealBackend> {
  const backend = await startBackend(/search_path=(\w+)/.exec(pool.options.options!)![1]!, settings);
  running.push(backend);
  return backend;
}

/** The status of the answer, or 0 if there was none. */
const post = (backend: RealBackend, path: string, person: Person, body: object): Promise<number> =>
  fetch(backend.address + path, { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${person.token}` }, body: JSON.stringify(body) })
    .then(async (answer) => (await answer.text(), answer.status))
    .catch(() => 0);

test('a crash in the middle of bookings loses no confirmed ride and makes none twice', async () => {
  const riders = await Promise.all(Array.from({ length: 6 }, () => signUp(newRider())));
  const wishes = Array.from({ length: 60 }, (_, index) => ({ rider: riders[index % riders.length]!, body: trip() }));
  const savedRides = () =>
    query<{ key: string; events: number }>(
      `SELECT request_key AS key, (SELECT count(*) FROM ride_events WHERE ride_id = rides.id AND to_status = 'requested') AS events FROM rides`,
    );

  const first = await start();
  let confirmed = 0;
  const answers = await Promise.all(
    wishes.map(async ({ rider, body }) => {
      const status = await post(first, '/rides', rider, body);
      if (status === 201 && ++confirmed === 15) await first.kill();
      return { key: body.requestKey, status };
    }),
  );
  const ok = answers.filter(({ status }) => status === 201);
  const unknown = answers.filter(({ status }) => status === 0);
  assert.ok(ok.length >= 15 && unknown.length > 0 && ok.length + unknown.length === wishes.length, `${ok.length} confirmed, ${unknown.length} without an answer`);

  const keys = (await savedRides()).map((ride) => ride.key);
  for (const { key } of ok) assert.equal(keys.filter((other) => other === key).length, 1, 'a confirmed ride is in the database');

  // The phones do not know what happened to the rest, so they all send their wish again.
  const second = await start();
  const again = await Promise.all(wishes.map(({ rider, body }) => post(second, '/rides', rider, body)));
  assert.ok(again.every((status) => status === 200 || status === 201), again.join(' '));
  const rides = await savedRides();
  assert.equal(rides.length, wishes.length);
  assert.ok(rides.every((ride) => ride.events === 1), 'every ride has its history, none is half saved');
  await second.kill();
});

test('the backend stays alive without the database and goes on by itself when it is back', async () => {
  // The backend reaches the database through this door, so the test can close it without disturbing other tests.
  const open = new Set<Socket>();
  const { host, port } = { host: process.env.PGHOST ?? '127.0.0.1', port: Number(process.env.PGPORT ?? 5432) };
  const door = (): Server =>
    createServer((socket) => {
      const database = connect(port, host);
      for (const side of [socket, database]) side.on('error', () => undefined).on('close', () => (socket.destroy(), database.destroy(), open.delete(socket)));
      open.add(socket);
      socket.pipe(database).pipe(socket);
    });
  let server = door().listen(0, '127.0.0.1');
  await once(server, 'listening');
  const doorPort = (server.address() as AddressInfo).port;

  const rider = await signUp(newRider());
  const driver = await onlineDriver();
  const backend = await start({ PGHOST: '127.0.0.1', PGPORT: `${doorPort}` });
  const get = async (path: string, person?: Person) => {
    const answer = await fetch(backend.address + path, { headers: person ? { Authorization: `Bearer ${person.token}` } : {} });
    return { status: answer.status, body: (await answer.json()) as any };
  };
  assert.equal(await post(backend, '/rides', rider, trip()), 201);

  for (let round = 1; round <= 3; round++) {
    server.close();
    for (const socket of open) socket.destroy();
    for (const [path, person] of [['/health', undefined], ['/rides?list=upcoming', rider], ['/driver/requests', driver]] as const) {
      const { status, body } = await get(path, person);
      assert.equal(status, 503, `${path}: ${JSON.stringify(body)}`);
      assert.deepEqual(body, { error: { code: 'DATABASE_DOWN', message: 'The database is not running.' } });
    }
    assert.ok(backend.isRunning());

    server = door().listen(doorPort, '127.0.0.1');
    await once(server, 'listening');
    assert.equal((await get('/health')).status, 200, `round ${round}: back at once`);
    assert.equal(await post(backend, '/rides', rider, trip()), 201);
    assert.equal((await get('/rides?list=upcoming', rider)).body.rides.length, round + 1, 'the rides from before are still there');
  }

  await backend.kill();
  server.close();
  for (const socket of open) socket.destroy();
});
