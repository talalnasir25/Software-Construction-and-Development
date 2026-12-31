// Finds a place from what people really type: "g11", "i8-3", "comsts", "faisal masjid".
// Letters may contain typos. Numbers may not: G-10 is never a typo of G-11.

export interface Place {
  id: number;
  name: string;
  area: string;
  city: string;
}

export interface SearchablePlace extends Place {
  aliases: string[];
}

export interface PlaceMatch {
  place: Place;
  score: number; // 0 to 100
}

const plain = ({ id, name, area, city }: Place): Place => ({ id, name, area, city });

const { compare } = new Intl.Collator('en', { numeric: true });
/** F-6 comes before F-10, and Askari 2 before Askari 14. */
export const byName = (a: Place, b: Place): number => compare(a.name, b.name);

// ------------------------------------------------------------- One spelling

/** "O'clock" in Roman Urdu, in the spellings that riders use. */
export const baje = 'baje|bajey|bajay|bajy|bjay|bajai|bje|bjy|baj|oclock';
const isTime = new RegExp(`^ ?(?:[ap]m|${baje})\\b`);

// g11, g-11 or g 11, and with a sub-sector: g11/4, g-11 / 4 or g11-4
const sectorForms = /\b([b-i])( ?[-–] ?| )?(\d{1,2})(?![\d:])(?: ?\/ ?(\d{1,2})(?!\d)|[-–]([1-9])(?![\d:]))?/g;

function toSector(match: string, letter: string, gap: string, number: string, slash: string | undefined, dash: string | undefined, start: number, text: string): string {
  if (isTime.test(text.slice(start + match.length)) && !slash) {
    if (dash) return ` ${letter}_${number} ${dash}`; // "g11-4 baje" is G-11 at 4
    if (gap === ' ') return match; // "can i 8 baje"
  }
  const part = slash ?? dash;
  return ` ${letter}_${number}${part ? `|${part}` : ''} `; // with signs that nobody types, see below
}

const numberWords = [
  ['one'], ['two', 'ii'], ['three', 'iii'], ['four', 'iv'], ['five', 'v'], ['six', 'vi'], ['seven', 'vii'], ['eight', 'viii'], ['nine', 'ix'],
  ['ten', 'x'], ['eleven', 'xi'], ['twelve', 'xii'], ['thirteen', 'xiii'], ['fourteen', 'xiv'],
];
const numberedWords = new RegExp(String.raw`\b(phase|scheme|askari|dha) (${numberWords.flat().join('|')})\b`, 'g');

/** "G 11/4 Markaz!" becomes "g-11/4 markaz", and "Defence Ph-II" becomes "dha phase 2". */
export function normalize(text: string): string {
  return text
    .toLowerCase()
    .normalize('NFKD')
    .replace(/[_|]/g, ' ')
    .replace(sectorForms, toSector)
    .replace(/(\d)\.(\d\d)(?!\d)/g, '$1:$2') // 8.30 and 8:30 stay one word, so they are never the 8 of Askari 8
    .replace(/[^a-z0-9:_|]+|(?<!\d):|:(?!\d\d)/g, ' ')
    .replace(/\b([a-z]{2,})(?=\d)/g, '$1 ') // askari14
    .replace(/(\d)(?=(?:se|say|ko|to|tak|ke|ka|ki)\b)/g, '$1 ') // 14se
    .replace(/\bph\b/g, 'phase')
    .replace(/\bdefen[cs]e\b/g, 'dha')
    .replace(/\b(?:ghouri|ghori|gauri)\b/g, 'ghauri')
    .replace(/\bgulr(?:ez|aze|eiz|iaz)\b/g, 'gulraiz')
    .replace(/\bdhok\b/g, 'dhoke')
    .replace(numberedWords, (_match, word: string, number: string) => `${word} ${numberWords.findIndex((words) => words.includes(number)) + 1}`)
    .replace(/_/g, '-')
    .replace(/\|/g, '/')
    .replace(/\s+/g, ' ')
    .trim();
}

// The names in the list are needed again and again, so each one is only normalized once.
const normalized = new Map<string, string>();
function knownName(name: string): string {
  let result = normalized.get(name);
  if (result === undefined) normalized.set(name, (result = normalize(name)));
  return result;
}
/** The name and the nicknames of a place, normalized. */
export const namesOf = (place: SearchablePlace): string[] => [place.name, ...place.aliases].map(knownName);

export const isSector = (word: string): boolean => /^[b-i]-\d{1,2}$/.test(word); // g-11
export const isSubSector = (word: string): boolean => /^[b-i]-\d{1,2}\/\d{1,2}$/.test(word); // g-11/4
export const hasNumber = (word: string): boolean => /\d/.test(word);

