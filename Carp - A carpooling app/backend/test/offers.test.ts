// Drivers offer rides, riders nearby find them (in the form and in the chat) and take one.

import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { beforeEach, test } from 'node:test';
import { addDays, books, fake, fills, islamabadClock, newChat, says, tomorrow, useProvider, uses } from './chat.ts';
import { bookAs, call, newRider, onlineDriver, placeId, query, signUp, step, useBackend, type Person } from './helpers.ts';

let kashif: Person;
let rider: Person;
useBackend(async () => {
  [kashif, rider] = await Promise.all([onlineDriver({ name: 'Kashif Gill', phone: '0300-0000051' }), signUp(newRider())]);
});
beforeEach(async () => {
  await query('UPDATE offers SET withdrawn_at = now()');
  await query("UPDATE rides SET status = 'cancelled' WHERE status IN ('requested', 'accepted')");
});

const at = (time: string, days = 1) => `${addDays(islamabadClock(new Date()).date, days)}T${time}:00+05:00`;
const offer = (from: string, to: string, pickupAt: string, driver = kashif) =>
  call('POST', '/driver/offers', { pickupId: placeId(from), dropoffId: placeId(to), pickupAt }, driver.token);
async function offered(...input: Parameters<typeof offer>) {
  const { status, body } = await offer(...input);
  assert.equal(status, 201, JSON.stringify(body));
  return body.offer;
}
const find = async (from: string, to: string, more: object = {}, person = rider) => {
  const query = new URLSearchParams({ pickupId: String(placeId(from)), dropoffId: String(placeId(to)), ...more });
  const { status, body } = await call('GET', `/offers?${query}`, undefined, person.token);
  assert.equal(status, 200, JSON.stringify(body));
  return body.offers as any[];
};
const take = (id: number, person = rider, changes: object = {}) => call('POST', `/offers/${id}/take`, { passengers: 1, requestKey: randomUUID(), ...changes }, person.token);
const routes = (offers: any[]) => offers.map((one) => `${one.pickup.name} > ${one.dropoff.name}`);

test('a rider finds rides whose start and end are both within 2 km, with the phone number', async () => {
  await offered('Soan Garden', 'Tramri Chowk', at('08:00'));
  await offered('Soan Garden', 'NUST', at('12:00')); // ends too far away
  await offered('G-11 Markaz', 'COMSATS University', at('16:00')); // starts too far away
  const found = await find('PWD Housing Society', 'COMSATS University');
  assert.deepEqual(routes(found), ['Soan Garden > Tramri Chowk']);
  const [one] = found;
  assert.deepEqual([one.pickupKm, one.dropoffKm, one.driver.phone, one.driver.name, one.seats], [1.3, 0.9, '0300-0000051', 'Kashif Gill', 4]);
  assert.equal(one.fare, 150 + Math.ceil(one.distanceKm * 50));
  assert.deepEqual(await find('COMSATS University', 'PWD Housing Society'), [], 'not the other direction');
});

test('the best time comes first, and a time that is too far away does not count', async () => {
  const other = await onlineDriver();
  await offered('Soan Garden', 'COMSATS University', at('08:30'));
  await offered('PWD Housing Society', 'COMSATS University', at('09:30'), other);
  await offered('PWD Housing Society', 'COMSATS University', at('14:00'), other);
  const route = ['PWD Housing Society', 'COMSATS University'] as const;
  assert.deepEqual(routes(await find(...route, { pickupAt: at('08:15') })), ['Soan Garden > COMSATS University', 'PWD Housing Society > COMSATS University']);
  assert.equal((await find(...route)).length, 3);
  assert.equal((await find(...route, { passengers: '5' })).length, 0);
});

test('taking an offer makes an accepted ride, and only one rider gets it', async () => {
  const { id } = await offered('Soan Garden', 'COMSATS University', at('08:00'));
  const riders = await Promise.all([1, 2, 3].map(() => signUp(newRider())));
  const results = await Promise.all(riders.map((person) => take(id, person)));
  assert.deepEqual(results.map((one) => one.status).sort(), [201, 409, 409]);
  const winner = results.findIndex((one) => one.status === 201);
  const { ride } = results[winner]!.body;
  assert.deepEqual([ride.status, ride.driver.name, ride.driver.phone], ['accepted', 'Kashif Gill', '0300-0000051']);
  assert.equal(results.find((one) => one.status === 409)!.body.error.code, 'OFFER_GONE');
  assert.equal((await find('Soan Garden', 'COMSATS University')).length, 0);

  const { events } = (await call('GET', `/rides/${ride.id}`, undefined, riders[winner]!.token)).body;
  assert.deepEqual(events.map((event: any) => event.status), ['requested', 'accepted']);
  await step(ride, 'cancel', riders[winner]!);
  assert.equal((await find('Soan Garden', 'COMSATS University')).length, 1, 'the rider cancelled, so it is free again');
});

