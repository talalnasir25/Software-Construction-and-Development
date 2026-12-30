// Booking by chat: what the backend does when the AI is right, and above all when it is wrong.

import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { addDays, books, fake, fills, islamabadClock, newChat, says, tomorrow, useProvider, uses } from './chat.ts';
import { call, newDriver, query, signUp, useBackend } from './helpers.ts';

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

test('the words "your ride is booked" never come from the AI', async () => {
  for (const lie of ['Your ride is booked!', 'Done. I have booked your ride for 8 AM.', 'Aap ki ride book ho gayi hai.', 'Great, it is confirmed. See you then.', 'kal subah 8 baje ke liye booking kar di gayi hai.', 'Theek hai, main booking kar raha hoon.', 'OK, I am booking your ride now.']) {
    const chat = await newChat();
    useProvider(fake(says(lie)));
    assert.match((await chat.say('G-11 to COMSATS tomorrow 8 am')).text, /Nothing is booked yet|koi ride book nahi/);
    assert.equal((await chat.rides()).length, 0);
  }
  const chat = await newChat();
  useProvider(fake(says('Your ride has been cancelled.')));
  assert.match((await chat.say('leave it')).text, /Nothing was cancelled/);
  useProvider(fake(says('Your ride is updated to 9 AM.')));
  assert.match((await chat.say('make it 9 am')).text, /Nothing is booked yet/, 'this rider has no ride to change');
  // harmless sentences stay as they are
  for (const fine of ['What time should I book it for?', 'It is not booked yet. Which place?', 'I can only help with rides.', 'Aap ko kahan jana hai?', 'Please tell me the pickup, so I can book your ride.', 'Main sirf ride book karne mein madad kar sakta hoon.']) {
    useProvider(fake(says(fine)));
    assert.equal((await chat.say('hello')).text, fine);
  }
});

test('an AI that only talks about a complete request has to fill in a form', async () => {
  for (const talk of ['Aap ki ride book ho gayi hai.', 'Kya main booking kar doon?', '']) {
    const chat = await newChat();
    const ai = fake(says(talk), fills('book this ride'));
    useProvider(ai);
    assert.match((await chat.say('kal subah 8 baje g11 se comsats jana hai')).text, /^Aap ki ride book ho gayi: G-11 Markaz se COMSATS University/, talk);
    assert.deepEqual(ai.requests.map((request) => request.form?.name), [undefined, 'ride_form']);
    assert.equal((await chat.rides()).length, 1);
  }
  // the form is checked like any other booking: 8 PM is not what the rider said
  const chat = await newChat();
  useProvider(fake(says('Shall I book it?'), fills('book this ride', { time: '20:00' })));
  assert.match((await chat.say('G-11 to COMSATS tomorrow 8 am')).text, /Nothing is booked/);
  assert.equal((await chat.rides()).length, 0);
});

test('the form does not book what the rider does not want', async () => {
  const chat = await newChat();
  const ai = fake(says('I can only help with rides. Do you need one?'), fills('something else'));
  useProvider(ai);
  assert.equal((await chat.say('is there traffic from G-11 to COMSATS at 8 am?')).text, 'I can only help with rides. Do you need one?');
  assert.equal(ai.requests.length, 2);

  // a question about the price never gets the form
  for (const text of ['how much is G-11 to COMSATS tomorrow 8 am?', 'kal subah 8 baje g11 se comsats ka kitna kiraya hai']) {
    const other = await newChat();
    const greedy = fake(says('Shall I book it?'), fills('book this ride'));
    useProvider(greedy);
    assert.equal((await other.say(text)).text, 'Shall I book it?');
    assert.equal(greedy.requests.length, 1, text);
    assert.equal((await other.rides()).length, 0, text);
  }
  assert.equal((await chat.rides()).length, 0);
});

