// How fast does the backend answer when many phones use it at the same moment?
//
//   npm run test:load            takes about two minutes
//
// Starts a backend of its own, with its own tables in the database "carp_test", so no real ride is
// touched. The tables hold as many rides as Carp would have after a long time. Every pretend phone
// asks for the same things as the app, and as often. The result also goes to docs/load-test.md.
// Passed means: no failed request, and with 200 phones 95% of the answers come within 200 ms.

process.env.PGDATABASE = 'carp_test';

import { execFileSync } from 'node:child_process';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { writeFileSync } from 'node:fs';
import { cpus, totalmem } from 'node:os';
import { join } from 'node:path';
import { startBackend, type RealBackend } from '../real-backend.ts';

const { backendDir } = await import('../../src/config.ts');
const { hashPassword } = await import('../../src/auth/passwords.ts');
const { pool, query } = await import('../../src/db.ts');
const { loadPlaces } = await import('../../src/locations/load-places.ts');
const { migrate } = await import('../../src/migrate.ts');

const riders = 3000;
const drivers = 300;
const pastRides = 50_000;
const phoneCounts = [50, 200, 500];
const secondsPerStep = 20;

interface Phone {
  token: string;
  id: number;
  address: string; // the backend limits the requests of every address
}
interface Job {
  name: string;
  every: number; // seconds, like in the app
  ask: (phone: Phone) => Promise<Response>;
}
type Times = Map<string, { times: number[]; failed: number }>;

let backend: RealBackend;
function send(method: string, path: string, phone: Phone, body?: object): Promise<Response> {
  return fetch(backend.address + path, {
    method,
    headers: { Authorization: `Bearer ${phone.token}`, 'X-Forwarded-For': phone.address, ...(body ? { 'Content-Type': 'application/json' } : {}) },
    body: body && JSON.stringify(body),
  });
}

// -------------------------------------------------------------- The data

/** Random people, rides, ratings and offers. SQL makes them, because that takes seconds and not minutes. */
async function fill(): Promise<void> {
  const password = await hashPassword('load-test');
  await query(
    `INSERT INTO users (full_name, email, phone, password_hash, role)
     SELECT 'Load Rider ' || n, 'load-rider-' || n || '@example.com', '0300-0000001', $1, 'rider' FROM generate_series(1, $2::int) n
     UNION ALL
     SELECT 'Load Driver ' || n, 'load-driver-' || n || '@example.com', '0300-0000002', $1, 'driver' FROM generate_series(1, $3::int) n`,
    [password, riders, drivers],
  );
  await query(`INSERT INTO driver_profiles (user_id, is_online) SELECT id, true FROM users WHERE role = 'driver'`);
  await query(
    `INSERT INTO vehicles (driver_id, type, model, color, plate, seats)
     SELECT id, CASE WHEN id % 3 = 0 THEN 'bike' ELSE 'car' END, 'Suzuki Alto', 'White', 'LT-' || id, CASE WHEN id % 3 = 0 THEN 1 ELSE 4 END FROM users WHERE role = 'driver'`,
  );
  const person = (role: string, count: number) => `(SELECT min(id) FROM users WHERE role = '${role}') + floor(random() * ${count})::int`;
  const place = `(SELECT min(id) FROM locations) + floor(random() * (SELECT max(id) - min(id) + 1 FROM locations))::int`;
  await query(
    `INSERT INTO rides (rider_id, driver_id, vehicle_id, pickup_id, dropoff_id, pickup_at, passengers, vehicle_type, distance_km, estimated_fare, final_fare, commission, status, booked_by, request_key)
     SELECT r.rider, r.driver, v.id, r.pickup, r.dropoff, r.at, 1, v.type, 12.5, 775,
            CASE WHEN r.done THEN 775 END, CASE WHEN r.done THEN 78 END, CASE WHEN r.done THEN 'completed' ELSE 'cancelled' END, 'form', 'load-' || r.n
     FROM (SELECT n, ${person('rider', riders)} AS rider, ${person('driver', drivers)} AS driver, ${place} AS pickup, ${place} AS dropoff,
                  date_trunc('minute', now()) - n * interval '15 minutes' AS at, random() < 0.85 AS done
           FROM generate_series(1, $1::int) n) r
     JOIN vehicles v ON v.driver_id = r.driver JOIN locations a ON a.id = r.pickup JOIN locations b ON b.id = r.dropoff
     WHERE r.pickup <> r.dropoff`,
    [pastRides],
  );
  await query(
    `INSERT INTO ride_events (ride_id, from_status, to_status)
     SELECT id, from_status, to_status FROM rides, (VALUES (NULL, 'requested'), ('requested', 'accepted'), ('accepted', 'started'), ('started', 'completed')) step (from_status, to_status)
     WHERE status = 'completed'`,
  );
  await query(`INSERT INTO ratings (ride_id, rated_by, rated_user, stars) SELECT id, rider_id, driver_id, 3 + floor(random() * 3)::int FROM rides WHERE status = 'completed'`);
  await query(
    `INSERT INTO offers (driver_id, pickup_id, dropoff_id, pickup_at)
     SELECT o.driver, o.pickup, o.dropoff, o.at
     FROM (SELECT ${person('driver', drivers)} AS driver, ${place} AS pickup, ${place} AS dropoff, date_trunc('minute', now()) + n * interval '10 minutes' + interval '1 hour' AS at FROM generate_series(1, 300) n) o
     JOIN locations a ON a.id = o.pickup JOIN locations b ON b.id = o.dropoff WHERE o.pickup <> o.dropoff`,
  );
  await query('ANALYZE');
}