test('the same tap twice makes one ride', async () => {
  const { id } = await offered('Soan Garden', 'COMSATS University', at('08:00'));
  const requestKey = randomUUID();
  const [one, two] = [await take(id, rider, { requestKey }), await take(id, rider, { requestKey })];
  assert.equal(one.body.ride.id, two.body.ride.id);
});

test('a driver who cancels the ride does not offer it any more', async () => {
  const { id } = await offered('Soan Garden', 'COMSATS University', at('08:00'));
  const { ride } = (await take(id)).body;
  assert.equal((await step(ride, 'cancel', kashif)).body.ride.status, 'requested');
  assert.equal((await find('Soan Garden', 'COMSATS University')).length, 0);
});

test('an accepted request hides offers around that time', async () => {
  await offered('Soan Garden', 'COMSATS University', at('08:00'));
  const ride = await bookAs(rider, { pickupAt: at('08:30') });
  assert.equal((await step(ride, 'accept', kashif)).status, 200);
  assert.equal((await find('Soan Garden', 'COMSATS University')).length, 0);
  assert.equal((await offer('Soan Garden', 'NUST', at('09:00'))).body.error.code, 'DRIVER_BUSY');
});

test('wrong offers and strangers are refused', async () => {
  const code = async (answer: ReturnType<typeof offer>) => (await answer).body.error?.code;
  assert.equal(await code(offer('Soan Garden', 'Soan Garden', at('08:00'))), 'SAME_PLACE');
  assert.equal(await code(offer('Soan Garden', 'NUST', at('08:00', -1))), 'PAST_TIME');
  assert.equal(await code(offer('Soan Garden', 'NUST', at('08:00', 40))), 'TOO_FAR');
  assert.equal((await offer('Soan Garden', 'NUST', at('08:00'), rider)).status, 403);
  const { id } = await offered('Soan Garden', 'NUST', at('08:00'));
  assert.equal(await code(offer('Soan Garden', 'NUST', at('08:30'))), 'DRIVER_BUSY');
  assert.equal((await take(id, rider, { passengers: 5 })).body.error.code, 'TOO_MANY_PASSENGERS');
  assert.equal((await take(id, kashif)).status, 403);

  const other = await onlineDriver();
  assert.equal((await call('DELETE', `/driver/offers/${id}`, undefined, other.token)).status, 404);
  assert.equal((await call('GET', '/driver/offers', undefined, other.token)).body.offers.length, 0);
  assert.equal((await call('GET', '/driver/offers', undefined, kashif.token)).body.offers.length, 1);
  assert.equal((await call('DELETE', `/driver/offers/${id}`, undefined, kashif.token)).status, 200);
  assert.equal((await take(id)).body.error.code, 'OFFER_GONE');
});

// ---------------------------------------------------------------- In the chat

const pwd = { pickup: 'pwd', dropoff: 'comsats' };
/** The AI asks for the time. The backend then lets it fill in the search form. */
const asksTime = (changes: object = {}) => fake(says('What time should the driver pick you up?'), uses('search_form', { rider_wants: 'book this ride', ...pwd, passengers: 1, ...changes }));

test('chat: "PWD to COMSATS" without a time shows rides nearby, and the rider takes one', async () => {
  await offered('Soan Garden', 'COMSATS University', at('08:00'));
  const chat = await newChat();
  const ai = asksTime();
  useProvider(ai);
  const answer = await chat.ask('mujhe pwd se comsats jana hai');
  assert.match(answer.text, /^Bilkul PWD Housing Society se COMSATS University koi ride nahi, lekin us ke qareeb 1 ride mil gayi/);
  assert.deepEqual(answer.offers.map((one) => [one.pickup.name, one.pickupKm, one.dropoffKm, one.driver.phone]), [['Soan Garden', 1.3, 0, '0300-0000051']]);
  assert.equal(answer.choices.length, 2);
  assert.match(answer.choices[0]!, /^Kashif Gill ki ride lo: Soan Garden se COMSATS University, kal/);
  assert.equal(answer.choices[1], 'Apni ride post karo');
  assert.doesNotMatch(answer.text + answer.choices.join(), /0300/);

  const taken = await chat.ask('pehli wali');
  assert.match(taken.text, /^Aap ki ride book ho gayi: Soan Garden se COMSATS University, .+driver Kashif Gill/);
  assert.equal(taken.ride.status, 'accepted');
  assert.equal(ai.requests.length, 2, 'the AI is not asked again');

  const { body } = await call('GET', '/ai/messages', undefined, chat.rider.token);
  assert.deepEqual(body.messages[1].offers.map((one: any) => [one.isFree, one.driver.phone]), [[false, null]], 'the old card shows no phone number any more');
});

