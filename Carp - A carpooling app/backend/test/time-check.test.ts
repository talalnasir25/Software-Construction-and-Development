// The rider's words against the time the AI wants to book. No AI needed for these tests.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { checkTime } from '../src/ai/time-check.ts';
import { listedPlaces } from '../src/locations/load-places.ts';

// It is Thursday, 31 December 2026, 3:00 PM in Islamabad. So tomorrow is Friday, 1 January 2027.
const now = new Date('2026-12-31T15:00:00+05:00');
const today = '2026-12-31';
const tomorrow = '2027-01-01';

/** "ok", or the name of the problem. */
function check(words: string | string[], date: string, time: string, at = now): string {
  const result = checkTime([words].flat(), { date, time }, at);
  return result.ok ? 'ok' : result.problem;
}

test('clear times are accepted', () => {
  const clear: [string | string[], string, string][] = [
    ['I need a ride from G-11 to COMSATS tomorrow at 8 AM', tomorrow, '08:00'],
    ['kal subah 8 baje g11 se comsats jana hai', tomorrow, '08:00'],
    ['kal shaam 6 baje F-10 se centaurus', tomorrow, '18:00'],
    ['kal sham ko 6 baje F 10 se centaurus', tomorrow, '18:00'],
    ['aaj raat 9 baje faizabad se pwd', today, '21:00'],
    ['raat 9 bje', today, '21:00'],
    ['tomorrow at 17:30 from NUST to G-13', tomorrow, '17:30'],
    ['kal subah sarhe 8 baje', tomorrow, '08:30'],
    ['kal sarhe aath baje subah', tomorrow, '08:30'],
    ['kal subah paune 9 baje', tomorrow, '08:45'],
    ['sawa 5 baje shaam', today, '17:15'],
    ['kal dopahar 2 baje', tomorrow, '14:00'],
    ['kal dopahar derh baje', tomorrow, '13:30'],
    ['tmrw 8.30am from f8 to nust', tomorrow, '08:30'],
    ['tommorow 10 a.m.', tomorrow, '10:00'],
    ['tomorrow at noon', tomorrow, '12:00'],
    ['friday 10 am', tomorrow, '10:00'],
    ['jumma ko subah 10 baje', tomorrow, '10:00'],
    ['jumme ko subah 10 baje', tomorrow, '10:00'],
    ['hafte ko subah 10 baje', '2027-01-02', '10:00'],
    ['on 2027-01-05 at 7 pm', '2027-01-05', '19:00'],
    ['parson subah 7 baje', '2027-01-02', '07:00'],
    ['day after tomorrow 7 pm', '2027-01-02', '19:00'],
    ['5 january ko shaam 7 baje', '2027-01-05', '19:00'],
    ['Jan 5th at 7 pm', '2027-01-05', '19:00'],
    ['on monday morning at 9', '2027-01-04', '09:00'],
    ['kal subha ath baje', tomorrow, '08:00'],
    ['tomorrow 8 in the morning', tomorrow, '08:00'],
    ['eight thirty in the evening today', today, '20:30'],
    ['pick me up at half past 7 tomorrow evening', tomorrow, '19:30'],
  ];
  for (const [words, date, time] of clear) assert.equal(check(words, date, time), 'ok', `${words}`);
});

test('without morning or evening it asks AM or PM, whatever the AI thinks', () => {
  const unclear = [
    'I need a ride from G-11 to COMSATS tomorrow at 8',
    'kal 8 baje g11 se comsats',
    'kal 8 comsats jana hai G-11 se',
    'tomorrow 8:00 from G-11',
    'monday ko 9 baje',
    'I am at G-11, need a ride to COMSATS at 8 tomorrow',
  ];
  for (const words of unclear) {
    const date = words.startsWith('monday') ? '2027-01-04' : tomorrow;
    const hour = words.startsWith('monday') ? 9 : 8;
    assert.equal(check(words, date, `0${hour}:00`), 'AM_OR_PM', words);
    assert.equal(check(words, date, `${hour + 12}:00`), 'AM_OR_PM', words);
  }
});

