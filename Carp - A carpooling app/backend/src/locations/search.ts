// Finds a place from what people really type: "g11", "comsts", "faisal masjid".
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

/** "G 11/4 Markaz!" becomes "g-11 markaz". */
export function normalize(text: string): string {
  return text
    .toLowerCase()
    .normalize('NFKD')
    .replace(/[^a-z0-9/]+/g, ' ')
    .replace(/\b([a-i]) ?(\d{1,2})( ?\/ ?\d{1,2})?(?!\d)/g, '$1-$2 ') // sectors; the part after "/" is dropped
    .replace(/\//g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

const isSector = (word: string) => /^[a-i]-\d{1,2}$/.test(word);
const hasNumber = (word: string) => /\d/.test(word);

// Words that say nothing about which place is meant.
const fillers = new Set(
  'islamabad isb rawalpindi pindi rwp pakistan sector area near nazdeek ke ka ki paas pas se tak the in at of main mein wala wali'.split(' '),
);
const sectorWords = new Set(['markaz', 'market', 'chowk', 'bazar', 'bazaar', 'center', 'centre']);
// Other cities, and words like "home". Alone they never mean one of our places.
const notOurPlaces = new Set(
  ('karachi lahore peshawar murree multan faisalabad quetta taxila attock wah gujranwala sialkot abbottabad jhelum hyderabad swat ' +
    'ghar home house office daftar hostel yahan here wahan there my mera mere meri').split(' '),
);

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

/** How alike two words are, from 0 to 1. */
function alike(typed: string, known: string): number {
  if (typed === known) return 1;
  if (hasNumber(typed) || hasNumber(known) || typed.length < 3) return 0;
  if (known.startsWith(typed)) return 0.9;
  const similarity = 1 - typos(typed, known) / Math.max(typed.length, known.length);
  return similarity >= (typed[0] === known[0] ? 0.6 : 0.75) ? similarity : 0;
}

const average = (values: number[]) => values.reduce((sum, value) => sum + value, 0) / values.length;

/** Compares the typed words with one name of a place. */
function scoreName(typed: string[], name: string): number {
  const known = name.split(' ');
  const joinedTyped = typed.join('');
  const joinedKnown = known.join('');
  if (joinedTyped === joinedKnown) return 100; // also "blue area" and "bluearea"

  const best = typed.map((word) => Math.max(...known.map((other) => alike(word, other))));
  const covered = known.filter((other) => typed.some((word) => alike(word, other) > 0)).length / known.length;
  const byWords = 75 * average(best) + 25 * covered;
  const byLetters = hasNumber(joinedTyped) || hasNumber(joinedKnown) ? 0 : 95 * alike(joinedTyped, joinedKnown);
  return Math.max(byWords, byLetters);
}

function scorePlace(typed: string[], place: SearchablePlace): number {
  const names = [place.name, ...place.aliases].map(normalize);
  const byName = Math.max(...names.map((name) => scoreName(typed, name)));

  // "comsats university park road": the words may be spread over the name, its nicknames and its area.
  const nameWords = names.flatMap((name) => name.split(' '));
  const allWords = [...nameWords, ...normalize(`${place.area} ${place.city}`).split(' ')];
  const mentionsName = typed.some((word) => nameWords.some((other) => alike(word, other) > 0));
  const byAll = mentionsName ? 85 * average(typed.map((word) => Math.max(...allWords.map((other) => alike(word, other))))) : 0;
  return Math.max(byName, byAll);
}

/** The best places for a search text, best first. */
export function searchPlaces(text: string, places: SearchablePlace[], limit = 8): PlaceMatch[] {
  const whole = normalize(text);
  if (!whole) return [];
  const plain = ({ id, name, area, city }: SearchablePlace): Place => ({ id, name, area, city });

  // 1. Exactly a name or a nickname
  const exact = places.filter((place) => [place.name, ...place.aliases].some((name) => normalize(name) === whole));
  if (exact.length) return exact.map((place) => ({ place: plain(place), score: 100 }));

  const words = whole.split(' ').filter((word) => !fillers.has(word));
  if (!words.length || words.every((word) => notOurPlaces.has(word))) return [];

  // 2. Only a sector, perhaps with "markaz": the place that is named after it
  const sectors = words.filter(isSector);
  if (sectors.length === 1 && words.every((word) => word === sectors[0] || sectorWords.has(word))) {
    const named = places.filter((place) => [place.name, ...place.aliases].some((name) => normalize(name).split(' ')[0] === sectors[0]));
    const found = named.length ? named : places.filter((place) => normalize(place.area) === sectors[0]);
    const score = named.length === 1 ? 98 : 80;
    return found.slice(0, limit).map((place) => ({ place: plain(place), score }));
  }

  // 3. Similar words
  return places
    .map((place) => ({ place: plain(place), score: Math.round(scorePlace(words, place)) }))
    .filter((match) => match.score >= 50)
    .sort((a, b) => b.score - a.score || a.place.name.localeCompare(b.place.name))
    .slice(0, limit);
}

export type PlaceAnswer =
  | { status: 'found'; place: Place }
  | { status: 'several'; places: Place[] }
  | { status: 'not_found'; closest: Place[] };

/** One clear place, several possible ones, or none. Used by the AI agent, which must never guess. */
export function identifyPlace(text: string, places: SearchablePlace[]): PlaceAnswer {
  const [best, second, ...rest] = searchPlaces(text, places, 6);
  if (!best || best.score < 70) {
    const guesses = [best, second].filter((match) => match !== undefined);
    return { status: 'not_found', closest: guesses.length ? guesses.map((match) => match.place) : neighbours(text, places) };
  }
  const isClear = !second || best.score - second.score >= 10 || (best.score >= 98 && second.score < 98);
  if (isClear) return { status: 'found', place: best.place };
  const alikeOnes = [best, second!, ...rest].filter((match) => best.score - match.score < 10);
  return { status: 'several', places: alikeOnes.slice(0, 4).map((match) => match.place) };
}

/** G-12 is not in the list, so suggest G-11 and G-13. */
function neighbours(text: string, places: SearchablePlace[]): Place[] {
  const sector = normalize(text).split(' ').find(isSector);
  if (!sector) return [];
  const [letter, number] = sector.split('-') as [string, string];
  return places
    .map((place) => ({ place, sector: normalize(place.area) }))
    .filter((item) => isSector(item.sector) && item.sector.startsWith(`${letter}-`))
    .map((item) => ({ ...item, steps: Math.abs(Number(item.sector.slice(2)) - Number(number)) }))
    .filter((item) => item.steps <= 2)
    .sort((a, b) => a.steps - b.steps)
    .slice(0, 2)
    .map(({ place: { id, name, area, city } }) => ({ id, name, area, city }));
}