/** Logged-in phones of this role. Every one is another person with another address. */
async function phonesOf(role: string, count: number): Promise<Phone[]> {
  const people = await query<{ id: number }>('SELECT id FROM users WHERE role = $1 ORDER BY id LIMIT $2', [role, count]);
  const phones = people.map(({ id }) => ({ id, token: randomBytes(32).toString('base64url'), address: `10.1.${id >> 8}.${id & 255}` }));
  for (const { id, token } of phones) {
    await query(`INSERT INTO sessions (user_id, token_hash, expires_at) VALUES ($1, $2, now() + interval '1 day')`, [id, createHash('sha256').update(token).digest('hex')]);
  }
  return phones;
}

// ------------------------------------------------- What the phones ask for

const places = { ids: [] as number[] };
const pick = <Item>(list: Item[]): Item => list[Math.floor(Math.random() * list.length)]!;
function twoPlaces() {
  const pickupId = pick(places.ids);
  return { pickupId, dropoffId: pick(places.ids.filter((id) => id !== pickupId)) };
}

const ownRides = new Map<number, number>(); // the newest ride of every phone
let hour = 2;
async function book(phone: Phone): Promise<Response> {
  hour += 1;
  const pickupAt = new Date(Date.now() + 3_600_000 + (hour % 600) * 3_600_000 + phone.id * 60_000);
  const answer = await send('POST', '/rides', phone, { ...twoPlaces(), pickupAt: pickupAt.toISOString(), passengers: 1, vehicleType: 'car', requestKey: randomUUID() });
  if (answer.status !== 201) return answer;
  const { ride } = (await answer.clone().json()) as { ride: { id: number } };
  const before = ownRides.get(phone.id);
  ownRides.set(phone.id, ride.id);
  if (before) await send('POST', `/rides/${before}/cancel`, phone, {}).then((other) => other.text()); // so the list of open rides stays short
  return answer;
}

const riderJobs: Job[] = [
  { name: 'My rides', every: 10, ask: (phone) => send('GET', '/rides?list=upcoming', phone) },
  { name: 'One ride with the live map', every: 5, ask: (phone) => send('GET', ownRides.has(phone.id) ? `/rides/${ownRides.get(phone.id)}` : '/rides?list=past', phone) },
  { name: 'Ride history', every: 30, ask: (phone) => send('GET', '/rides?list=past', phone) },
  { name: 'Search for a place', every: 15, ask: (phone) => send('GET', `/locations?search=${pick(['g11', 'comsts', 'askari', 'bahria phase 4', 'f-10'])}`, phone) },
  { name: 'Price', every: 20, ask: (phone) => send('POST', '/fares/estimate', phone, twoPlaces()) },
  { name: 'Rides nearby', every: 20, ask: (phone) => { const { pickupId, dropoffId } = twoPlaces(); return send('GET', `/offers?pickupId=${pickupId}&dropoffId=${dropoffId}`, phone); } },
  { name: 'Book a ride', every: 30, ask: book },
];
const driverJobs: Job[] = [
  { name: 'New requests', every: 5, ask: (phone) => send('GET', '/driver/requests', phone) },
  { name: 'Is a ride live?', every: 15, ask: (phone) => send('GET', '/driver/live', phone) },
  { name: "Driver's position", every: 5, ask: (phone) => send('PUT', '/driver/position', phone, { latitude: 33.6, longitude: 73.1 }) },
];