test('instead of a needless question the rider gets the right one', async () => {
  const cases: [string, object, RegExp][] = [
    ['G-11 to COMSATS tomorrow', {}, /^What time should the driver pick you up\?$/],
    ['to COMSATS tomorrow 8 am', {}, /^Where should the driver pick you up\?$/],
    ['tonight at 10 pm from F-8 to Lahore', { pickup: 'F-8', dropoff: 'Lahore' }, /^I don't know Lahore/],
  ];
  for (const [text, changes, expected] of cases) {
    const chat = await newChat();
    const ai = fake(says('Do you want a car or a bike?'), fills('book this ride', changes), says("I don't know Lahore. Is there a place nearby?"));
    useProvider(ai);
    assert.match((await chat.say(text)).text, expected, text);
    assert.equal(ai.requests[1]!.form?.name, 'ride_form');
    assert.equal((await chat.rides()).length, 0, text);
  }
});

test('after a false "booked" for an incomplete request the AI gets one more try', async () => {
  const chat = await newChat();
  const ai = fake(says('Your ride is booked!'), says('Where should the driver pick you up?'));
  useProvider(ai);
  assert.equal((await chat.say('to COMSATS tomorrow 8 am')).text, 'Where should the driver pick you up?');
  const texts = ai.requests.map((request) => request.messages.at(-1) as { text: string });
  assert.doesNotMatch(texts[0]!.text, /thrown away/);
  assert.match(texts[1]!.text, /thrown away/);
});

test('prices never come from the AI', async () => {
  const chat = await newChat();
  // it calls the tool: the backend writes the answer
  useProvider(fake(uses('estimate_fare', { pickup: 'g11', dropoff: 'comsats' }), says('It costs Rs 5.')));
  const right = (await chat.say('how much is G-11 to COMSATS?')).text;
  assert.match(right, /^G-11 Markaz to COMSATS University is [\d.]+ km\. A car costs about Rs 1,100, a bike about Rs \d+\.$/);

  // it makes up a price: it has to use the tool
  for (const lie of ['G-11 se airport ka kiraya 1200 rupaye hai.', 'Rs. 1,200 lagenge.', 'It is 1200 PKR.', 'Taqreeban 1,200/-']) {
    const ai = fake(says(lie), uses('estimate_fare', { pickup: 'g11', dropoff: 'airport' }));
    useProvider(ai);
    const { text } = await (await newChat()).say('G-11 se airport ka kiraya kitna hai?');
    assert.match(text, /^G-11 Markaz se Islamabad International Airport .+ Car taqreeban Rs 1,495/, lie);
    assert.equal(ai.requests[1]!.form?.name, 'estimate_fare');
  }
  // a price that was already said may be repeated
  useProvider(fake(says('As I said, about Rs 1,100.')));
  assert.equal((await chat.say('so what was it again?')).text, 'As I said, about Rs 1,100.');
  assert.equal((await chat.rides()).length, 0);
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

test('a place or a time that the rider never said is not booked', async () => {
  const cases: [string, object, RegExp][] = [
    ['I need a ride to COMSATS tomorrow 8 am', {}, /pick you up/],
    ['ride from G-11 tomorrow 8 am', {}, /want to go/],
    ['ride from G-11 to COMSATS tomorrow', {}, /What time/],
    ['ride from home to COMSATS tomorrow 8 am', { pickup: 'home' }, /Nothing is booked/],
    ['G-11 to COMSATS tomorrow 8 am', { time: '18:00' }, /Nothing is booked/],
    ['G-11 to COMSATS tomorrow or on 24 march 8 am', { date: addDays(tomorrow(), 1) }, /Nothing is booked/],
  ];
  for (const [text, changes, expected] of cases) {
    const chat = await newChat();
    useProvider(fake(books(changes)));
    assert.match((await chat.say(text)).text, expected, text);
    assert.equal((await chat.rides()).length, 0, text);
  }
});

test('if the AI gets the calendar wrong, the day that the rider said counts', async () => {
  const chat = await newChat();
  useProvider(fake(books({ date: addDays(tomorrow(), 1) })));
  const { ride } = await chat.say('G-11 to COMSATS tomorrow 8 am');
  assert.equal(ride.pickupAt, new Date(`${tomorrow()}T08:00:00+05:00`).toISOString());
});

test('the AI may correct itself after a hint', async () => {
  const chat = await newChat();
  const ai = fake(books({ time: '20:00' }), books());
  useProvider(ai);
  assert.match((await chat.say('G-11 to COMSATS tomorrow 8 am')).text, /booked: .+ at 8:00 AM/);
  const last = ai.requests[1]!.messages.at(-1)!;
  assert.ok(last.role === 'tool' && /WRONG_TIME/.test(last.result));
  const calls = await query<any>(
    `SELECT t.tool, t.succeeded, t.model FROM ai_tool_calls t JOIN ai_messages m ON m.id = t.message_id
     JOIN ai_conversations c ON c.id = m.conversation_id WHERE c.rider_id = $1 ORDER BY t.id`,
    [chat.rider.id],
  );
  assert.deepEqual(calls, [
    { tool: 'create_booking', succeeded: false, model: 'fake' },
    { tool: 'create_booking', succeeded: true, model: 'fake' },
  ]);
});

test('an AI that never stops, or asks for strange tools, does no harm', async () => {
  const strange = [uses('search_location', { text: 'g11' }), uses('show_all_users'), uses('create_booking', { pickup: 5 }), uses('change_booking', { time: 'x' }), uses('create_booking', null)];
  for (const step of strange) {
    const chat = await newChat();
    const ai = fake(step);
    useProvider(ai);
    assert.match((await chat.say('G-11 to COMSATS tomorrow 8 am')).text, /Nothing is booked yet/);
    assert.ok(ai.requests.length <= 8, `${ai.requests.length} rounds`);
    assert.equal((await chat.rides()).length, 0);
  }
});

test('the backend rules also hold for the AI', async () => {
  const cases: [string, object, string][] = [
    ['G-11 to COMSATS tomorrow 8 am for 7 people', { passengers: 7 }, 'TOO_MANY_PASSENGERS'],
    ['G-11 to G-11 tomorrow 8 am', { dropoff: 'g11' }, 'SAME_PLACE'],
    ['Lahore to COMSATS tomorrow 8 am', { pickup: 'Lahore' }, 'PLACE_NOT_FOUND'],
    ['Bahria Town to COMSATS tomorrow 8 am', { pickup: 'Bahria Town' }, 'SEVERAL_PLACES'],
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

test('the same ride is not booked twice, and a repeated message counts once', async () => {
  const chat = await newChat();
  useProvider(fake(books()));
  const key = randomUUID();
  const first = await chat.send('G-11 to COMSATS tomorrow 8 am', key);
  const again = await chat.send('G-11 to COMSATS tomorrow 8 am', key); // the answer got lost on the way
  assert.deepEqual(again.body.messages.map((m: any) => m.id), first.body.messages.map((m: any) => m.id));

  const second = await chat.say('book G-11 to COMSATS tomorrow 8 am');
  assert.match(second.text, /^You already booked this ride/);
  assert.equal(second.ride.id, first.body.messages[1].ride.id);
  assert.equal((await chat.rides()).length, 1);
});

test('the same message sent twice at the same moment makes one ride, another one has to wait', async () => {
  const chat = await newChat();
  const slow = fake(async () => {
    await new Promise((resolve) => setTimeout(resolve, 300));
    return books();
  });
  useProvider(slow);
  const key = randomUUID();
  const twins = Promise.all([chat.send('G-11 to COMSATS tomorrow 8 am', key), chat.send('G-11 to COMSATS tomorrow 8 am', key)]);
  await new Promise((resolve) => setTimeout(resolve, 120));
  const other = await chat.send('G-11 to COMSATS tomorrow 9 am');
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
  await chat.say('G-11 to COMSATS tomorrow 8 am');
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
