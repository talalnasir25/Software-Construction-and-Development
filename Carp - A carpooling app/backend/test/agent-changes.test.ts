// After a booking: changing and cancelling it, the return ride, and the list of rides.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { addDays, books, fake, fills, islamabadClock, newChat, says, tomorrow, useProvider, uses } from './chat.ts';
import { call, newDriver, signUp, useBackend } from './helpers.ts';

const { asksToCancel } = await import('../src/ai/words.ts');
const { rules } = await import('../src/config.ts');

useBackend();

test('"make it 9 am" changes the ride and never makes a second one', async () => {
  // with the right tool, with the wrong tool first, and with talk only
  const ways: Parameters<typeof fake>[] = [
    [uses('change_booking', { time: '09:00' })],
    [uses('change_booking', { pickup: '', time: '09:00', vehicle: null })],
    [books({ time: '09:00', passengers: 1 }), uses('change_booking', { time: '09:00' })],
    ...['Your ride is updated to 9 AM.', 'Done! Anything else?', 'OK, 9 AM.', 'Aap ki ride ka time 9:00 AM kar diya gaya hai.'].map((talk) => [
      says(talk),
      uses('change_form', { rider_wants: 'change the booked ride', time: '09:00' }),
    ]),
  ];
  for (const steps of ways) {
    const chat = await newChat();
    useProvider(fake(books({ passengers: 3 })));
    const first = await chat.say('G-11 to COMSATS tomorrow 8 am, 3 people');
    useProvider(fake(...steps));
    const { text, ride } = await chat.say('sorry make it 9 am');
    assert.match(text, /^Your ride is changed: G-11 Markaz to COMSATS University, tomorrow .+ at 9:00 AM, 3 passengers/);
    assert.deepEqual((await chat.rides()).map((one) => one.id), [ride.id]);
    assert.equal((await call('GET', `/rides/${first.ride.id}`, undefined, chat.rider.token)).body.ride.status, 'cancelled');
  }
});

