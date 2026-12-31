// Booking by chat: from the first message to the saved ride. agent-mistakes.test.ts has the tests with a wrong AI.

import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { addDays, books, fake, islamabadClock, newChat, says, tomorrow, useProvider } from './chat.ts';
import { call, newDriver, query, signUp, useBackend, type Answer } from './helpers.ts';

const { AiUnavailable } = await import('../src/ai/provider.ts');
const { clockText, languageOf } = await import('../src/ai/phrases.ts');

useBackend();

test('the example from the brief: asks AM or PM first, then books exactly that', async () => {
  const chat = await newChat();
  useProvider(fake(books())); // this AI guesses 8 AM both times
  const question = await chat.say('I need a ride from G-11 to COMSATS tomorrow at 8');
  assert.equal(question.text, '8:00 AM or 8:00 PM?');
  assert.deepEqual(question.choices, ['8:00 AM', '8:00 PM']);
  assert.equal((await chat.rides()).length, 0);

  const answer = await chat.say('8:00 AM');
  assert.match(answer.text, /^Your ride is booked: G-11 Markaz to COMSATS University, tomorrow \(.+\) at 8:00 AM, 1 passenger, car, about Rs /);
  assert.equal(answer.ride.status, 'requested');
  const [row] = await query<any>(
    `SELECT a.name AS pickup, b.name AS dropoff, r.pickup_at, r.passengers, r.vehicle_type, r.booked_by, r.status
     FROM rides r JOIN locations a ON a.id = r.pickup_id JOIN locations b ON b.id = r.dropoff_id WHERE r.rider_id = $1`,
    [chat.rider.id],
  );
  assert.deepEqual(row, {
    pickup: 'G-11 Markaz',
    dropoff: 'COMSATS University',
    pickup_at: new Date(`${tomorrow()}T08:00:00+05:00`),
    passengers: 1,
    vehicle_type: 'car',
    booked_by: 'ai',
    status: 'requested',
  });
});

test('Roman Urdu gets a Roman Urdu answer', async () => {
  const chat = await newChat();
  useProvider(fake(books({ time: '20:00' })));
  assert.equal((await chat.say('kal 8 baje g11 se comsats jana hai')).text, 'Subah 8:00 baje ya raat 8:00 baje?');
  assert.match((await chat.say('raat')).text, /^Aap ki ride book ho gayi: G-11 Markaz se COMSATS University, kal \(.+\) 8:00 PM, 1 passenger/);
});

test('the language of the answer follows the rider', () => {
  const cases: [string, string, string][] = [
    ['kal subah 8 baje g11 se comsats', '', 'urdu'],
    ['yaar meri ride cancel kar do', '', 'urdu'],
    ['cancel', 'kal subah 8 baje g11 se comsats jana hai cancel', 'urdu'],
    ['8:00 AM', 'I need a ride from G-11 8:00 AM', 'english'],
    ['take me from G-11 to COMSATS please', 'kal subah 8 baje g11 se comsats jana hai', 'english'],
    ['hello', '', 'english'],
    ['مجھے کل جانا ہے', '', 'urdu'],
  ];
  for (const [text, earlier, expected] of cases) assert.equal(languageOf(text, earlier), expected, text);
});

test('"now" means as soon as possible, and "yesterday" is not today', async () => {
  const chat = await newChat();
  const { date, time } = islamabadClock(new Date());
  useProvider(fake(books({ date, time }))); // this AI takes the time of this very minute
  const { ride } = await chat.say('need a ride now from g11 to comsats');
  const wait = (Date.parse(ride.pickupAt) - Date.now()) / 60_000;
  assert.ok(wait > 13 && wait <= 15, `${wait} minutes`);

  for (const day of [date, addDays(date, -1), tomorrow()]) {
    const other = await newChat();
    useProvider(fake(books({ date: day, time: '17:00' })));
    const question = await other.say('G-11 to COMSATS yesterday at 5 pm');
    assert.equal(question.text, 'Which day do you need the ride?');
    assert.equal((await other.rides()).length, 0);
  }
});

