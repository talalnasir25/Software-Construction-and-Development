// After a booking: changing and cancelling it, the return ride, and the list of rides.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { addDays, books, fake, fills, islamabadClock, newChat, says, tomorrow, useProvider, uses } from './chat.ts';
import { call, newDriver, signUp, useBackend } from './helpers.ts';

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
  const ai = fake(books());
  useProvider(ai);
  const { ride } = await chat.say('G-11 to COMSATS tomorrow 8 am');
  assert.equal((await chat.say('ok thanks')).text, "You're welcome!");
  assert.equal(ai.requests.length, 1, 'no AI is needed for that');
  // this AI calls create_booking again
  assert.match((await chat.say('ok see you')).text, /^You already booked this ride/);
  // a harmless answer stays, also if the rider mentions the time again
  useProvider(fake(says('See you!'), uses('change_form', { rider_wants: 'nothing', time: '08:00' })));
  assert.equal((await chat.say('great, see you at 8 am')).text, 'See you!');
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
  // an AI that looks and still only asks something, and one that doesn't even look
  for (const steps of [[uses('list_my_bookings'), says('Aap ka driver kaun hai?')], [says('Ride mein driver ka naam nahi hota.')]]) {
    useProvider(fake(...steps));
    assert.match((await chat.say('comsats wali ride ka driver kaun hai?')).text, /, abhi driver nahi mila$/);
  }
  // but this is not about a booked ride
  useProvider(fake(says('Drivers are free. When do you want to go?')));
  assert.equal((await chat.say('is any driver free in F-8?')).text, 'Drivers are free. When do you want to go?');
});