const jobsOf = new Map<Phone, Job[]>();

async function measure(job: Job, phone: Phone, times: Times): Promise<void> {
  const entry = times.get(job.name) ?? { times: [], failed: 0 };
  times.set(job.name, entry);
  const started = performance.now();
  try {
    const answer = await job.ask(phone);
    await answer.arrayBuffer();
    entry.times.push(performance.now() - started);
    if (!answer.ok) entry.failed += 1;
  } catch {
    entry.failed += 1;
  }
}

const pause = (seconds: number) => new Promise((resolve) => setTimeout(resolve, seconds * 1000));

/** Every phone does its jobs again and again, as often as the app. They do not all start at once. */
async function likeRealPhones(phones: Phone[], seconds: number): Promise<Times> {
  const times: Times = new Map();
  const end = performance.now() + seconds * 1000;
  await Promise.all(
    phones.flatMap((phone) =>
      jobsOf.get(phone)!.map(async (job) => {
        for (let wait = Math.random() * job.every; performance.now() + wait * 1000 < end; wait = job.every) {
          await pause(wait);
          await measure(job, phone, times);
        }
      }),
    ),
  );
  return times;
}

/** As many requests as possible: [workers] at the same time, without a break. */
async function asFastAsPossible(phones: Phone[], workers: number, seconds: number): Promise<Times> {
  const times: Times = new Map();
  const end = performance.now() + seconds * 1000;
  await Promise.all(
    Array.from({ length: workers }, async () => {
      while (performance.now() < end) {
        const phone = pick(phones);
        const address = `10.9.${Math.floor(Math.random() * 250)}.${Math.floor(Math.random() * 250)}`; // otherwise the limit per address stops this
        await measure(pick(jobsOf.get(phone)!), { ...phone, address }, times);
      }
    }),
  );
  return times;
}

// -------------------------------------------------------------- The result

const percentile = (times: number[], percent: number) => times[Math.min(times.length - 1, Math.floor((times.length * percent) / 100))] ?? 0;
const ms = (value: number) => (value < 10 ? value.toFixed(1) : `${Math.round(value)}`);
interface Summary {
  requests: number;
  failed: number;
  middle: number;
  p95: number;
  worst: number;
}
function sum(times: Times): Summary {
  const all = [...times.values()].flatMap((entry) => entry.times).sort((a, b) => a - b);
  const failed = [...times.values()].reduce((count, entry) => count + entry.failed, 0);
  return { requests: all.length, failed, middle: percentile(all, 50), p95: percentile(all, 95), worst: all.at(-1) ?? 0 };
}
function memoryMb(): number {
  const line = execFileSync('tasklist', ['/FI', `PID eq ${backend.processId}`, '/FO', 'CSV', '/NH'], { encoding: 'utf8' });
  return Math.round(Number(/"([\d.,]+) K"/.exec(line)?.[1]?.replace(/\D/g, '') ?? 0) / 1024);
}

