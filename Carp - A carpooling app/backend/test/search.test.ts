import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { isMentioned, placesIn } from '../src/ai/places-said.ts';
import { identifyPlace, normalize, searchPlaces, type SearchablePlace } from '../src/locations/search.ts';

const file = join(import.meta.dirname, '..', 'db', 'seed', 'locations.json');
const places: SearchablePlace[] = JSON.parse(readFileSync(file, 'utf8')).map((place: object, i: number) => ({ id: i + 1, ...place }));

/** "found: G-11 Markaz", "several: A | B" or "not_found: A" */
function look(text: string): string {
  const answer = identifyPlace(text, places);
  if (answer.status === 'found') return `found: ${answer.place.name}`;
  const list = answer.status === 'several' ? answer.places : answer.closest;
  return `${answer.status}: ${list.map((place) => place.name).join(' | ')}`;
}

/** "Askari 1 | Askari 2 | Askari 3" */
const upTo = (last: number, name: string) => Array.from({ length: last }, (_, i) => `${name} ${i + 1}`).join(' | ');

test('sectors are read in every way people write them', () => {
  assert.equal(normalize('G 11/4 Markaz!'), 'g-11/4 markaz');
  for (const text of ['g11', 'G-11', 'g 11', 'g11 markaz', 'G-11 Markaz', 'sector g-11 islamabad', 'g11 main']) {
    assert.equal(look(text), 'found: G-11 Markaz', text);
  }
  for (const text of ['I-8/3', 'i8/3', 'I 8/3', 'i-8 / 3', 'I8-3', 'i-8-3', 'sector I-8/3 islamabad', 'House 12, Street 5, I-8/3']) {
    assert.equal(look(text), 'found: I-8/3', text);
  }
  assert.equal(look('g-11/7'), 'not_found: G-11 Markaz | G-11/1 | G-11/2 | G-11/3 | G-11/4');
  assert.equal(look('i8'), 'found: I-8 Markaz');
  assert.equal(look('f10'), 'found: F-10 Markaz');
  assert.equal(look('f8 markaz'), 'found: F-8 Markaz');
  assert.equal(look('g9'), 'found: G-9 Markaz (Karachi Company)');
  assert.equal(look('h-12'), 'found: NUST');
});

test('every place is found by its own name and nicknames', () => {
  for (const place of places) {
    for (const name of [place.name, ...place.aliases]) assert.equal(look(name), `found: ${place.name}`, name);
    assert.equal(searchPlaces(place.name, places)[0]!.place.name, place.name, 'on top of the list in the app');
  }
});

test('phases and other numbers are never mixed up', () => {
  const cases: Record<string, string> = {
    'askari 1': 'found: Askari 1',
    askari14: 'found: Askari 14',
    'Askari ten': 'found: Askari 10',
    'askari 15': 'not_found: Askari 14 | Askari 13',
    'dha 5': 'found: DHA Phase 5',
    'Defence Ph-II': 'found: DHA Phase 2',
    'chaklala scheme III': 'found: Chaklala Scheme 3',
    'ghouri town phase 5': 'found: Ghauri Town Phase 5',
    'ghouri town phase 4': 'several: Ghauri Town Phase 4A | Ghauri Town Phase 4B | Ghauri Town Phase 4C',
    // the number counts, also after a nickname or a typo of the society
    'ghauri 5': 'found: Ghauri Town Phase 5',
    'ghuari 4': 'several: Ghauri Town Phase 4A | Ghauri Town Phase 4B | Ghauri Town Phase 4C',
    'gulrez phase 3': 'found: Gulraiz Phase 3',
    'gulaiz 5': 'found: Gulraiz Phase 5',
    'gulraiz colony phase 6': 'found: Gulraiz Phase 6',
    'airport housing scheme sector 2': 'found: Airport Housing Society Sector 2',
    'airport society 3': 'found: Airport Housing Society Sector 3',
    // without a number it is the whole society
    'ghuari town': 'found: Ghauri Town',
    gulaiz: 'found: Gulraiz',
  };
  for (const [text, answer] of Object.entries(cases)) assert.equal(look(text), answer, text);
  assert.match(look('gulraiz phase 9'), /^not_found: /);
});

test('the list in the app is in a useful order', () => {
  const list = (text: string) => searchPlaces(text, places, 30).map((match) => match.place.name).join(' | ');
  assert.equal(list('i-8'), 'I-8 Markaz | I-8/1 | I-8/2 | I-8/3 | I-8/4');
  assert.equal(list('askari'), upTo(14, 'Askari'));
  assert.ok(list('dha').startsWith(upTo(5, 'DHA Phase')), `${list('dha')}`);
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
  assert.equal(look('askari'), `several: ${upTo(14, 'Askari')}`);
  assert.equal(look('dha'), `several: ${upTo(5, 'DHA Phase')} | DHA Valley`);
  assert.ok(look('bahria town').endsWith(upTo(8, 'Bahria Town Phase')), look('bahria town'));
  assert.match(look('bahria'), /^several: /);
  assert.match(look('hospital'), /^several: /);
  assert.match(look('university'), /^several: /);
  assert.match(look('mall'), /^several: /);
});

test('unknown places are not found, with near ones for a missing sector', () => {
  assert.equal(look('f-12'), 'not_found: F-11 Markaz | F-10 Markaz');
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
  assert.deepEqual(said('com sats se blu area'), ['Blue Area', 'COMSATS University']);
  assert.deepEqual(said('sadiqabad to i8/3'), ['I-8/3', 'Sadiqabad'], 'a right name is no typo of Faizabad');
  assert.deepEqual(said('from askari 14 to g-11/2'), ['G-11/2', 'Askari 14']);
  // everyday words that look a little like a place: Tarlai Kalan, Shah Faisal Mosque, Bara Kahu, Parliament House
  for (const text of ['kal sham 5 baje', 'kahan jana hai bhai, batao', 'from my house to a hotel', 'koi gari chahiye, saath log hain', 'bahria']) {
    assert.deepEqual(said(text), [], text);
  }
  // numbers that belong to something else, and Tuesday, which is no Dhoke Gangal
  for (const text of ['askari 3 log', 'dha 5 pm', 'askari, 8 baje', 'mangal ko jana hai, Allah hafiz', 'a silver car for my family']) {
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
    'askari 10 se I-8/3 jana hai, 3 log': 'Askari 10, I-8/3',
    'from askari 15 to dha 5 pm': 'askari 15, dha',
    'mangal ko airport housing society se pwd': 'Airport Housing Society, PWD Housing Society',
    'gulrez phase 3 se airport society sector 2 jana hai': 'Gulraiz Phase 3, Airport Housing Society Sector 2',
    'from gulaiz 5 to dha phase 2 sector 3': 'Gulraiz Phase 5, DHA Phase 2',
    'gulraiz 5 pm, ghauri 4 jana hai': 'Gulraiz, ghauri 4',
    'faisal mosque 5 baje, ghauri town 2 log': 'Faisal Mosque, Ghauri Town',
  };
  for (const [text, names] of Object.entries(cases)) assert.equal(placesIn(text, places).join(', '), names, text);
});