test('the answer to that question is understood', () => {
  const first = 'I need a ride from G-11 to COMSATS tomorrow at 8';
  assert.equal(check([first, '8:00 AM'], tomorrow, '08:00'), 'ok');
  assert.equal(check([first, 'am'], tomorrow, '08:00'), 'ok');
  assert.equal(check([first, 'pm please'], tomorrow, '20:00'), 'ok');
  assert.equal(check([first, 'subah'], tomorrow, '08:00'), 'ok');
  assert.equal(check([first, 'raat ko'], tomorrow, '20:00'), 'ok');
  assert.equal(check([first, '8:00 AM'], tomorrow, '20:00'), 'WRONG_TIME');
  assert.equal(check([first, 'I am going to university'], tomorrow, '08:00'), 'AM_OR_PM', '"I am" is not AM');
  assert.equal(check(['kal subah G-11 se comsats', '8'], tomorrow, '08:00'), 'ok', 'the morning was said before');
});

test('the newest time counts', () => {
  assert.equal(check(['tomorrow 8 am G-11 to NUST', 'no make it 9 pm'], tomorrow, '21:00'), 'ok');
  assert.equal(check(['tomorrow 8 am G-11 to NUST', 'no make it 9 pm'], tomorrow, '08:00'), 'WRONG_TIME');
  assert.equal(check(['tomorrow 8 am G-11 to NUST', 'sorry, not tomorrow, on 3 january'], '2027-01-03', '08:00'), 'ok');
});

test('a time or date the rider never said is refused', () => {
  assert.equal(check('kal subah 8 baje', tomorrow, '09:00'), 'WRONG_TIME');
  assert.equal(check('kal subah 8 baje', tomorrow, '20:00'), 'WRONG_TIME');
  assert.equal(check('kal subah 8 baje', '2027-01-02', '08:00'), 'WRONG_DATE');
  assert.equal(check('kal shaam sarhe 5 baje', tomorrow, '17:00'), 'WRONG_TIME');
  assert.equal(check('G-11 se comsats jana hai', tomorrow, '08:00'), 'NO_TIME');
  assert.equal(check('hum 3 log hain, F-10 se phase 7 jana hai', tomorrow, '15:00'), 'NO_TIME', 'people and places are not times');
  assert.equal(check('ride to 6th road tomorrow', tomorrow, '18:00'), 'NO_TIME');
});

test('other numbers do not get in the way', () => {
  assert.equal(check('hum 3 log hain, kal subah 10 baje G-11/4 se F 10', tomorrow, '10:00'), 'ok');
  assert.equal(check('4 people, Bahria Phase 7 to I 8, tomorrow 5 pm, max 900 rupees', tomorrow, '17:00'), 'ok');
  assert.equal(check('call 0300-1234567, tomorrow 6 pm', tomorrow, '18:00'), 'ok');
});

test('the numbers in the names of our places are no times', () => {
  for (const name of listedPlaces().flatMap((place) => [place.name, ...place.aliases])) {
    for (const words of [`kal ${name} se NUST jana hai`, `NUST to ${name}`]) assert.equal(check(words, tomorrow, '08:00'), 'NO_TIME', words);
  }
  assert.equal(check('kal askari 10 se subah 8 baje', tomorrow, '08:00'), 'ok');
  assert.equal(check('askari 10 subah 8 baje kal', tomorrow, '08:00'), 'ok');
  assert.equal(check('kal airport housing society 3 se pwd', tomorrow, '15:00'), 'NO_TIME');
  assert.equal(check('dha 5 pm tomorrow', tomorrow, '17:00'), 'ok');
  assert.equal(check('tomorrow from g11-4 baje', tomorrow, '16:00'), 'AM_OR_PM');
});

test('today and tonight', () => {
  assert.equal(check('today at 8 from G-11', today, '20:00'), 'ok', '8 AM is over, so it can only be 8 PM');
  assert.equal(check('at 8 from G-11', today, '20:00'), 'AM_OR_PM', 'it could also be tomorrow morning');
  assert.equal(check('5 pm from G-11', today, '17:00'), 'ok', 'no day means today');
  assert.equal(check('5 pm from G-11', tomorrow, '17:00'), 'WRONG_DATE');
  assert.equal(check('8 am from G-11', tomorrow, '08:00'), 'WHICH_DAY', '8 AM is over today');
  assert.equal(check('aaj raat 12 baje', tomorrow, '00:00'), 'ok');
  assert.equal(check('tonight at 1', tomorrow, '01:00'), 'ok');
  assert.equal(check('next week 8 am', '2027-01-07', '08:00'), 'WHICH_DAY');
  assert.equal(check('yesterday at 5 pm', today, '17:00'), 'WHICH_DAY');
  assert.equal(check('last friday 5 pm', tomorrow, '17:00'), 'WHICH_DAY');
});

