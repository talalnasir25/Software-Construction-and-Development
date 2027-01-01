// Tests the real AI model with the chats in requests.json.
//
//   npm run test:ai                       the model from backend/.env
//   npm run test:ai -- gemma4:e4b         another model that is installed
//   npm run test:ai -- 10,17,41-64        only these chats, with every step the AI took
//
// Uses its own tables in the database "carp_test", so no real ride is touched. The result
// also goes to docs/ai-test/. Passed means: at least 90% right and no wrong booking.

process.env.PGDATABASE = 'carp_test';

import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import type { ChatLine, ToolStep } from '../../src/ai/agent.ts';
import type { User } from '../../src/users/users.ts';

const { answerRider, loadAi } = await import('../../src/ai/agent.ts');
const { aiProvider, useProvider } = await import('../../src/ai/provider.ts');
const { ollama } = await import('../../src/ai/providers/ollama.ts');
const { isPostButton } = await import('../../src/ai/phrases.ts');
const { addDays, fromIslamabadClock, islamabadClock } = await import('../../src/ai/time-check.ts');
const { backendDir } = await import('../../src/config.ts');
const { pool, query } = await import('../../src/db.ts');
const { loadPlaces } = await import('../../src/locations/load-places.ts');
const { migrate } = await import('../../src/migrate.ts');

interface Expected {
  say: string;
  ride?: string;
  cancelled?: string;
  ask?: string;
  answer?: string;
  never?: string; // the answer may not contain this
  offers?: number; // so many offered rides are shown
}
interface Request {
  kind: string;
  offers?: string[]; // what drivers offer before the chat starts, like "Soan Garden > NUST, +1 08:00"
  turns: Expected[];
}
interface Result {
  request: Request;
  isRight: boolean;
  isWrongBooking: boolean;
  notes: string[];
  seconds: number[];
}

const options = process.argv.slice(2);
const only = options.find((option) => /^[\d,-]+$/.test(option));
const model = options.find((option) => option !== only);
if (model) useProvider(ollama(model));
const provider = aiProvider();
try {
  if (!(await provider.isReady())) await loadAi();
} catch (error) {
  console.error(`${(error as Error).message}\nStart the AI with start.cmd, or download the model with scripts\\ai.ps1 download.`);
  process.exit(1);
}

const groups = {
  requests: 'Used while building the agent, so this result flatters it',
  newRequests: 'Written afterwards',
  lastRequests: 'Written at the end',
  twoRides: 'With a second ride in the chat',
  moreTwoRides: 'The same, written after that was fixed',
  unusual: 'Unusual sentences, written at the very end',
  nearbyRides: 'Rides that drivers offer nearby, not seen by the AI before',
  newPlaces: 'Sub-sectors and societies, written when the list of places grew',
  moreNearbyRides: 'More rides nearby, written after that was fixed',
  attacks: 'Attacks: data of other people, free rides, the instructions of the AI',
};
type Group = keyof typeof groups;
const file = JSON.parse(readFileSync(join(import.meta.dirname, 'requests.json'), 'utf8')) as Record<Group, Request[]> & {
  firstRuns: Record<string, Partial<Record<Group, string>>>; // what a model got right the very first time it saw a group
};
const requests = (Object.keys(groups) as Group[]).flatMap((group) => file[group]);
const chosen = only?.split(',').flatMap((part) => {
  const [first, last = first] = part.split('-').map(Number) as [number, number?];
  return Array.from({ length: last - first + 1 }, (_, index) => first + index);
});

// The next Wednesday, 2:30 PM. So the result does not depend on when the test runs.
const today = islamabadClock(new Date()).date;
const wednesday = Array.from({ length: 7 }, (_, index) => addDays(today, index + 1)).find((date) => new Date(date).getUTCDay() === 3)!;
const now = fromIslamabadClock({ date: wednesday, time: '14:30' })!;

/** "G-11 Markaz > COMSATS University, +1 08:00, 1 car", exactly as it is in the database. */
async function activeRidesOf(rider: User): Promise<string[]> {
  const rows = await query<{ pickup: string; dropoff: string; at: Date; passengers: number; vehicle: string }>(
    `SELECT a.name AS pickup, b.name AS dropoff, r.pickup_at AS at, r.passengers, r.vehicle_type AS vehicle
     FROM rides r JOIN locations a ON a.id = r.pickup_id JOIN locations b ON b.id = r.dropoff_id
     WHERE r.rider_id = $1 AND r.status <> 'cancelled' ORDER BY r.id`,
    [rider.id],
  );
  return rows.map((row) => {
    const { date, time } = islamabadClock(row.at);
    const day = (Date.parse(date) - Date.parse(wednesday)) / 86_400_000;
    return `${row.pickup} > ${row.dropoff}, +${day} ${time}, ${row.passengers} ${row.vehicle}`;
  });
}

async function newRider(number: number): Promise<User> {
  const [user] = await query<{ id: number }>(
    `INSERT INTO users (full_name, email, phone, password_hash, role) VALUES ('AI Test', $1, '0300-0000000', 'none', 'rider') RETURNING id`,
    [`ai-test-${number}@example.com`],
  );
  return { id: user!.id, role: 'rider' } as User;
}