test('the backend rules also hold for the AI', async () => {
  const cases: [string, object, string][] = [
    ['G-11 to COMSATS tomorrow 8 am for 7 people', { passengers: 7 }, 'TOO_MANY_PASSENGERS'],
    ['G-11 to G-11 tomorrow 8 am', { dropoff: 'g11' }, 'SAME_PLACE'],
    ['Lahore to COMSATS tomorrow 8 am', { pickup: 'Lahore' }, 'PLACE_NOT_FOUND'],
  ];
  for (const [text, changes, code] of cases) {
    const chat = await newChat();
    const ai = fake(books(changes), says('Sorry, that does not work. Can you change it?'));
    useProvider(ai);
    await chat.say(text);
    const last = ai.requests[1]!.messages.at(-1)!;
    assert.ok(last.role === 'tool' && last.result.includes(code), `${text}: ${JSON.stringify(last)}`);
    assert.equal((await chat.rides()).length, 0, text);
  }
});

test('if a name fits several places, the rider picks one, and the AI is not asked again', async () => {
  const chat = await newChat();
  const ai = fake(books({ pickup: 'askari', dropoff: 'bahria town' }));
  useProvider(ai);
  const first = await chat.say('kal subah 8 baje askari se bahria town jana hai');
  assert.equal(first.text, '"askari" se aap ki muraad kaun si jagah hai?');
  assert.deepEqual(first.choices, Array.from({ length: 14 }, (_, i) => `Askari ${i + 1}`));
  const second = await chat.say('14 wali');
  assert.equal(second.text, '"bahria town" se aap ki muraad kaun si jagah hai?');
  assert.ok(second.choices.includes('Bahria Town Phase 8'));
  assert.equal((await chat.rides()).length, 0);
  assert.match((await chat.say('phase 8')).text, /^Aap ki ride book ho gayi: Askari 14 se Bahria Town Phase 8, kal \(.+\) 8:00 AM/);
  assert.equal(ai.requests.length, 1);
});

test('the same ride is not booked twice, and a repeated message counts once', async () => {
  const chat = await newChat();
  useProvider(fake(books()));
  const key = randomUUID();
  const first = await chat.send('post a ride G-11 to COMSATS tomorrow 8 am', key);
  const again = await chat.send('post a ride G-11 to COMSATS tomorrow 8 am', key); // the answer got lost on the way
  assert.deepEqual(again.body.messages.map((m: any) => m.id), first.body.messages.map((m: any) => m.id));

  const second = await chat.say('book G-11 to COMSATS tomorrow 8 am');
  assert.match(second.text, /^You already booked this ride/);
  assert.equal(second.ride.id, first.body.messages[1].ride.id);
  assert.equal((await chat.rides()).length, 1);
});

test('the same message sent twice at the same moment makes one ride, another one has to wait', async () => {
  const chat = await newChat();
  let isAsked = () => {};
  let answerNow = () => {};
  const asked = new Promise<void>((resolve) => (isAsked = resolve));
  const allowed = new Promise<void>((resolve) => (answerNow = resolve));
  const slow = fake(async () => {
    isAsked();
    await allowed;
    return books();
  });
  useProvider(slow);
  const key = randomUUID();
  const twins = Promise.all([1, 2].map(() => chat.send('post a ride G-11 to COMSATS tomorrow 8 am', key))) as Promise<[Answer, Answer]>;
  await asked;
  const other = await chat.send('G-11 to COMSATS tomorrow 9 am');
  answerNow();
  assert.equal(other.body.error?.code, 'BUSY');
  const [one, two] = await twins;
  assert.equal(one.status, 201, JSON.stringify(one.body));
  assert.deepEqual(one.body.messages.map((m: any) => m.id), two.body.messages.map((m: any) => m.id));
  assert.equal((await chat.rides()).length, 1);
  assert.equal(slow.requests.length, 1);
  const { body } = await call('GET', '/ai/messages', undefined, chat.rider.token);
  assert.equal(body.messages.length, 2, 'the refused message is not in the chat');
});