/** "askari" for Askari 14, "bahria town" for its phases, and "g-11" for G-11 Markaz and G-11/2. */
function familyName(place: Place): string {
  const name = knownName(place.name);
  const [first = ''] = name.split(/[ /]/);
  return isSector(first) ? first : name.replace(/(?: (?:phase|scheme|sector))? \d{1,2}[a-c]?$/, '');
}

/** The places that differ only in their number. */
export const familyOf = (place: Place, places: SearchablePlace[]): SearchablePlace[] =>
  places.filter((other) => familyName(other) === familyName(place));

// ------------------------------------------------------------ Special words

// Words that say nothing about which place is meant.
export const fillers = new Set(
  'islamabad isb rawalpindi pindi rwp pakistan sector area near nazdeek ke ka ki paas pas se tak the in at of main mein wala wali'.split(' '),
);
const sectorWords = new Set(['markaz', 'market', 'chowk', 'bazar', 'bazaar', 'center', 'centre']);
// Other cities, and words like "home". Alone they never mean one of our places.
const notOurPlaces = new Set(
  ('karachi lahore peshawar murree multan faisalabad quetta taxila attock wah gujranwala sialkot abbottabad jhelum hyderabad swat ' +
    'ghar home house office daftar hostel yahan here wahan there my mera mere meri').split(' '),
);
// "My house" or "a silver car" is no place that we know, even if only one of our places has that word.
export const generalWords = new Set(
  // kinds of places
  ('house home housing ghar park garden gardens bagh mosque masjid village society colony scheme hotel station stadium university uni institute ' +
    'hospital clinic mall museum town city phase zone valley hills villas camp complex cantt cantonment mohalla market markaz bazar bazaar ' +
    'mandi center centre chowk mor mod more morr road avenue highway interchange bridge pul phatak point stop adda terminal bus train railway ' +
    // other everyday words in the names, like in "Holy Family Hospital" or "Shah Allah Ditta"
    'agriculture air allah and bara blue capital civil combined company cricket doctors family food foundation fruit general gold greens ' +
    'international kahan kala khana lal lines media military model modern muslim national new number old open pani police raja range red river ' +
    'sabzi silver sir sixth smart super thanda top view women ' +
    // and words that only look like a name: "mangal" is Tuesday and no typo of Dhoke Gangal
    'bangla church dawat doctor document documents found garam green mangal mareez moment parking patient payment rasta safar shall share shift ' +
    'shukriya teach tenth wapis').split(' '),
);

// "House 12, Street 5, I-8/3": only the last part is a place on our list.
const address = /\b(?:(?:house|makan|flat|apartment|plot|shop|floor|block|street|st|gali|lane)(?: (?:no|number))? (?:\d{1,4}[a-z]?|[a-z])|sector [a-z])(?!\S)/g;
const withoutAddress = (text: string): string => text.replace(address, '').replace(/\s+/g, ' ').trim() || text;

// ------------------------------------------------------------- Similar words

/** Number of typing mistakes between two words. Two swapped letters count as one. */
function typos(a: string, b: string): number {
  const rows = Array.from({ length: a.length + 1 }, (_, i) => [i, ...Array<number>(b.length).fill(0)]);
  for (let j = 0; j <= b.length; j++) rows[0]![j] = j;
  for (let i = 1; i <= a.length; i++) {
    for (let j = 1; j <= b.length; j++) {
      const same = a[i - 1] === b[j - 1] ? 0 : 1;
      let best = Math.min(rows[i - 1]![j]! + 1, rows[i]![j - 1]! + 1, rows[i - 1]![j - 1]! + same);
      if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) best = Math.min(best, rows[i - 2]![j - 2]! + 1);
      rows[i]![j] = best;
    }
  }
  return rows[a.length]![b.length]!;
}

export const similarity = (a: string, b: string): number => 1 - typos(a, b) / Math.max(a.length, b.length);

/** How alike two words are, from 0 to 1. */
export function alike(typed: string, known: string): number {
  if (typed === known) return 1;
  if (/^\d+$/.test(typed) && /^\d+[a-c]$/.test(known) && known.startsWith(typed)) return 0.9; // "phase 4" can be 4A or 4B
  if (hasNumber(typed) || hasNumber(known) || typed.length < 3) return 0;
  if (known.startsWith(typed)) return 0.9;
  const least = typed[0] === known[0] ? 0.6 : 0.75;
  const [shorter, longer] = [typed.length, known.length].sort((a, b) => a - b) as [number, number];
  if (shorter / longer < least) return 0; // saves most of the work
  const score = similarity(typed, known);
  return score >= least ? score : 0;
}

const average = (values: number[]) => values.reduce((sum, value) => sum + value, 0) / values.length;

type Likeness = typeof alike;