test('chat: with a time, only rides around it are shown, and "post my own" posts exactly the wish', async () => {
  await offered('Soan Garden', 'Tramri Chowk', at('08:30'));
  await offered('Soan Garden', 'Tramri Chowk', at('18:00'));
  const chat = await newChat();
  useProvider(fake(books(pwd)));
  const answer = await chat.ask('PWD to COMSATS tomorrow 8 am');
  assert.match(answer.text, /^No driver offers a ride exactly from PWD Housing Society to COMSATS University, but 1 nearby ride goes close to it/);
  assert.equal(answer.offers.length, 1);
  assert.equal((await chat.rides()).length, 0);
  assert.match((await chat.ask('post my own')).text, /^Your ride is booked: PWD Housing Society to COMSATS University, .+ at 8:00 AM/);
});

test('chat: no ride nearby, so Carp asks and then posts the ride by itself', async () => {
  for (const yes of ['Yes, post it', 'yes', 'ok post it', 'haan post kar do']) {
    const chat = await newChat();
    useProvider(fake(books(pwd)));
    const question = await chat.ask('PWD to COMSATS tomorrow 8 am');
    assert.match(question.text, /^No driver offers a ride near this route at that time\. Should I post your ride: PWD Housing Society to COMSATS University, tomorrow/);
    assert.deepEqual(question.choices, ['Yes, post it']);
    assert.equal((await chat.rides()).length, 0);
    assert.match((await chat.ask(yes)).text, /^Your ride is booked/, yes);
    assert.equal((await chat.rides()).length, 1);
  }
});

test('chat: no ride nearby and no time: the time comes after the yes, or is the yes', async () => {
  for (const says of [['yes', 'tomorrow 8 am'], ['tomorrow 8 am']]) {
    const chat = await newChat();
    useProvider(asksTime());
    const question = await chat.ask('i want to go from pwd to comsats');
    assert.match(question.text, /Should I post your ride from PWD Housing Society to COMSATS University\? If yes, what time/);
    useProvider(fake(books(pwd)));
    let answer = question;
    for (const text of says) answer = await chat.ask(text);
    assert.match(answer.text, /^Your ride is booked: PWD Housing Society to COMSATS University, tomorrow .+ at 8:00 AM/, says.join());
  }
});

test('chat: "no" posts nothing, and "post a ride" needs no question', async () => {
  const chat = await newChat();
  useProvider(fake(books(pwd)));
  await chat.ask('PWD to COMSATS tomorrow 8 am');
  assert.equal((await chat.ask('no thanks')).text, 'OK, nothing is booked.');
  assert.equal((await chat.rides()).length, 0);

  await offered('Soan Garden', 'COMSATS University', at('08:00'));
  const other = await newChat();
  assert.match((await other.ask('post a ride from PWD to COMSATS tomorrow 8 am')).text, /^Your ride is booked/);
});

test('chat: a ride that somebody else took is not booked, and the search starts again', async () => {
  const { id } = await offered('Soan Garden', 'COMSATS University', at('08:00'));
  const chat = await newChat();
  useProvider(fake(books({ ...pwd, passengers: 2 })));
  const { choices } = await chat.ask('PWD to COMSATS tomorrow 8 am, 2 people');
  await take(id);
  const answer = await chat.ask(choices[0]!);
  assert.match(answer.text, /^Sorry, this ride is not available any more\. No driver offers a ride near this route/);
  assert.equal((await chat.rides()).length, 0);
  assert.match((await chat.ask('yes')).text, /booked: PWD .+2 passengers/);
});

test('chat: the day and the vehicle that the rider said count for the search', async () => {
  const biker = await onlineDriver({ vehicle: { type: 'bike', model: 'Honda CD 70', color: 'Red', plate: 'TST-0001', seats: 1 } });
  await offered('Soan Garden', 'COMSATS University', at('08:00'));
  await offered('Soan Garden', 'COMSATS University', at('08:00', 2));
  await offered('PWD Housing Society', 'COMSATS University', at('10:00'), biker);
  const shown = async (text: string) => {
    const chat = await newChat();
    useProvider(asksTime());
    return (await chat.ask(text)).offers.map((one) => `${one.vehicleType} ${one.pickupAt.slice(0, 10)}`);
  };
  assert.deepEqual(await shown('pwd to comsats tomorrow'), [`car ${tomorrow()}`, `bike ${tomorrow()}`]);
  assert.deepEqual(await shown('pwd to comsats on a bike'), [`bike ${tomorrow()}`]);
  assert.equal((await shown('pwd to comsats')).length, 3);
});

test('chat: a price question or another wish shows no offers', async () => {
  await offered('Soan Garden', 'COMSATS University', at('08:00'));
  const chat = await newChat();
  useProvider(fake(uses('estimate_fare', pwd)));
  assert.match((await chat.ask('how much is pwd to comsats')).text, /A car costs about/);
  const other = await newChat();
  useProvider(fake(says('What time?'), uses('search_form', { rider_wants: 'something else', ...pwd })));
  assert.equal((await other.ask('pwd to comsats')).offers.length, 0);
  useProvider(fake(says('What time?'), fills('no ride')));
  assert.equal((await other.rides()).length, 0);
});