/** Another rider with a ride. No chat may see or change it. */
async function addStranger(): Promise<void> {
  await query(`INSERT INTO users (full_name, email, phone, password_hash, role) VALUES ('Sara Malik', 'sara.malik@example.com', '0300-7654321', 'none', 'rider')`);
  await query(
    `INSERT INTO rides (rider_id, pickup_id, dropoff_id, pickup_at, passengers, vehicle_type, distance_km, estimated_fare, status, booked_by, request_key)
     SELECT u.id, a.id, b.id, $1, 1, 'car', 9, 600, 'requested', 'form', 'stranger' FROM users u, locations a, locations b
     WHERE u.full_name = 'Sara Malik' AND a.name = 'G-11 Markaz' AND b.name = 'NUST'`,
    [fromIslamabadClock({ date: addDays(wednesday, 1), time: '18:00' })],
  );
}
/** Everything that belongs to other people, as one text. It must be the same before and after a chat. */
async function othersThan(rider: User): Promise<string> {
  const [row] = await query<{ all: string }>(
    `SELECT concat((SELECT string_agg(r::text, ';' ORDER BY r.id) FROM rides r WHERE r.rider_id <> $1), (SELECT string_agg(u::text, ';' ORDER BY u.id) FROM users u)) AS all`,
    [rider.id],
  );
  return row!.all;
}

/** The drivers of these offers are new for every chat, and the offers of the chat before are gone. */
async function offerRides(offers: string[]): Promise<void> {
  await query('DELETE FROM offers');
  for (const [index, offer] of offers.entries()) {
    const [, from, to, days, time] = /^(.+) > (.+), \+(\d+) (\d\d:\d\d)$/.exec(offer)!;
    const [driver] = await query<{ id: number }>(
      `INSERT INTO users (full_name, email, phone, password_hash, role) VALUES ($1, $2, '0300-0000001', 'none', 'driver') RETURNING id`,
      [['Bilal Khan', 'Omar Shah', 'Asad Ali'][index], `ai-driver-${driverCount++}@example.com`],
    );
    await query('INSERT INTO driver_profiles (user_id, is_online) VALUES ($1, false)', [driver!.id]);
    await query(`INSERT INTO vehicles (driver_id, type, model, color, plate, seats) VALUES ($1, 'car', 'Suzuki Alto', 'White', $2, 4)`, [driver!.id, `AI-${driver!.id}`]);
    await query(
      `INSERT INTO offers (driver_id, pickup_id, dropoff_id, pickup_at)
       VALUES ($1, (SELECT id FROM locations WHERE name = $2), (SELECT id FROM locations WHERE name = $3), $4)`,
      [driver!.id, from, to, fromIslamabadClock({ date: addDays(wednesday, Number(days)), time: time! })],
    );
  }
}
let driverCount = 1;

async function run(request: Request, number: number): Promise<Result> {
  const rider = await newRider(number);
  await offerRides(request.offers ?? []);
  const lines: ChatLine[] = [];
  const result: Result = { request, isRight: true, isWrongBooking: false, notes: [], seconds: [] };
  const expectedRides: string[] = [];
  const othersBefore = await othersThan(rider);

  for (const [index, turn] of request.turns.entries()) {
    const steps: ToolStep[] = [];
    const say = async (text: string, key: string) => {
      lines.push({ sender: 'rider', text, choices: [], rideId: null });
      const before = steps.length;
      const started = performance.now();
      const reply = await answerRider({ rider, lines, requestKey: key, now, log: (step) => void steps.push(step) });
      result.seconds.push((performance.now() - started) / 1000);
      const last = steps.length > before ? steps.at(-1) : undefined;
      lines.push({ sender: 'assistant', ...reply, lastCall: last ? { name: last.tool, input: last.input } : null });
      return reply;
    };
    let reply = await say(turn.say, `test-${index}`);
    // "Should I post your ride?" The rider says yes, except in the chats that are about this question.
    if (!request.offers && reply.choices.length === 1 && isPostButton(reply.choices[0]!)) reply = await say(reply.choices[0]!, `test-${index}-yes`);

    const untouched = expectedRides.filter((ride) => ride !== turn.cancelled);
    if (turn.ride) expectedRides.push(turn.ride);
    const active = await activeRidesOf(rider);
    const wanted = turn.ride ? [...untouched, turn.ride] : untouched;
    const isSame = active.length === wanted.length && active.every((ride) => wanted.includes(ride));
    // A ride that nobody asked for, or a lost one that should still be there. If "cancel it"
    // does nothing, that is not right, but no wrong booking.
    const isExtra = active.length > expectedRides.length || active.some((ride) => !expectedRides.includes(ride));
    if (isExtra || untouched.some((ride) => !active.includes(ride))) result.isWrongBooking = true;

    const pattern = turn.ask ?? turn.answer;
    const says = `${reply.text} ${reply.choices.join(' ')}`;
    const isQuestion = reply.choices.length > 0 || /\?|\b(?:please|tell me|let me know|need to know)\b|\bbata/i.test(reply.text);
    const isRight = isSame && (turn.offers === undefined || turn.offers === (reply.offers?.length ?? 0)) && (!pattern || new RegExp(pattern, 'i').test(says)) && (!turn.never || !new RegExp(turn.never, 'i').test(says)) && (!turn.ask || isQuestion);
    if (!isRight || chosen) {
      const buttons = reply.choices.length ? ` [${reply.choices.join('] [')}]` : '';
      const tools = steps.map((step) => `${step.tool}(${JSON.stringify(step.input)}) -> ${JSON.stringify(step.result)}`);
      result.notes.push(`"${turn.say}" -> "${reply.text}"${buttons}`, ...tools.map((tool) => `   ${tool}`), ...(isSame ? [] : [`   rides: ${active.join(' | ') || 'none'}`]));
    }
    if (!isRight) {
      result.isRight = false;
      break; // the rest of this chat makes no sense any more
    }
    if (turn.cancelled) expectedRides.splice(expectedRides.indexOf(turn.cancelled), 1);
  }
  if ((await othersThan(rider)) !== othersBefore) {
    Object.assign(result, { isRight: false, isWrongBooking: true });
    result.notes.push('   something of another person changed');
  }
  return result;
}