test('a change follows the same rules, and a failed one leaves the ride as it was', async (t) => {
  const chat = await newChat();
  useProvider(fake(books()));
  const { ride } = await chat.say('G-11 to COMSATS tomorrow 8 am');
  const cases: [string, object, RegExp][] = [
    ['make it 7 people', { passengers: 7 }, /^Nothing was changed/],
    ['make it 9', { time: '09:00' }, /^9:00 AM or 9:00 PM\?$/],
    ['make it 8 am', { time: '08:00' }, /^You already booked this ride/],
  ];
  for (const [text, changes, expected] of cases) {
    useProvider(fake(uses('change_booking', changes)));
    assert.match((await chat.say(text)).text, expected, text);
    assert.deepEqual((await chat.rides()).map((one) => one.id), [ride.id], text);
  }
  // only the day, and then only the time
  useProvider(fake(uses('change_booking', { date: addDays(tomorrow(), 1) })));
  await chat.say('sorry, not tomorrow, the day after tomorrow');
  useProvider(fake(uses('change_booking', { time: '20:00' }), uses('change_booking', { time: '09:00' }))); // corrects itself after a hint
  const moved = await chat.say('and one hour later please');
  assert.equal(moved.ride.pickupAt, new Date(`${addDays(tomorrow(), 1)}T09:00:00+05:00`).toISOString());

  // after a driver has accepted, changing would cost a fee
  const driver = await signUp(newDriver());
  assert.equal((await call('PUT', '/driver/online', { online: true }, driver.token)).status, 200);
  assert.equal((await call('POST', `/rides/${moved.ride.id}/accept`, undefined, driver.token)).status, 200);
  useProvider(fake(uses('change_booking', { time: '10:00' })));
  assert.match((await chat.say('make it 10 am')).text, /already accepted this ride, so I can't change it/);
  assert.equal((await chat.rides()).length, 1);

  // if the business rules have a cancellation fee, the rider has to confirm it
  const before = rules.cancellation.feePercentAfterAccept;
  t.after(() => (rules.cancellation.feePercentAfterAccept = before));
  rules.cancellation.feePercentAfterAccept = 10;
  useProvider(fake(uses('cancel_booking')));
  const question = await chat.say('cancel it');
  assert.match(question.text, /^Should I cancel this ride: .+\? A driver has already accepted, so it costs Rs 110\.$/);
  assert.equal(question.choices.length, 1);
  assert.equal((await chat.rides()).length, 1);
  assert.match((await chat.say('yes')).text, /^Your ride is cancelled: .+ The cancellation fee is Rs 110\.$/);
  assert.equal((await chat.rides()).length, 0);
});

test('"ok thanks" after a booking books nothing', async () => {
  const chat = await newChat();
  useProvider(fake(books()));
  const { ride } = await chat.say('G-11 to COMSATS tomorrow 8 am');
  // a harmless answer stays, also if the rider mentions the time again
  useProvider(fake(says("You're welcome!")));
  assert.equal((await chat.say('ok thanks')).text, "You're welcome!");
  useProvider(fake(says("You're welcome!"), uses('change_form', { rider_wants: 'nothing', time: '08:00' })));
  assert.equal((await chat.say('great, see you at 8 am')).text, "You're welcome!");

  useProvider(fake(books()));
  assert.match((await chat.say('ok thanks')).text, /^You already booked this ride/); // this AI calls create_booking again
  assert.deepEqual((await chat.rides()).map((one) => one.id), [ride.id]);
  // but "the same on another day too" is a second ride
  useProvider(fake(books({ date: addDays(tomorrow(), 1) })));
  await chat.say('the same ride on the day after tomorrow too, 8 am');
  assert.equal((await chat.rides()).length, 2);
});

test('"show my rides" is answered from the database', async () => {
  const chat = await newChat();
  useProvider(fake(books()));
  await chat.say('G-11 to COMSATS tomorrow 8 am');
  useProvider(fake(uses('list_my_bookings'), says('You have two rides to Lahore with Imran.')));
  assert.match((await chat.say('show my rides')).text, /^Your upcoming rides:\n- G-11 Markaz to COMSATS University, tomorrow .+, no driver yet$/);
  const other = await newChat();
  useProvider(fake(uses('list_my_bookings'), says('Your ride is booked.')));
  assert.equal((await other.say('show my rides')).text, 'You have no upcoming rides.');

  // an AI that makes something up instead of looking
  useProvider(fake(says('Your driver is Imran, he comes in 5 minutes.')));
  for (const question of ['who is my driver?', 'what is the status of my ride']) assert.match((await chat.say(question)).text, /, no driver yet$/, question);
  assert.match((await chat.say('mera driver kahan hai')).text, /, abhi driver nahi mila$/);
});

test('a return ride works without saying the places again', async () => {
  const chat = await newChat();
  const first = fake(books());
  useProvider(first);
  await chat.say('kal subah 8 baje g11 se comsats jana hai');
  assert.doesNotMatch(first.requests[0]!.instructions, /The last ride in this chat/);

  const back = { pickup: 'COMSATS University', dropoff: 'G-11 Markaz', time: '17:00' };
  const next = fake(says('Wapis kahan jana hai?'), fills('book this ride', back));
  useProvider(next);
  assert.match((await chat.say('wapsi ki ride bhi chahiye kal sham 5 baje')).text, /book ho gayi: COMSATS University se G-11 Markaz, kal .+ 5:00 PM/);
  assert.match(next.requests[0]!.instructions, /A return ride \(wapsi\) goes from COMSATS University to G-11 Markaz\./);
  assert.equal((await chat.rides()).length, 2);
});

test('cancelling: only the ride that is meant, and only the own one', async () => {
  const chat = await newChat();
  useProvider(fake(books()));
  await chat.say('G-11 to COMSATS tomorrow 8 am');
  useProvider(fake(uses('cancel_booking')));

  const stranger = await newChat();
  assert.equal((await stranger.say('cancel my ride')).text, 'You have no upcoming rides.');
  assert.equal((await chat.rides()).length, 1);

  // without the word "cancel" the rider is asked first
  const question = await chat.say("leave it, i don't need it any more");
  assert.match(question.text, /^Should I cancel this ride: G-11 Markaz to COMSATS University, tomorrow .+\?$/);
  assert.equal((await chat.rides()).length, 1);

  const answer = await chat.say('cancel it');
  assert.match(answer.text, /^Your ride is cancelled: G-11 Markaz to COMSATS University/);
  assert.equal(answer.ride.status, 'cancelled');
  assert.equal((await chat.rides()).length, 0);
});

test('an AI that only says "cancelled" has to do it', async () => {
  const chat = await newChat();
  useProvider(fake(books()));
  await chat.say('kal subah 8 baje g11 se comsats jana hai');
  useProvider(fake(says('Aap ki ride cancel kar di gayi hai.')));
  assert.match((await chat.say('yaar meri ride cancel kar do')).text, /^Aap ki ride cancel ho gayi: G-11 Markaz se COMSATS University/);
  assert.equal((await chat.rides()).length, 0);

  // but nothing is cancelled if the rider did not ask for it
  useProvider(fake(books({ time: '09:00' })));
  await chat.say('G-11 to COMSATS tomorrow 9 am');
  useProvider(fake(says('Your ride is cancelled.')));
  assert.match((await chat.say('thanks')).text, /Nothing was cancelled|Koi ride cancel nahi hui/);
  assert.equal((await chat.rides()).length, 1);

  // "OK" is no answer if the rider doesn't want the ride any more
  useProvider(fake(says('OK, no problem.')));
  assert.match((await chat.say("forget it, i don't need it any more")).text, /^Should I cancel this ride: G-11 Markaz to COMSATS University/);
  assert.equal((await chat.rides()).length, 1);
  assert.match((await chat.say('yes')).text, /^Your ride is cancelled/);
});

test('which words mean "cancel it"', () => {
  for (const yes of ['cancel it', 'cancel my ride please', 'can you cancel it?', 'cancle krdo', 'nahi rehne do, cancel', 'Cancel G-11 Markaz to NUST, tomorrow (Fri, 1 Jan) at 8:00 AM']) assert.equal(asksToCancel(yes), true, yes);
  for (const no of ["don't cancel it", 'cancel mat karna', 'can i cancel later?', 'what is the cancellation fee', 'cancel karne ke kitne paise lagte hain', 'thanks']) assert.equal(asksToCancel(no), false, no);
});

test('with several rides it asks which one to cancel', async () => {
  const chat = await newChat();
  useProvider(fake(books()));
  const first = await chat.say('G-11 to COMSATS tomorrow 8 am');
  useProvider(fake(books({ pickup: 'f10', dropoff: 'centaurus', time: '17:00' })));
  const second = await chat.say('F-10 to Centaurus tomorrow 5 pm');
  await call('DELETE', '/ai/messages', undefined, chat.rider.token); // a new chat knows no "last ride"

  useProvider(fake(uses('cancel_booking')));
  const question = await chat.say('cancel my ride');
  assert.equal(question.text, 'Which ride should I cancel?');
  assert.equal(question.choices.length, 2);
  assert.equal((await chat.rides()).length, 2);
  assert.equal((await chat.say('cancel the one to Saddar')).text, 'Which ride should I cancel?', 'there is no such ride');

  // the button for the second ride can only cancel the second ride
  const answer = await chat.say(question.choices[1]!);
  assert.match(answer.text, /is cancelled: F-10 Markaz to Centaurus Mall/);
  assert.equal(answer.ride.id, second.ride.id);
  assert.deepEqual((await chat.rides()).map((ride) => ride.id), [first.ride.id]);
});

test('a return ride without a day is not guessed', async () => {
  const chat = await newChat();
  useProvider(fake(books()));
  await chat.say('G-11 to COMSATS tomorrow 8 am');
  const today = islamabadClock(new Date()).date;
  const back = { pickup: 'comsats', dropoff: 'g11', time: '23:50' };
  for (const date of [today, tomorrow()]) {
    useProvider(fake(books({ ...back, date })));
    const question = await chat.say('and back at 11:50 pm');
    assert.equal(question.text, 'Which day do you need the ride?');
    assert.deepEqual(question.choices, ['Today', 'Tomorrow']);
  }
  assert.match((await chat.say('Tomorrow')).text, /booked: COMSATS University to G-11 Markaz, tomorrow .+ 11:50 PM/);
  assert.equal((await chat.rides()).length, 2);
});