test('a change keeps what the rider does not mention', () => {
  const booked = { date: '2027-01-02', time: '08:00' };
  const change = (words: string | string[], date: string, time: string) => {
    const result = checkTime([words].flat(), { date, time }, now, { booked });
    return result.ok ? 'ok' : result.problem;
  };
  assert.equal(change('make it 9 am', '2027-01-02', '09:00'), 'ok');
  assert.equal(change('make it 9 am', '2027-01-02', '08:00'), 'WRONG_TIME');
  assert.equal(change('make it 9 am', tomorrow, '09:00'), 'WRONG_DATE');
  assert.equal(change('make it 9', '2027-01-02', '09:00'), 'AM_OR_PM');
  assert.equal(change('not on that day, on 3 january', '2027-01-03', '08:00'), 'ok');
  assert.equal(change('3 log hain', '2027-01-02', '08:00'), 'ok');
  assert.equal(change('saturday is not possible, can you move it to sunday?', '2027-01-03', '08:00'), 'ok', 'two days in one message');
});

test('"one hour later" means later than the booked ride', () => {
  const booked = { date: '2027-01-02', time: '08:00' };
  const shifts: [string, string, string][] = [
    ['one hour later please', '2027-01-02', '09:00'],
    ['make it 30 minutes later', '2027-01-02', '08:30'],
    ['ek ghanta late kar do', '2027-01-02', '09:00'],
    ['aadha ghanta pehle kar do', '2027-01-02', '07:30'],
    ['derh ghanta baad kar dein', '2027-01-02', '09:30'],
    ['can you make it 1.5 hours earlier?', '2027-01-02', '06:30'],
    ['10 hours earlier', tomorrow, '22:00'],
    ['on sunday and one hour later', '2027-01-03', '09:00'],
  ];
  for (const [words, date, time] of shifts) {
    assert.deepEqual(checkTime([words], { date, time }, now, { booked }), { ok: true, isFromNow: false }, words);
    // any other time is refused, and the AI hears the right one
    assert.deepEqual(checkTime([words], { date, time: '12:00' }, now, { booked }), { ok: false, problem: 'WRONG_TIME', said: `${date} ${time}` }, words);
  }
  // but these count from now
  assert.equal(checkTime(['make it in one hour'], { date: today, time: '16:00' }, now, { booked }).ok, true);
  assert.equal(checkTime(['abhi kar do'], { date: today, time: '15:15' }, now, { booked }).ok, true);
  // and without a booked ride "earlier" says nothing about the time
  assert.equal(check('one hour earlier', today, '16:00'), 'NO_TIME');
});

test('from now', () => {
  assert.equal(check('ride in 30 minutes from G-11', today, '15:30'), 'ok');
  assert.equal(check('aadhe ghante mein gari chahiye', today, '15:30'), 'ok');
  assert.equal(check('2 ghante baad F-8 se', today, '17:00'), 'ok');
  assert.equal(check('abhi chahiye G-11 se', today, '15:15'), 'ok');
  assert.equal(check('I need a ride now', today, '19:00'), 'WRONG_TIME');
});

test('an arrival time is not a pickup time', () => {
  assert.equal(check('the ride should be at 9 am tomorrow', tomorrow, '09:00'), 'ok');
  assert.equal(check('I must be at COMSATS by 9 am tomorrow', tomorrow, '09:00'), 'ARRIVAL_TIME');
  assert.equal(check('I have to reach COMSATS at 9 am tomorrow', tomorrow, '09:00'), 'ARRIVAL_TIME');
  assert.equal(check('kal subah 9 baje university pohanchna hai', tomorrow, '09:00'), 'ARRIVAL_TIME');
  assert.equal(check(['kal subah 9 baje pohanchna hai', 'pick me up at 8:15 AM'], tomorrow, '08:15'), 'ok');
});