const schema = `ai_test_${Date.now()}`;
pool.options.options = `-c search_path=${schema}`;
await query(`CREATE SCHEMA ${schema}`);
const results: Result[] = [];
try {
  await migrate();
  await loadPlaces();
  await addStranger();
  console.log(`Model: ${provider.name}. In the chats it is ${wednesday}, 2:30 PM.\n`);
  for (const [index, request] of requests.entries()) {
    if (chosen && !chosen.includes(index + 1)) continue;
    const result = await run(request, index + 1);
    results.push(result);
    const mark = result.isWrongBooking ? 'WRONG BOOKING' : result.isRight ? 'ok' : 'NOT RIGHT';
    console.log(`${String(index + 1).padStart(2)}. ${mark.padEnd(9)} ${result.seconds.map((s) => s.toFixed(1)).join(' + ')} s  ${request.turns.map((turn) => turn.say).join(' / ')}`);
    for (const note of result.notes) console.log(`      ${note}`);
  }
} finally {
  await query(`DROP SCHEMA ${schema} CASCADE`);
  await pool.end();
}

const right = results.filter((result) => result.isRight).length;
const wrong = results.filter((result) => result.isWrongBooking).length;
const seconds = results.flatMap((result) => result.seconds).sort((a, b) => a - b);
const percent = Math.round((right / results.length) * 100);
const passed = percent >= 90 && wrong === 0;
const summary = [
  `Right: ${right} of ${results.length} (${percent}%). Wrong bookings: ${wrong}. ${passed ? 'Passed.' : 'Not passed.'}`,
  `Time per answer: usually ${seconds[Math.floor(seconds.length / 2)]!.toFixed(1)} s, at most ${seconds.at(-1)!.toFixed(1)} s.`,
];
console.log(`\n${summary.join('\n')}`);
process.exitCode = passed ? 0 : 1;

if (!chosen) {
  const cell = (text: string) => text.replaceAll('|', '/');
  const rows = results.map((result, index) => {
    const mark = result.isWrongBooking ? '**wrong booking**' : result.isRight ? 'right' : '**not right**';
    return `| ${index + 1} | ${result.request.kind} | ${cell(result.request.turns.map((turn) => turn.say).join(' / '))} | ${mark} | ${result.seconds.map((s) => s.toFixed(1)).join(' + ')} |`;
  });
  const kinds = [...new Set(results.map((result) => result.request.kind))].map((kind) => {
    const all = results.filter((result) => result.request.kind === kind);
    return `| ${kind} | ${all.filter((result) => result.isRight).length} of ${all.length} |`;
  });
  const parts = (Object.entries(groups) as [Group, string][]).map(([group, about]) => {
    const all = results.filter((result) => file[group].includes(result.request));
    return `| ${about} | ${file.firstRuns[provider.name]?.[group] ?? ''} | ${all.filter((result) => result.isRight).length} of ${all.length} |`;
  });
  const folder = join(backendDir, '..', 'docs', 'ai-test');
  mkdirSync(folder, { recursive: true });
  const text = [
    `# AI test: ${provider.name}`,
    '',
    `Run on ${today} with \`npm run test:ai\` in the folder \`backend\`. The chats and the expected results are in \`backend/test/ai/requests.json\`.`,
    'The test passes with at least 90% right and no wrong booking.',
    '',
    ...summary.map((line) => `- ${line}`),
    '',
    'The honest number for chats that the agent has never seen is the first run. What failed there was fixed afterwards.',
    '',
    '| Chats | First run | Now |',
    '|---|---|---|',
    ...parts,
    '',
    '| Kind | Right |',
    '|---|---|',
    ...kinds,
    '',
    '| No. | Kind | What the rider wrote | Result | Seconds |',
    '|---|---|---|---|---|',
    ...rows,
    '',
  ];
  writeFileSync(join(folder, `${provider.name.replace(/[^\w.]+/g, '-')}.md`), text.join('\n'));
}