const schema = `load_test_${Date.now()}`;
pool.options.options = `-c search_path=${schema}`;
await query(`CREATE SCHEMA ${schema}`);
const steps: { name: string; result: Summary; perSecond: number; memory: number }[] = [];
let details: Times = new Map();
let loginTimes: number[] = [];
try {
  await migrate();
  await loadPlaces();
  const started = performance.now();
  await fill();
  places.ids = (await query<{ id: number }>('SELECT id FROM locations')).map(({ id }) => id);
  const [size] = await query<{ rides: number }>('SELECT count(*) AS rides FROM rides');
  console.log(`${size!.rides} rides, ${riders} riders and ${drivers} drivers are in the database (${((performance.now() - started) / 1000).toFixed(0)} s).`);
  backend = await startBackend(schema);

  const most = Math.max(...phoneCounts);
  const [allRiders, allDrivers] = [await phonesOf('rider', Math.round(most * 0.6)), await phonesOf('driver', Math.round(most * 0.4))];
  for (const phone of allRiders) jobsOf.set(phone, riderJobs);
  for (const phone of allDrivers) jobsOf.set(phone, driverJobs);
  await likeRealPhones([...allRiders.slice(0, 20), ...allDrivers.slice(0, 20)], 3); // warm up, not counted

  const report = (name: string, times: Times, seconds: number) => {
    const result = sum(times);
    steps.push({ name, result, perSecond: Math.round(result.requests / seconds), memory: memoryMb() });
    console.log(`${name}: ${result.requests} requests, ${result.failed} failed, usually ${ms(result.middle)} ms, 95% within ${ms(result.p95)} ms, at most ${ms(result.worst)} ms, memory ${steps.at(-1)!.memory} MB`);
  };
  for (const count of phoneCounts) {
    const phones = [...allRiders.slice(0, Math.round(count * 0.6)), ...allDrivers.slice(0, Math.round(count * 0.4))];
    const times = await likeRealPhones(phones, secondsPerStep);
    if (count === 200) details = times;
    report(`${count} phones, as often as the app asks`, times, secondsPerStep);
  }
  report('50 requests at the same time, without a break', await asFastAsPossible([...allRiders, ...allDrivers], 50, 10), 10);

  // Logging in is slow on purpose, so that guessing passwords takes long.
  const logins = await Promise.all(
    Array.from({ length: 20 }, async (_, index) => {
      const begin = performance.now();
      const answer = await fetch(`${backend.address}/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'X-Forwarded-For': `10.8.0.${index}` },
        body: JSON.stringify({ email: `load-rider-${index + 1}@example.com`, password: 'load-test' }),
      });
      await answer.text();
      if (!answer.ok) throw new Error(`A login failed: ${answer.status}`);
      return performance.now() - begin;
    }),
  );
  loginTimes = logins.sort((a, b) => a - b);
  console.log(`20 logins at the same moment: the first after ${ms(loginTimes[0]!)} ms, the last after ${ms(loginTimes.at(-1)!)} ms`);
} finally {
  await backend!?.kill();
  await query(`DROP SCHEMA ${schema} CASCADE`);
  await pool.end();
}

const target = steps.find((step) => step.name.startsWith('200 '))!.result;
const failed = steps.reduce((count, step) => count + step.result.failed, 0);
const passed = failed === 0 && target.p95 <= 200;
const verdict = `${passed ? 'Passed' : 'Not passed'}: ${failed} failed requests, and with 200 phones 95% of the answers came within ${ms(target.p95)} ms (the goal is 200 ms).`;
console.log(`\n${verdict}`);
process.exitCode = passed ? 0 : 1;

const rows = [...details].sort(([a], [b]) => a.localeCompare(b)).map(([name, { times, failed: wrong }]) => {
  const sorted = times.sort((a, b) => a - b);
  return `| ${name} | ${sorted.length} | ${wrong} | ${ms(percentile(sorted, 50))} | ${ms(percentile(sorted, 95))} | ${ms(sorted.at(-1) ?? 0)} |`;
});
const text = [
  '# Load test of the backend',
  '',
  `Run on ${new Date().toISOString().slice(0, 10)} with \`npm run test:load\` in the folder \`backend\`, on the PC that runs Carp: ${cpus()[0]!.model.trim()}, ${Math.round(totalmem() / 1024 ** 3)} GB of memory.`,
  `The database held ${pastRides.toLocaleString('en-US')} past rides, ${riders.toLocaleString('en-US')} riders and ${drivers} drivers. Every pretend phone asked for the same things as the app, and as often. 60% were riders, 40% drivers. The AI was off: its speed is in [ai-test](ai-test/).`,
  '',
  `**${verdict}**`,
  '',
  '| Load | Requests per second | Failed | Usually (ms) | 95% within (ms) | At most (ms) | Memory of the backend (MB) |',
  '|---|---|---|---|---|---|---|',
  ...steps.map(({ name, result, perSecond, memory }) => `| ${name} | ${perSecond} | ${result.failed} | ${ms(result.middle)} | ${ms(result.p95)} | ${ms(result.worst)} | ${memory} |`),
  '',
  '## Every kind of request, with 200 phones',
  '',
  '| Request | Number | Failed | Usually (ms) | 95% within (ms) | At most (ms) |',
  '|---|---|---|---|---|---|',
  ...rows,
  '',
  `Logging in is slow on purpose, so that guessing passwords takes long. With 20 logins at the same moment, the first answer came after ${ms(loginTimes[0]!)} ms and the last after ${ms(loginTimes.at(-1)!)} ms.`,
  '',
];
writeFileSync(join(backendDir, '..', 'docs', 'load-test.md'), text.join('\n'));