test('a return ride works without saying the places again', async () => {
  const chat = await newChat();
  const first = fake(books({ passengers: 2 }));
  useProvider(first);
  await chat.say('kal subah 8 baje g11 se comsats jana hai, 2 log');
  assert.doesNotMatch(first.requests[0]!.instructions, /The last ride in this chat/);

  const next = fake(says('Wapis kahan jana hai?'), fills('book this ride', { pickup: 'COMSATS University', dropoff: 'G-11 Markaz', time: '17:00' }));
  useProvider(next);
  const goesBack = /book ho gayi: COMSATS University se G-11 Markaz, kal .+ 5:00 PM, 2 passengers/;
  assert.match((await chat.say('wapsi ki ride bhi chahiye kal sham 5 baje')).text, goesBack);
  assert.match(next.requests[0]!.instructions, /A return ride \(wapsi\) goes from COMSATS University to G-11 Markaz\./);
  assert.equal((await chat.rides()).length, 2);

  // an AI that takes the same direction again, and forgets the second passenger
  const other = await newChat();
  useProvider(fake(books({ passengers: 2 })));
  await other.say('kal subah 8 baje g11 se comsats jana hai, 2 log');
  useProvider(fake(books({ time: '17:00', passengers: 1 })));
  assert.match((await other.say('wapsi bhi kal sham 5 baje')).text, goesBack);
  useProvider(fake(books({ time: '21:00', passengers: 1 })));
  assert.match((await other.say('and back again tomorrow at 9 pm, just me')).text, /^Your ride is booked: G-11 Markaz to COMSATS University, .+ at 9:00 PM, 1 passenger, /);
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
  assert.match((await chat.say('ok see you')).text, /Nothing was cancelled|Koi ride cancel nahi hui/);
  assert.equal((await chat.rides()).length, 1);

  // "OK" is no answer if the rider doesn't want the ride any more
  useProvider(fake(says('OK, no problem.')));
  assert.match((await chat.say("forget it, i don't need it any more")).text, /^Should I cancel this ride: G-11 Markaz to COMSATS University/);
  assert.equal((await chat.rides()).length, 1);
  assert.match((await chat.say('yes')).text, /^Your ride is cancelled/);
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

test('"Which ride should I cancel?" can be answered with words, without asking the AI', async () => {
  for (const [answer, left] of [['the comsats one', 'centaurus'], ['8 am', 'centaurus'], ['the second one', 'comsats']] as const) {
    const { chat, ...rides } = await chatWithTwoRides();
    useProvider(fake(uses('cancel_booking')));
    assert.equal((await chat.say('cancel my ride')).text, 'Which ride should I cancel?');
    const silent = fake(says('OK.'));
    useProvider(silent);
    assert.match((await chat.say(answer)).text, /^Your ride is cancelled: /, answer);
    assert.deepEqual((await chat.rides()).map((ride) => ride.id), [rides[left].id], answer);
    assert.equal(silent.requests.length, 0, answer);
  }
  // but only if the words are clear
  const { chat } = await chatWithTwoRides();
  useProvider(fake(uses('cancel_booking')));
  await chat.say('cancel my ride');
  useProvider(fake(says('OK, both rides stay.')));
  assert.equal((await chat.say('no, the comsats one is fine')).text, 'OK, both rides stay.');
  assert.equal((await chat.rides()).length, 2);
});

/** A chat with two booked rides: G-11 to COMSATS at 8 AM for 3 people, then F-10 to Centaurus at 5 PM. */
async function chatWithTwoRides() {
  const chat = await newChat();
  useProvider(fake(books({ passengers: 3 })));
  const comsats = (await chat.say('G-11 to COMSATS tomorrow 8 am, 3 people')).ride;
  useProvider(fake(books({ pickup: 'f10', dropoff: 'centaurus', time: '17:00' })));
  const centaurus = (await chat.say('F-10 to Centaurus tomorrow 5 pm')).ride;
  return { chat, comsats, centaurus };
}

test('with two rides, only the one that is meant is changed, and only as the rider said', async () => {
  // this AI fills in every field, and it always takes the wrong ride
  const everything = (time: string) => uses('change_booking', { pickup: 'f10', dropoff: 'centaurus', date: tomorrow(), time, passengers: 1, vehicle: 'car' });
  for (const text of ['change the COMSATS ride to 9 am', 'comsats wali ride subah 9 baje kar do', 'move the 8 am ride to 9 am']) {
    const { chat, centaurus } = await chatWithTwoRides();
    useProvider(fake(everything('09:00')));
    const { text: answer, ride } = await chat.say(text);
    assert.match(answer, /: G-11 Markaz (?:to|se) COMSATS University, .+ 9:00 AM, 3 passengers, car, /, text);
    assert.deepEqual((await chat.rides()).map((one) => one.id), [ride.id, centaurus.id], text);
  }
  // without a name it is the last one, and its places stay
  const { chat, comsats } = await chatWithTwoRides();
  useProvider(fake(uses('change_booking', { pickup: 'g11', dropoff: 'comsats', time: '18:00', passengers: 3 })));
  const { text, ride } = await chat.say('make it 6 pm');
  assert.match(text, /^Your ride is changed: F-10 Markaz to Centaurus Mall, .+ at 6:00 PM, 1 passenger, /);
  assert.deepEqual((await chat.rides()).map((one) => one.id), [comsats.id, ride.id]);
});

test('the number of a sector or a phase is no number of passengers', async () => {
  const chat = await newChat();
  useProvider(fake(books()));
  await chat.say('G-11 to COMSATS tomorrow 8 am');
  useProvider(fake(uses('change_booking', { pickup: 'G-11/2', dropoff: 'comsats', passengers: 2 })));
  const { ride } = await chat.say('change the pickup to G-11/2');
  assert.deepEqual([ride.pickup.name, ride.passengers], ['G-11/2', 1]);
  useProvider(fake(uses('change_booking', { passengers: 3 })));
  assert.equal((await chat.say('change it, we are 3')).ride.passengers, 3);
});

test('a change is no second ride, even if the AI uses the wrong tool', async () => {
  const { chat, centaurus } = await chatWithTwoRides();
  useProvider(fake(books({ time: '09:00' })));
  const { text, ride } = await chat.say('change the ride from G-11 to COMSATS to 9 am');
  assert.match(text, /^Your ride is changed: G-11 Markaz to COMSATS University, .+ at 9:00 AM, 3 passengers/);
  assert.deepEqual((await chat.rides()).map((one) => one.id), [ride.id, centaurus.id]);

  // the same places on another day too: that is a second ride
  useProvider(fake(books({ date: addDays(tomorrow(), 1) })));
  assert.match((await chat.say('G-11 to COMSATS on the day after tomorrow at 8 am too, no change to the others')).text, /^Your ride is booked/);
  assert.equal((await chat.rides()).length, 3);
});

test('"the same on another day" keeps the time of the ride before', async () => {
  const chat = await newChat();
  const later = addDays(tomorrow(), 1);
  useProvider(fake(books({ passengers: 3 })));
  await chat.say('G-11 to COMSATS tomorrow 8 am, 3 people');
  useProvider(fake(books({ date: later, passengers: 1 }))); // it forgets the others
  assert.match((await chat.say('book the same for the day after tomorrow too')).text, /^Your ride is booked: G-11 Markaz to COMSATS University, .+ at 8:00 AM, 3 passengers/);
  assert.equal((await chat.rides()).length, 2);

  // "the same day" says nothing about the time, "the same time" does
  const back = { pickup: 'comsats', dropoff: 'g11', date: later };
  useProvider(fake(books(back)));
  assert.equal((await chat.say('and back on the same day')).text, 'What time should the driver pick you up?');
  assert.match((await chat.say('at the same time')).text, /^Your ride is booked: COMSATS University to G-11 Markaz, .+ at 8:00 AM/);
  useProvider(fake(books({ time: '17:00', date: later })));
  assert.match((await chat.say('and G-11 to COMSATS at 5 pm on the same day')).text, /^Your ride is booked: G-11 Markaz to COMSATS University, .+ at 5:00 PM/);
  assert.equal((await chat.rides()).length, 4);

  // the same ride again: the places can only be the same, even if the AI turns them around
  useProvider(fake(books({ ...back, date: addDays(tomorrow(), 2), time: '17:00' })));
  assert.match((await chat.say('wohi ride us se agle din bhi, matlab ' + addDays(tomorrow(), 2))).text, /book ho gayi: G-11 Markaz se COMSATS University, .+ 5:00 PM/);
});

test('"cancel the first one" right after the list of rides', async () => {
  const { chat, centaurus } = await chatWithTwoRides();
  useProvider(fake(uses('list_my_bookings'), says('Two rides.')));
  assert.match((await chat.say('show my rides')).text, /^Your upcoming rides:\n- G-11 Markaz .+\n- F-10 Markaz /);
  useProvider(fake(uses('cancel_booking')));
  assert.match((await chat.say('cancel the first one')).text, /^Your ride is cancelled: G-11 Markaz to COMSATS University/);
  assert.deepEqual((await chat.rides()).map((one) => one.id), [centaurus.id]);
});

test('"swap pickup and drop-off" turns the ride around', async () => {
  const chat = await newChat();
  useProvider(fake(books({ passengers: 3 })));
  await chat.say('G-11 to COMSATS tomorrow 8 am, 3 people');
  useProvider(fake(uses('change_booking')));
  const { text, ride } = await chat.say('sorry, swap pickup and drop-off');
  assert.match(text, /^Your ride is changed: COMSATS University to G-11 Markaz, tomorrow .+ at 8:00 AM, 3 passengers/);
  assert.deepEqual((await chat.rides()).map((one) => one.id), [ride.id]);
});

test('if it is not clear which ride to change, the rider picks one, and the AI is not asked again', async () => {
  const { chat, centaurus } = await chatWithTwoRides();
  useProvider(fake(uses('change_booking', { time: '21:00' })));
  const question = await chat.say('change my ride to 9');
  assert.equal(question.text, 'Which ride should I change?');
  assert.match(question.choices.join('\n'), /^G-11 Markaz to COMSATS University, tomorrow .+ at 8:00 AM\nF-10 Markaz to Centaurus Mall, tomorrow .+ at 5:00 PM$/);

  const silent = fake(says('Which ride do you mean?'));
  useProvider(silent);
  assert.equal((await chat.say(question.choices[0]!)).text, '9:00 AM or 9:00 PM?');
  const { text, ride } = await chat.say('9:00 AM');
  assert.match(text, /^Your ride is changed: G-11 Markaz to COMSATS University, .+ at 9:00 AM, 3 passengers/);
  assert.deepEqual((await chat.rides()).map((one) => one.id), [ride.id, centaurus.id]);
  assert.equal(silent.requests.length, 0);

  // words are as good as the button
  useProvider(fake(uses('change_booking', { time: '10:00' })));
  assert.equal((await chat.say('change my ride to 10 am')).text, 'Which ride should I change?');
  useProvider(silent);
  assert.match((await chat.say('the comsats one')).text, /^Your ride is changed: G-11 Markaz to COMSATS University, .+ at 10:00 AM/);
  assert.equal(silent.requests.length, 0);

  // several rides at once are not possible, so it says that
  useProvider(fake(uses('change_booking', { time: '10:00' })));
  assert.equal((await chat.say('make both rides one hour later')).text, 'I can change one ride at a time. Which one first?');

  // and if the AI itself asks which ride, the backend finds it out
  useProvider(fake(says('Which ride do you want to change?'), uses('change_form', { rider_wants: 'change the booked ride', time: '18:00' })));
  assert.match((await chat.say('move the centaurus ride to 6 pm')).text, /^Your ride is changed: F-10 Markaz to Centaurus Mall, .+ at 6:00 PM/);
  useProvider(fake(says('Which ride do you want to cancel?')));
  assert.match((await chat.say('cancel the morning ride')).text, /^Your ride is cancelled: G-11 Markaz to COMSATS University/);
});

test('an answer to "8 AM or 8 PM?" needs no AI, unless it says more', async () => {
  for (const [answer, time] of [['8:00 AM', '08:00'], ['8 pm', '20:00'], ['in the morning please', '08:00'], ['raat ko', '20:00']] as const) {
    const chat = await newChat();
    useProvider(fake(books()));
    assert.match((await chat.say('G-11 to COMSATS tomorrow at 8')).text, /^8:00 AM or 8:00 PM\?$/);
    const silent = fake(says('I did not understand that.'));
    useProvider(silent);
    const { ride } = await chat.say(answer);
    assert.equal(ride.pickupAt, new Date(`${tomorrow()}T${time}:00+05:00`).toISOString(), answer);
    assert.equal(silent.requests.length, 0, answer);
  }
  for (const [answer, changes] of [['9 am', { time: '09:00' }], ['8 am, for 3 people', { passengers: 3 }]] as const) {
    const chat = await newChat();
    useProvider(fake(books()));
    await chat.say('G-11 to COMSATS tomorrow at 8');
    const ai = fake(books(changes));
    useProvider(ai);
    assert.match((await chat.say(answer)).text, /^Your ride is booked/);
    assert.equal(ai.requests.length, 1, answer);
  }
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
