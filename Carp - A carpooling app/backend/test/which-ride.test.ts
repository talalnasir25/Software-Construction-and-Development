// Which of the booked rides does the rider mean? No AI and no database needed for these tests.

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { routeText } from '../src/ai/phrases.ts';
import { rideMeant, withoutDescription } from '../src/ai/which-ride.ts';
import type { SearchablePlace } from '../src/locations/search.ts';
import type { Ride } from '../src/rides/rides.ts';

const file = join(import.meta.dirname, '..', 'db', 'seed', 'locations.json');
const places: SearchablePlace[] = JSON.parse(readFileSync(file, 'utf8')).map((place: object, i: number) => ({ id: i + 1, ...place }));
const place = (name: string) => places.find((one) => one.name === name)!;
const ride = (id: number, pickup: string, dropoff: string, at: string) =>
  ({ id, pickup: place(pickup), dropoff: place(dropoff), pickupAt: new Date(`${at}:00+05:00`) }) as Partial<Ride> as Ride;

// It is Thursday, 31 December 2026, 3:00 PM in Islamabad. The mosque was booked last.
const now = new Date('2026-12-31T15:00:00+05:00');
const comsats = ride(1, 'G-11 Markaz', 'COMSATS University', '2027-01-01T08:00');
const mosque = ride(2, 'F-7 Markaz', 'Faisal Mosque', '2027-01-01T17:00');

const buttonsOf = (one: Ride) => [routeText(one, 'english'), routeText(one, 'urdu')];
const meant = (wish: 'change' | 'cancel', words: string | string[], rides = [comsats, mosque], lastRideId: number | null = 2, isListShown = false) =>
  rideMeant(wish, [words].flat(), { rides, lastRideId, isListShown, buttonsOf, places, now });

/** Every line has the ride that is meant, or null if the rider has to be asked. */
function checkAll(wish: 'change' | 'cancel', cases: [string | string[], Ride | null][]) {
  for (const [words, expected] of cases) assert.equal(meant(wish, words)?.id, expected?.id, `${words}`);
}

test('cancelling: the words name one of two rides', () => {
  checkAll('cancel', [
    ['cancel the COMSATS one', comsats],
    ['cancel my comsts ride please', comsats],
    ['comsats wali ride cancel kar do', comsats],
    ['cancel G-11 to COMSATS', comsats],
    ['cancel the ride to faisal mosque', mosque],
    ['cancel the mosque one', mosque],
    ['masjid wali cancel kar do', mosque],
    ['cancel my university ride', comsats],
    ['cancel the 8 am ride', comsats],
    ['cancel my ride at 5 pm', mosque],
    ['cancel the one at 5', mosque],
    ['8 baje wali cancel kar do', comsats],
    ['subah wali ride cancel kar do', comsats],
    ['cancel my evening ride', mosque],
    ['shaam wali cancel kr dein', mosque],
    ["I don't need the COMSATS ride any more", comsats],
    ['comsats wali nahi chahiye, cancel', comsats],
    [['cancel my ride', 'the 8 am one'], comsats],
    [["i don't need the comsats ride any more", 'yes'], comsats],
  ]);
});

test('cancelling: "it" is the ride that was booked last', () => {
  checkAll('cancel', [
    ['cancel it', mosque],
    ['cancel', mosque],
    ['cancel kar do', mosque],
    ['cancel it now', mosque],
    ["cancel it, I'll take the bus", mosque],
    ["cancel it, I'll go on saturday", mosque],
    ['cancel this ride', mosque],
    ['is ride ko cancel karo', mosque],
    ['cancel the last one', mosque],
    [['how much is a ride to Saddar?', 'cancel it'], mosque],
    [['how much is a ride to COMSATS?', 'cancel it'], mosque],
    ['I booked a ride by mistake, cancel it', mosque],
  ]);
});

test('cancelling: if it is not clear, the rider is asked', () => {
  checkAll('cancel', [
    ['cancel my ride', null],
    ['cancel a ride', null],
    ['ride cancel kar do', null],
    ['cancel both', null],
    ['cancel all my rides', null],
    ['pehli wali cancel kar do', null],
    ['cancel the other one', null],
    ['cancel the first ride', null],
    ["cancel tomorrow's ride", null], // both are tomorrow
    ['cancel the one to Saddar', null], // there is none
    ['cancel the 9 am ride', null],
    ['cancel the markaz one', null], // both start at one
    ['not the COMSATS one, cancel the other', null],
    ['cancel everything except comsats', null],
    ['comsats wali nahi, dusri cancel karo', null],
    ["cancel it, I'll go at 8 am with a friend", null], // "it", but the words fit the other ride
  ]);
  assert.equal(meant('cancel', 'cancel it', [comsats, mosque], null), null, 'a new chat has no last ride');
});

test('sub-sectors and phases: "G-11" also means G-11/2, but Askari 1 is not Askari 14', () => {
  const rides = [
    ride(1, 'G-11/2', 'COMSATS University', '2027-01-01T08:00'),
    ride(2, 'Askari 14', 'Faisal Mosque', '2027-01-01T17:00'),
    ride(3, 'Askari 1', 'NUST', '2027-01-02T09:00'),
  ];
  const cases: [string, number | undefined][] = [
    ['cancel the G-11 ride', 1],
    ['cancel the g11/2 one', 1],
    ['cancel the g11/3 one', undefined],
    ['askari 14 wali cancel kar do', 2],
    ['cancel the askari 1 ride', 3],
    ['cancel the askari ride', undefined],
  ];
  for (const [words, id] of cases) assert.equal(meant('cancel', words, rides)?.id, id, words);
});