/** The same for one search. A word that is right already is hardly a typo or the start of another one: "dha" means DHA, not Dhamial. */
function likenessFor(words: string[], places: SearchablePlace[]): Likeness {
  const right = new Set(words.filter((word) => places.some((place) => namesOf(place).some((name) => ` ${name} `.includes(` ${word} `)))));
  const before = new Map<string, number>(); // many places share their words, so this saves most of the work
  return (typed, known) => {
    const pair = `${typed} ${known}`;
    let score = before.get(pair);
    if (score === undefined) before.set(pair, (score = alike(typed, known) * (typed !== known && right.has(typed) ? 0.7 : 1)));
    return score;
  };
}

/** Compares the typed words with one name of a place. */
function scoreName(typed: string[], name: string, likeness: Likeness): number {
  const known = name.split(' ');
  const joinedTyped = typed.join('');
  const joinedKnown = known.join('');
  if (joinedTyped === joinedKnown) return 100; // also "blue area" and "bluearea"

  const best = typed.map((word) => Math.max(...known.map((other) => likeness(word, other))));
  const covered = known.filter((other) => typed.some((word) => likeness(word, other) > 0)).length / known.length;
  const byWords = 75 * average(best) + 25 * covered;
  const byLetters = hasNumber(joinedTyped) || hasNumber(joinedKnown) ? 0 : 95 * likeness(joinedTyped, joinedKnown);
  return Math.max(byWords, byLetters);
}

function scoreWords(typed: string[], place: SearchablePlace, likeness: Likeness): number {
  const names = namesOf(place);
  const nameWords = names.flatMap((name) => name.split(' '));
  const allWords = [...nameWords, ...knownName(`${place.area} ${place.city}`).split(' ')];
  // "Sunny Road" is no other road: a word that is not general has to fit.
  const isLikeOneOf = (word: string, others: string[]) => others.some((other) => likeness(word, other) > 0);
  const special = typed.filter((word) => !generalWords.has(word) && !hasNumber(word));
  const joinedNames = names.map((name) => name.replaceAll(' ', '')); // "bluearea"
  if (special.length && !special.some((word) => isLikeOneOf(word, [...allWords, ...joinedNames]))) return 0;

  const byName = Math.max(...names.map((name) => scoreName(typed, name, likeness)));
  // "comsats university park road": the words may be spread over the name, its nicknames and its area.
  const mentionsName = typed.some((word) => isLikeOneOf(word, nameWords));
  const byAll = mentionsName ? 85 * average(typed.map((word) => Math.max(...allWords.map((other) => likeness(word, other))))) : 0;
  return Math.max(byName, byAll);
}

// ---------------------------------------------------------------- The search

/** The best places for a search text, best first. */
export function searchPlaces(text: string, places: SearchablePlace[], limit = 8): PlaceMatch[] {
  const whole = withoutAddress(normalize(text));
  const words = whole.split(' ').filter((word) => !fillers.has(word));
  const isElsewhere = words.every((word) => !word || notOurPlaces.has(word));

  const sector = words.find((word) => isSector(word) || isSubSector(word));
  const isOnlySector = sector && words.every((word) => word === sector || sectorWords.has(word) || notOurPlaces.has(word));
  const others = whole.split(' ').filter((word) => word !== sector);
  const landmarks = [others.join(' '), others.filter((word) => !fillers.has(word)).join(' ')]; // "pims" in "pims g-8/3"

  const likeness = likenessFor(words, places);
  const similar = (place: SearchablePlace) => Math.min(95, scoreWords(words, place, likeness));
  const score = (place: SearchablePlace): number => {
    const names = namesOf(place);
    if (names.includes(whole)) return 100;
    if (isElsewhere) return 0;
    if (sector) {
      const isNamedAfterIt = names.some((name) => name.split(' ')[0] === sector);
      if (isOnlySector) return isNamedAfterIt ? 98 : names[0]!.startsWith(`${sector}/`) ? 60 : 0;
      if (names.some((name) => landmarks.includes(name))) return 95;
      // Something unknown in a known sector is only worth a question.
      return isNamedAfterIt ? Math.max(65, similar(place)) : Math.min(65, similar(place));
    }
    return Math.max(similar(place), knownName(place.area) === whole ? 60 : 0);
  };

  const matches = places.map((place) => ({ place: plain(place), score: Math.round(score(place)) }));
  // After an exact hit only names that go on with the same words are useful: "Ghauri Town", then its phases.
  const least = !isOnlySector && matches.some((match) => match.score === 100) ? 80 : 50;
  return matches
    .filter((match) => match.score >= least)
    .sort((a, b) => b.score - a.score || byName(a.place, b.place))
    .slice(0, limit);
}

