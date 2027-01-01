// Booking by chat with an AI that is wrong: it lies, guesses, only talks, or never stops.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { addDays, books, fake, fills, newChat, says, tomorrow, useProvider, uses } from './chat.ts';
import { query, useBackend } from './helpers.ts';

useBackend();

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

  // a question about the price only gets the form for the price
  for (const text of ['how much is G-11 to COMSATS tomorrow 8 am?', 'kal subah 8 baje g11 se comsats ka kitna kiraya hai']) {
    const other = await newChat();
    const greedy = fake(says('Shall I book it?'), fills('book this ride'));
    useProvider(greedy);
    assert.equal((await other.say(text)).text, 'Shall I book it?');
    assert.deepEqual(greedy.requests.map((request) => request.form?.name), [undefined, 'estimate_fare'], text);
    assert.equal((await other.rides()).length, 0, text);
  }
  assert.equal((await chat.rides()).length, 0);
});

test('an AI that talks nonsense, or repeats the question, has to act', async () => {
  const chat = await newChat();
  useProvider(fake(says('Kal itni der tak ka ride nahi hai.'), fills('book this ride')));
  assert.match((await chat.say('kal subah 8 baje g11 se comsats jana hai')).text, /^Aap ki ride book ho gayi/);
  useProvider(fake(says('G-11 se COMSATS ka fare kitna hai?'), uses('estimate_fare', { pickup: 'g11', dropoff: 'comsats' })));
  assert.match((await chat.say('kitne paise lagenge g11 se comsats?')).text, /Car taqreeban Rs 1,100/);
  useProvider(fake(says('Aap ka driver kaun hai?')));
  assert.match((await chat.say('mera driver kaun hai?')).text, /abhi driver nahi mila$/);
});

test('after "Which Askari?" the rider gets the price, not a question for the time', async () => {
  const chat = await newChat();
  useProvider(fake(uses('estimate_fare', { pickup: 'askari', dropoff: 'g11' })));
  assert.ok((await chat.say('how much is it from askari to g11?')).choices.length > 1);
  useProvider(fake()); // the AI is not needed
  assert.match((await chat.say('Askari 14')).text, /Rs 1,155/);
  assert.equal((await chat.rides()).length, 0);
});

test('instead of a needless question the rider gets the right one', async () => {
  const cases: [string, string, object, RegExp][] = [
    ['G-11 to COMSATS tomorrow', 'Do you want a car or a bike?', {}, /^What time should the driver pick you up\?$/],
    ['to COMSATS tomorrow 8 am', 'Shall I book it?', {}, /^Where should the driver pick you up\?$/],
    ['aaj raat 10 baje lahore jana hai F-8 se', 'Kya aap F-8 se Lahore jana chahte hain?', { pickup: 'F-8', dropoff: 'Lahore' }, /^I don't know Lahore/],
  ];
  for (const [text, needless, changes, expected] of cases) {
    const chat = await newChat();
    const ai = fake(says(needless), fills('book this ride', changes), says("I don't know Lahore. Is there a place nearby?"));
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

test('if the AI changes the name of a place, the words of the rider count', async () => {
  const cases: [string, object, string][] = [
    ['G-11/2 to COMSATS tomorrow 8 am', { pickup: 'G-11' }, 'G-11/2 to COMSATS University'],
    ['G-11 to COMSATS tomorrow 8 am', { pickup: 'G-11/3' }, 'G-11 Markaz to COMSATS University'],
    ['askari 14 to COMSATS tomorrow 8 am', { pickup: 'Askari' }, 'Askari 14 to COMSATS University'],
    ['G-11 to airport housing society tomorrow 8 am', { dropoff: 'airport' }, 'G-11 Markaz to Airport Housing Society'],
    ['gulrez phase 3 to COMSATS tomorrow 8 am', { pickup: 'Gulraiz' }, 'Gulraiz Phase 3 to COMSATS University'],
    ['from phase 3 gulraiz to COMSATS tomorrow 8 am', { pickup: 'Gulraiz Phase 3' }, 'Gulraiz Phase 3 to COMSATS University'],
    ['gulraiz to COMSATS tomorrow 8 am', { pickup: 'Gulraiz Phase 3' }, 'Gulraiz to COMSATS University'],
  ];
  for (const [text, changes, route] of cases) {
    const chat = await newChat();
    useProvider(fake(books(changes)));
    assert.ok((await chat.say(text)).text.startsWith(`Your ride is booked: ${route}, `), text);
  }
});

test('if the words of the rider are not clear, the AI may not choose the place', async () => {
  const cases: [string, object, string, string][] = [
    ['bahria town to COMSATS tomorrow 8 am', { pickup: 'Bahria Town Phase 4' }, 'Which "bahria town" do you mean?', 'Bahria Town Phase 1'],
    ['askari at 10 am tomorrow to COMSATS', { pickup: 'Askari 10', time: '10:00' }, 'Which "askari" do you mean?', 'Askari 14'],
    ['cantt to COMSATS tomorrow 8 am', { pickup: 'Chaklala Cantt' }, 'Which "cantt" do you mean? If it is none of these, just type it.', 'Chaklala Cantt'],
    ['hospital to COMSATS tomorrow 8 am', { pickup: 'hospital' }, 'Which "hospital" do you mean? If it is none of these, just type it.', 'PIMS Hospital'],
  ];
  for (const [text, changes, question, button] of cases) {
    const chat = await newChat();
    useProvider(fake(books(changes)));
    const answer = await chat.say(text);
    assert.equal(answer.text, question);
    assert.ok(answer.choices.includes(button), `${text}: ${answer.choices.join(' | ')}`);
    assert.equal((await chat.rides()).length, 0);
    assert.match((await chat.say(button)).text, new RegExp(`^Your ride is booked: ${button} to COMSATS University, `), text);
  }
  // nothing like it was said at all
  const chat = await newChat();
  useProvider(fake(books({ pickup: 'Bahria Town' })));
  assert.equal((await chat.say('I need a ride to COMSATS tomorrow 8 am')).text, 'Where should the driver pick you up?');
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
    { tool: 'create_booking', succeeded: true, model: 'fake' }, // asks if it should post the ride
    { tool: 'create_booking', succeeded: true, model: 'no AI' }, // the rider said yes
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