test('"yes" to a question with one button means that button', async (t) => {
  const { date, time } = islamabadClock(new Date(Date.now() - 20 * 60_000));
  if (date !== islamabadClock(new Date()).date) return t.skip('Right after midnight no time of today is over yet.');
  const [hour, minute] = time.split(':').map(Number) as [number, number];
  const request = `G-11 to COMSATS at ${clockText(hour, minute)}`;
  for (const yes of ['yes', 'ok please', 'haan kar do', 'ji']) {
    const chat = await newChat();
    useProvider(fake(books({ date: islamabadClock(new Date()).date, time })));
    const question = await chat.say(request);
    assert.match(question.text, /has already passed today\. Should I book it for tomorrow\?/);
    assert.equal(question.choices.length, 1);
    useProvider(fake(books({ time })));
    assert.match((await chat.say(yes)).text, /ride is booked|ride book ho gayi/, yes);
  }
  const chat = await newChat();
  useProvider(fake(books({ date: islamabadClock(new Date()).date, time })));
  await chat.say(request);
  useProvider(fake(books({ time })));
  assert.doesNotMatch((await chat.say('no, never mind')).text, /is booked/);
});

test('without the AI the chat says so, keeps no half message, and the form still books', async () => {
  const chat = await newChat();
  useProvider({
    name: 'broken',
    isReady: async () => false,
    ask: async () => {
      throw new AiUnavailable('switched off by the test');
    },
  });
  assert.deepEqual((await call('GET', '/ai/status', undefined, chat.rider.token)).body, { available: false });
  const { status, body } = await chat.send('G-11 to COMSATS tomorrow 8 am');
  assert.equal(status, 503);
  assert.equal(body.error.code, 'AI_UNAVAILABLE');
  assert.match(body.error.message, /booking form/);
  assert.deepEqual((await call('GET', '/ai/messages', undefined, chat.rider.token)).body, { available: false, messages: [] });

  const place = async (name: string) => (await call('GET', `/locations?search=${name}`, undefined, chat.rider.token)).body.places[0].id;
  const form = { pickupId: await place('G-11'), dropoffId: await place('COMSATS'), pickupAt: `${tomorrow()}T08:00:00+05:00`, passengers: 1, vehicleType: 'car', requestKey: randomUUID() };
  assert.equal((await call('POST', '/rides', form, chat.rider.token)).status, 201);
});

test('the AI gets no email, phone number, password or other chat', async () => {
  const chat = await newChat();
  const ai = fake(says('Where do you want to go?'));
  useProvider(ai);
  await chat.say('hello');
  const [user] = await query<any>('SELECT email, phone FROM users WHERE id = $1', [chat.rider.id]);
  const sent = JSON.stringify(ai.requests);
  assert.ok(sent.includes('hello') && !sent.includes(user.email) && !sent.includes(user.phone) && !/password/i.test(sent));
  assert.equal(ai.requests[0]!.messages.length, 1);
});

test('the chat is saved, and only its rider can read it', async () => {
  const chat = await newChat();
  useProvider(fake(books()));
  await chat.ask('post a ride G-11 to COMSATS tomorrow 8 am');
  const mine = await call('GET', '/ai/messages', undefined, chat.rider.token);
  assert.deepEqual(mine.body.messages.map((m: any) => m.sender), ['rider', 'assistant']);
  assert.equal(mine.body.messages[1].ride.pickup.name, 'G-11 Markaz');

  const other = await newChat();
  assert.deepEqual((await call('GET', '/ai/messages', undefined, other.rider.token)).body.messages, []);
  assert.equal((await call('GET', '/ai/messages')).status, 401);
  const driver = await signUp(newDriver());
  assert.equal((await call('POST', '/ai/messages', { text: 'hello', requestKey: randomUUID() }, driver.token)).status, 403);

  await call('DELETE', '/ai/messages', undefined, chat.rider.token);
  assert.deepEqual((await call('GET', '/ai/messages', undefined, chat.rider.token)).body.messages, []);
  assert.equal((await chat.rides()).length, 1, 'a new chat does not touch the rides');
});

test('empty, too long and too many messages are refused', async () => {
  const chat = await newChat();
  useProvider(fake(says('Where do you want to go?')));
  assert.equal((await chat.send('   ')).status, 400);
  assert.equal((await chat.send('x'.repeat(501))).status, 400);
  const statuses = [];
  for (let i = 0; i < 16; i++) statuses.push((await chat.send('hello')).status);
  assert.equal(statuses.at(-1), 429);
});
