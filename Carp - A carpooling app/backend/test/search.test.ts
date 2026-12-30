import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { identifyPlace, isMentioned, normalize, placesIn, type SearchablePlace } from '../src/locations/search.ts';

const file = join(import.meta.dirname, '..', 'db', 'seed', 'locations.json');
const places: SearchablePlace[] = JSON.parse(readFileSync(file, 'utf8')).map((place: object, i: number) => ({ id: i + 1, ...place }));

/** "found: G-11 Markaz", "several: A | B" or "not_found: A" */
function look(text: string): string {
  const answer = identifyPlace(text, places);
  if (answer.status === 'found') return `found: ${answer.place.name}`;
  const list = answer.status === 'several' ? answer.places : answer.closest;
  return `${answer.status}: ${list.map((place) => place.name).join(' | ')}`;
}

test('sectors are read in every way people write them', () => {
  assert.equal(normalize('G 11/4 Markaz!'), 'g-11 markaz');
  for (const text of ['g11', 'G-11', 'g 11', 'G-11/4', 'g11 markaz', 'G-11 Markaz', 'sector g-11 islamabad', 'g11 main']) {
    assert.equal(look(text), 'found: G-11 Markaz', text);
  }
  assert.equal(look('i8'), 'found: I-8 Markaz');
  assert.equal(look('f10'), 'found: F-10 Markaz');
  assert.equal(look('f8 markaz'), 'found: F-8 Markaz');
  assert.equal(look('g9'), 'found: G-9 Markaz (Karachi Company)');
  assert.equal(look('h-12'), 'found: NUST');
});

test('every place is found by its own name and nicknames', () => {
  for (const place of places) {
    for (const name of [place.name, ...place.aliases, place.name.toUpperCase()]) {
      assert.equal(look(name), `found: ${place.name}`, name);
    }
  }
});

test('typos and nicknames are understood', () => {
  const cases: Record<string, string> = {
    comsats: 'COMSATS University',
    comsts: 'COMSATS University',
    cmosats: 'COMSATS University',
    'comsats uni': 'COMSATS University',
    'comsats university park road': 'COMSATS University',
    'faisal masjid': 'Faisal Mosque',
    'fasial mosque': 'Faisal Mosque',
    'faisl mosq': 'Faisal Mosque',
    centaurs: 'Centaurus Mall',
    'centaurus mall': 'Centaurus Mall',
    bluearea: 'Blue Area',
    'blu area': 'Blue Area',
    faizabd: 'Faizabad',
    airport: 'Islamabad International Airport',
    'islamabad airprt': 'Islamabad International Airport',
    'pims hospital g-8': 'PIMS Hospital',
    'shifa h-8': 'Shifa International Hospital',
    saddr: 'Saddar',
    'raja bazar': 'Raja Bazaar',
    'nust h-12': 'NUST',
    bharakahu: 'Bhara Kahu',
    'bahria town phase 7': 'Bahria Town Phase 7',
    'bahria phase 8': 'Bahria Town Phase 8',
    'karachi company': 'G-9 Markaz (Karachi Company)',
    'karachi compny': 'G-9 Markaz (Karachi Company)',
  };
  for (const [text, name] of Object.entries(cases)) assert.equal(look(text), `found: ${name}`, text);
});

test('unclear places are never guessed', () => {
  assert.equal(look('bahria town'), 'several: Bahria Town Phase 4 | Bahria Town Phase 7 | Bahria Town Phase 8');
  assert.match(look('bahria'), /^several: .*Bahria University/);
  assert.match(look('hospital'), /^several: /);
  assert.match(look('university'), /^several: /);
  assert.match(look('mall'), /^several: /);
});

test('unknown places are not found, with near ones for a missing sector', () => {
  assert.equal(look('g-12'), 'not_found: G-11 Markaz | G-13');
  for (const text of ['karachi', 'lahore', 'murree', 'faisalabad', 'pindi', 'islamabad', 'ghar', 'my home', 'xyz', '', '???', 'asdfgh']) {
    assert.match(look(text), /^not_found: /, `${text} -> ${look(text)}`);
  }
  for (const text of ['g-111', 'g-99', 'phase 9']) assert.doesNotMatch(look(text), /^found: /, text);
});

/** The places that someone really said, as the AI agent checks it. */
const said = (text: string) => places.filter((place) => isMentioned(place, text, places)).map((place) => place.name);

test('only places that were really said count as said', () => {
  assert.deepEqual(said('kal subah 8 baje g 11 se comsts jana hai'), ['G-11 Markaz', 'COMSATS University']);
  assert.deepEqual(said('fasial masjid to bahria phase 7'), ['Faisal Mosque', 'Bahria Town Phase 7']);
  // everyday words that look a little like a place: Tarlai Kalan, Shah Faisal Mosque, Bara Kahu, Parliament House
  for (const text of ['kal sham 5 baje', 'kahan jana hai bhai, batao', 'from my house to a hotel', 'koi gari chahiye, saath log hain', 'bahria']) {
    assert.deepEqual(said(text), [], text);
  }
});

test('finds the places that a message names, in the right order', () => {
  const cases: Record<string, string> = {
    'kl subha 7 bjy faizabad say cmsats jana h': 'Faizabad, COMSATS University',
    'COMSATS jana hai kal subah 9 baje, g 11 se pick kar lena': 'COMSATS University, G-11 Markaz',
    'ride from Bahria Town to NUST tomorrow 8 am': 'bahria town, NUST',
    'mujhe kal sham 5 baje comsats jana hai': 'COMSATS University',
    'ride from home to COMSATS tomorrow 8 am': 'COMSATS University',
    'book me a ride please': '',
  };
  for (const [text, names] of Object.entries(cases)) assert.equal(placesIn(text, places).join(', '), names, text);
});