export type PlaceAnswer =
  | { status: 'found'; place: Place }
  | { status: 'several'; places: Place[]; areAll: boolean } // not all, if there are too many for a question
  | { status: 'not_found'; closest: Place[] };

const mostPlaces = 14; // Askari 1 to 14
const mostExamples = 5;

/** One clear place, several possible ones, or none. Used by the AI agent, which must never guess. */
export function identifyPlace(text: string, places: SearchablePlace[]): PlaceAnswer {
  const whole = normalize(text);
  const exact = places.filter((place) => namesOf(place).includes(whole));
  if (exact.length === 1) return { status: 'found', place: plain(exact[0]!) };
  const parts = partsOfSociety(whole, places);
  if (parts.length === 1) return { status: 'found', place: parts[0]! };
  if (parts.length) return { status: 'several', places: parts, areAll: true };

  const matches = searchPlaces(text, places, places.length);
  const [best, second] = matches;
  if (!best || best.score < 70) return { status: 'not_found', closest: closestTo(text, matches, places) };
  const isClear = !second || best.score - second.score >= 10 || (best.score >= 98 && second.score < 98);
  const possible = matches.filter((match) => best.score - match.score < 10).map((match) => match.place);
  const family = familyName(best.place);
  const isWhole = !hasNumber(whole) && knownName(best.place.name) === family && possible.every((place) => familyName(place) === family);
  if (isClear || isWhole) return { status: 'found', place: best.place }; // "ghuari town" is the whole society, and not one of its phases

  const isGeneral = whole.split(' ').every((word) => generalWords.has(word) || fillers.has(word)); // "hospital"
  const areAll = possible.length <= (isGeneral ? mostExamples : mostPlaces);
  return { status: 'several', places: areAll ? possible.sort(byName) : possible.slice(0, mostExamples), areAll };
}

/** "gulraiz colony phase 3" or "gulaiz 3": first the society, with a nickname or a typo, then its part with that number. */
function partsOfSociety(text: string, places: SearchablePlace[]): Place[] {
  const [, name, number] = /^(\D+?)(?: (?:phase|scheme|sector))? (\d{1,2}[a-c]?)$/.exec(text) ?? [];
  const society = name && identifyPlace(name, places);
  if (!society || society.status !== 'found') return [];
  const family = familyOf(society.place, places);
  const fitting = [new RegExp(`\\b${number}$`), new RegExp(`\\b${number}[a-c]$`)] // "phase 4" can also be 4A or 4B
    .map((end) => family.filter((place) => end.test(knownName(place.name))));
  return (fitting.find((some) => some.length) ?? []).map(plain);
}

/** What to suggest for an unknown place. */
function closestTo(text: string, matches: PlaceMatch[], places: SearchablePlace[]): Place[] {
  const words = normalize(text).split(' ');
  const sector = words.find((word) => isSector(word) || isSubSector(word));
  if (sector) return closestSectors(sector, places);

  // "Askari 15": suggest 14 and 13, and not 1 and 2
  const numberIn = (name: string) => Number(/(\d+)[a-c]?$/.exec(normalize(name))?.[1] ?? 0);
  const steps = (place: Place) => Math.abs(numberIn(place.name) - numberIn(text));
  const isArea = matches.some((match) => knownName(match.place.area) === words.join(' ')); // "murree road"
  return matches
    .toSorted((a, b) => b.score - a.score || (numberIn(text) ? steps(a.place) - steps(b.place) : 0))
    .slice(0, isArea ? mostExamples : 2)
    .map((match) => match.place);
}

/** For G-11/7 the rest of G-11, and for F-12, which is not on our list, F-11 and F-10. */
function closestSectors(wanted: string, places: SearchablePlace[]): Place[] {
  const [sector, part] = wanted.split('/') as [string, string?];
  const inSectors = places.flatMap((place) => {
    const first = namesOf(place).map((name) => name.split(' ')[0]!).find((word) => isSector(word) || isSubSector(word));
    return first ? [{ place: plain(place), first }] : [];
  });
  const same = inSectors.filter(({ first }) => first === wanted || first.split('/')[0] === sector);
  const exact = same.find(({ first }) => part && first === wanted);
  if (exact) return [exact.place];
  if (same.length) return same.map(({ place }) => place).sort(byName).slice(0, mostExamples);

  const [letter, number] = sector.split('-') as [string, string];
  return inSectors
    .filter(({ first }) => isSector(first) && first.startsWith(`${letter}-`))
    .map(({ place, first }) => ({ place, steps: Math.abs(Number(first.slice(2)) - Number(number)) }))
    .filter(({ steps }) => steps <= 2)
    .sort((a, b) => a.steps - b.steps)
    .slice(0, 2)
    .map(({ place }) => place);
}
