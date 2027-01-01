// Which button does a typed answer mean? No AI and no database needed for these tests.

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { buttonMeant } from '../src/ai/buttons.ts';
import { cancelButton, routeText } from '../src/ai/phrases.ts';
import { clockIn, islamabadClock } from '../src/ai/time-check.ts';
import type { SearchablePlace } from '../src/locations/search.ts';
import type { Ride } from '../src/rides/rides.ts';

const file = join(import.meta.dirname, '..', 'db', 'seed', 'locations.json');
const places: SearchablePlace[] = JSON.parse(readFileSync(file, 'utf8')).map((place: object, i: number) => ({ id: i + 1, ...place }));

// It is Thursday, 31 December 2026, 3:00 PM in Islamabad. So tomorrow is Friday, 1 January 2027.
const now = new Date('2026-12-31T15:00:00+05:00');

/** Every line has the words of the rider and the number of the button that is meant, or null. */
function checkAll(buttons: string[], cases: [string, number | null][]) {
  for (const [words, index] of cases) assert.equal(buttonMeant(words, buttons, places, now), index === null ? undefined : buttons[index], words);
}

test('AM or PM', () => {
  checkAll(['8:00 AM', '8:00 PM'], [
    ['8:00 AM', 0],
    ['8 pm', 1],
    ['am', 0],
    ['pm please', 1],
    ['subah', 0],
    ['raat ko', 1],
    ["it's in the evening please", 1],
    // not one of the buttons, both of them, or more than that
    ['9 am', null],
    ['8', null],
    ['yes', null],
    ['kal subah', null],
    ['8 am from G-10', null],
    ['8 am for 3 people', null],
    ['no, 8 am is too early', null],
  ]);
  checkAll(['12:00 AM', '12:00 PM'], [
    ['12 pm', 1],
    ['shaam', null],
  ]);
});

test('which day', () => {
  checkAll(['Aaj', 'Kal'], [
    ['kal', 1],
    ['tomorrow', 1],
    ['aaj hi', 0],
    ['kal bhai', 1],
    ['friday', 1],
    ['saturday', null],
  ]);
  checkAll(['Tomorrow 9:00 AM'], [
    ['yes please', 0],
    ['haan kar do', 0],
    ['tomorrow', 0],
    ['in one hour', null],
    ['tomorrow 9 pm', null],
    ['no', null],
  ]);
});

test('which ride', () => {
  const buttons = [
    'Cancel G-11 Markaz to COMSATS University, tomorrow (Fri 1 Jan) at 8:00 AM',
    'Cancel F-7 Markaz to Islamabad International Airport, tomorrow (Fri 1 Jan) at 5:30 PM (Rs 50)',
    'Cancel G-11 Markaz to Faisal Mosque, Sat 2 Jan at 5:00 PM',
  ];
  checkAll(buttons, [
    ['the airport one', 1],
    ['airport wali', 1],
    ['comsats', 0],
    ['the one to faisal mosque', 2],
    ['the mosque one', 2],
    ['cancel the university one', 0],
    ['markaz', null],
    ['G-11 se COMSATS', 0],
    ['8 am', 0],
    ['the 5:30 pm ride please', 1],
    ['subah wali', 0],
    ['saturday', 2],
    ['the first one', 0],
    ['pehli wali', 0],
    ['pehli wali le lo', 0],
    ["I'll take the second one", 1],
    ['dusri wali cancel kar do', 1],
    ['the third one', 2],
    // several rides, none of them, or more than that
    ['the g-11 one', null],
    ['tomorrow', null],
    ['shaam wali', null],
    ['the NUST one', null],
    ['yes', null],
    ['the airport one is fine', null],
    ['what does the airport one cost', null],
    ['not the airport one', null],
    ['not the first one', null],
    ['keep the airport one', null],
    ['the airport one for 3 people', null],
    ['first tell me the price', null],
    ['', null],
  ]);
  checkAll(buttons.slice(0, 2), [['the third one', null]]);
  checkAll([], [['8 am', null], ['yes', null], ['the first one', null]]);
});

test('which place', () => {
  checkAll(['G-11 Markaz', 'G-13 Markaz'], [
    ['g11', 0],
    ['G 13 markaz please', 1],
    ['g-1', null],
    ['F-10', null],
  ]);
});

test('which phase', () => {
  const askari = Array.from({ length: 14 }, (_, i) => `Askari ${i + 1}`);
  checkAll(askari, [
    ['14', 13],
    ['askari 1', 0],
    ['wo 14 wali', 13],
    ['number 4 please', 3],
    ['the first one', 0],
    ['14 nahi', null],
    ['15', null],
    ['4 baje', null],
    ['askari', null],
  ]);
  checkAll(['Bahria Town Phase 7', 'Bahria Town Phase 8'], [
    ['phase 8', 1],
    ['bahria phase 7', 0],
    ['8 pm', null],
    ['7 or 8', null],
  ]);
});

test('the time in every button can be read, whatever the places are called', () => {
  const pickupAt = new Date('2027-01-02T17:30:00+05:00');
  for (const pickup of places) {
    const ride = { pickup, dropoff: places[0]!, pickupAt } as Partial<Ride> as Ride;
    for (const text of [routeText(ride, 'english'), routeText(ride, 'urdu'), cancelButton(ride, 50, 'english')]) {
      assert.deepEqual(clockIn(text, now), islamabadClock(pickupAt), text);
    }
  }
});