test('changing: the words name one of two rides', () => {
  checkAll('change', [
    ['change the COMSATS ride to 9 am', comsats],
    ['comsats wali ride subah 9 baje kar do', comsats],
    ['G-11 se COMSATS wali ride 9 baje kar do', comsats],
    ['move the 8 am ride to 9 am', comsats],
    ['make my 8 am ride 9 am', comsats],
    ['8 baje wali ride 9 baje kar do', comsats],
    ['subah wali 9 baje kar do', comsats],
    ['make the comsats one 9 am', comsats],
    ['I want 9 am for the COMSATS ride', comsats],
    ['make it 9 am, the comsats one', comsats],
    ['the morning ride is for 2 people', comsats],
    ['change the ride from G-11 to COMSATS to 9 am', comsats],
    ['change my ride from F-7 to faisal mosque to 6 pm', mosque],
    ['change the faisal mosque ride to 6 pm', mosque],
    ['make the mosque ride for 4 people', mosque],
    ['shaam wali ride 6 baje kar do', mosque],
    [['change the COMSATS ride to 9', '9:00 AM'], comsats],
    [['change my ride to 9 am', 'the 8 am one'], comsats],
    [['i want to change the comsats ride', 'make it 9 am'], comsats],
    [['change my ride to 9', routeText(comsats, 'urdu'), '9:00 AM'], comsats], // a button was pressed
  ]);
});

test('changing: without a name it is the ride that was booked last', () => {
  checkAll('change', [
    ['make it 6 pm', mosque],
    ['6 baje kar do', mosque],
    ['make it 8 am', mosque], // the new time, not the ride at 8 am
    ['one hour later please', mosque],
    ['ek ghanta late kar do', mosque],
    ['make it at one', mosque],
    ['we are 3 people', mosque],
    ['drop me at Centaurus instead', mosque],
    ['actually drop me at COMSATS', mosque],
    ['make it a 6 pm ride', mosque],
    ['change this ride to 6 pm', mosque],
    ['is ride ko 6 baje kar do', mosque],
    [['how much is a ride to COMSATS?', 'make it 6 pm'], mosque],
    [['how much is G-11 to COMSATS?', 'make it 6 pm'], mosque],
    ['make it next friday', mosque],
  ]);
});

test('changing: if it is not clear, the rider is asked', () => {
  checkAll('change', [
    ['change my ride to 9 am', null],
    ['I want to change the time of a ride', null],
    ['ek ride ka time badalna hai', null],
    ['change the ride from COMSATS to G-11 to 9 am', null], // that is the other direction
    ['the first ride should be at 9 am', null],
    ['pehli wali 9 baje kar do', null],
    ['change the other one to 9 am', null],
    ['change the NUST ride to 9 am', null], // there is none
    ['not the comsats one, make the other 9 am', null],
  ]);
});

test('"the first one" is clear right after the list of rides', () => {
  const afterList = (words: string | string[]) => meant('cancel', words, [comsats, mosque], 2, true)?.id;
  for (const words of ['cancel the first one', 'pehli wali cancel kar do', 'cancel the 1st ride please']) assert.equal(afterList(words), comsats.id, words);
  for (const words of ['cancel the second one', 'dusri ride cancel karo']) assert.equal(afterList(words), mosque.id, words);
  for (const words of ['cancel the third one', 'wait a second, cancel my ride', 'not the first one', 'cancel everything except the first one', 'cancel both']) assert.equal(afterList(words), undefined, words);
  assert.equal(afterList(['the first one', 'cancel my ride']), undefined, 'that was said before the list');
});

test('with one ride there is nothing to choose, unless the words name another one', () => {
  for (const words of ['cancel my ride', 'cancel it', 'cancel the first one', 'nahi rehne do, cancel', "cancel it, I'll go on saturday"]) assert.equal(meant('cancel', words, [comsats]), comsats, words);
  for (const words of ['change my ride to 9 am', 'pehli wali 9 baje kar do', 'sorry, not tomorrow, the day after tomorrow']) assert.equal(meant('change', words, [comsats]), comsats, words);
  for (const words of ['cancel my ride to Saddar', 'cancel the 9 am ride']) assert.equal(meant('cancel', words, [comsats]), null, words);
  assert.equal(meant('change', 'change the NUST ride to 9 am', [comsats]), null);
});

test('a ride there and a ride back', () => {
  const back = ride(3, 'COMSATS University', 'G-11 Markaz', '2027-01-01T17:00');
  const both = [comsats, back];
  assert.equal(meant('cancel', 'cancel the comsats ride', both, 3), null, 'both have COMSATS');
  assert.equal(meant('cancel', 'cancel the morning one', both, 3), comsats);
  assert.equal(meant('change', 'drop me at G-10 instead', both, 3), back);
  assert.equal(meant('change', 'move the 5 pm ride to 6 pm', both, 3), back);
});

test('the words for the old ride are no new details', () => {
  const cases: [string, string][] = [
    ['move the 8 am ride to 9 am', 'move the ride to 9 am'],
    ['change the COMSATS ride to 9 am', 'change the ride to 9 am'],
    ['G-11 se COMSATS wali ride 9 baje kar do', ' wali ride 9 baje kar do'],
    ['subah wali 9 baje kar do', 'subah wali 9 baje kar do'], // so it is 9 in the morning
    ['make it 9 am', 'make it 9 am'],
    ['drop me at COMSATS', 'drop me at COMSATS'],
  ];
  for (const [message, expected] of cases) assert.equal(withoutDescription(message, places), expected, message);
});
