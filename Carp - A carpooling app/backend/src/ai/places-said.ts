// Which places do the rider's own words name? The AI may only use those, so it can't make up a pickup.

import {
  alike, fillers, generalWords, hasNumber, identifyPlace, isSector, isSubSector, namesOf, normalize, searchPlaces, similarity,
  type Place, type SearchablePlace,
} from '../locations/search.ts';
import { countsSomething } from './time-check.ts';

const isNumber = (word: string) => /^\d{1,2}[a-c]?$/.test(word);

/** "askari 14" out of "from askari 14 at 8". A number belongs to the word before it, but not in "askari 3 log" or "dha 5 pm". */
const numbered = (words: string[]): string[] =>
  words.flatMap((word, index) => {
    const before = words[index - 1] ?? '';
    return isNumber(word) && /^[a-z]+$/.test(before) && !countsSomething(words.slice(index + 1).join(' ')) ? [`${before} ${word}`] : [];
  });

const knownParts = new Map<string, string[]>(); // so each name is only split once
/** The parts of a name that have to be said: "bahria", "town" and "phase 8". */
const partsOf = (place: SearchablePlace): string[][] =>
  namesOf(place).map((name) => {
    let parts = knownParts.get(name);
    if (!parts) knownParts.set(name, (parts = name.match(/[a-z]+ \d{1,2}[a-c]?(?!\S)|\S+/g) ?? []));
    return parts;
  });

/** Stricter than the search: short words must be right, only longer ones may have a typo. */
function isSaid(said: string[], part: string, isRight: (word: string) => boolean): boolean {
  const [name, number] = part.split(' ') as [string, string?];
  if (number) return said.some((other) => other.endsWith(` ${number}`) && isSaid([other.split(' ')[0]!], name, isRight));
  return said.some((word) => {
    if (word === part) return true;
    const length = Math.min(word.length, part.length);
    return length >= 5 && !hasNumber(word + part) && !isRight(word) && similarity(word, part) >= (length >= 7 ? 0.6 : 0.75);
  });
}

/**
 * Did someone really say this place in these words? Either a whole name was said ("bahria phase 4"),
 * or a part that only this place has ("centaurus").
 */
export function isMentioned(place: Place, words: string, places: SearchablePlace[]): boolean {
  const single = normalize(words).split(' ');
  const said = [...single, ...numbered(single)];
  const joined = single.slice(1).map((word, index) => single[index] + word); // "com sats" is "comsats"

  const names = partsOf(places.find((other) => other.id === place.id)!);
  const others = new Set(places.filter((other) => other.id !== place.id).flatMap(partsOf).flat());
  const isNoName = (word: string) => fillers.has(word) || generalWords.has(word);
  const isRight = (word: string) => isNoName(word) || others.has(word); // so it is no typo: "sadiqabad" is not Faizabad
  if (names.some((name) => name.every((part) => isSaid(said, part, isRight)))) return true;

  // A short name in one word, like "bluearea"
  const written = [...single, ...joined].filter((word) => word.length >= 7 && !hasNumber(word) && !isRight(word));
  const short = names.filter((name) => name.length === 2).map((name) => name.join('')).filter((name) => !hasNumber(name));
  if (short.some((name) => written.some((word) => similarity(word, name) >= 0.8))) return true;
  return names.flat().some((part) => part.length > 2 && !others.has(part) && !isNoName(part) && (isSaid(said, part, isRight) || joined.includes(part)));
}

/**
 * The places that a text seems to name, in the same order. Only a hint for the AI agent: it can
 * miss a bad typo, and every booking is checked with identifyPlace and isMentioned anyway.
 */
export const placesIn = (text: string, places: SearchablePlace[]): string[] => takePlaces(text, places).found;

/** The same, together with all the words that belong to no place. */
export function takePlaces(text: string, places: SearchablePlace[]): { found: string[]; rest: string } {
  const words = normalize(text).split(' ');
  const names = new Set(places.flatMap(namesOf));
  const numberedNames = new Set([...names].filter((name) => /^[a-z]{3,} \d+$/.test(name)).map((name) => name.split(' ')[0])); // "dha", because of "dha 2"
  const wordsFrom = (start: number, size: number) => words.slice(start, start + size).join(' ');
  const isLikeAName = (part: string) => (searchPlaces(part, places, 1)[0]?.score ?? 0) >= 80;
  // Most words of a message are like no name at all. That is quick to see, and saves a search for each of them.
  const nameWords = [...new Set([...names].flatMap((name) => [...name.split(' '), name.replaceAll(' ', '')]))];
  const isLikeAnyWord = (word: string) => nameWords.some((other) => alike(word, other) >= 0.7);
  /** Not the 5 of "dha 5 pm", that is a time. */
  const isPartOfName = (index: number) => !isNumber(words[index]!) || !countsSomething(words.slice(index + 1).join(' '));

  const found: string[] = [];
  const rest: string[] = [];
  for (let start = 0; start < words.length; start++) {
    const word = words[start]!;
    let length = [5, 4, 3, 2, 1].find((size) => start + size <= words.length && names.has(wordsFrom(start, size)) && isPartOfName(start + size - 1));
    if (length === undefined) {
      const isLikeAPlace = !generalWords.has(word) && (numberedNames.has(word) || (word.length >= 5 && !hasNumber(word) && isLikeAnyWord(word) && isLikeAName(word)));
      if (!isSector(word) && !isSubSector(word) && !isLikeAPlace) {
        rest.push(word);
        continue;
      }
      length = 1;
      while (generalWords.has(words[start + length] ?? '') && isLikeAName(wordsFrom(start, length + 1))) length += 1; // "bahria town"
      // Also a number that we don't have: "askari 15"
      const [base, size] = [`${wordsFrom(start, length)} `, length];
      const hasNumbers = [...names].some((name) => name.startsWith(base) && isNumber(name.split(' ')[size] ?? ''));
      if (hasNumbers && isNumber(words[start + size] ?? '') && isPartOfName(start + size)) length += 1;
    }
    const said = wordsFrom(start, length);
    const answer = identifyPlace(said, places);
    found.push(answer.status === 'found' ? answer.place.name : said);
    start += length - 1;
  }
  return { found, rest: rest.join(' ') };
}

/** Is a name from placesIn part of this text? Only as whole words, so F-1 is not in "F-11 Markaz". But G-11 also means G-11/2. */
export function hasName(text: string, name: string): boolean {
  const [all, wanted] = [` ${normalize(text)} `, normalize(name)];
  const [first = ''] = wanted.split(' ');
  return all.includes(` ${wanted} `) || (isSector(first) && all.includes(` ${first}/`));
}

/** "askari" for Askari 14, "bahria town" for its phases, and "g-11" for G-11 Markaz and G-11/2. */
function familyName(place: Place): string {
  const name = normalize(place.name);
  const [first = ''] = name.split(/[ /]/);
  return isSector(first) ? first : name.replace(/(?: (?:phase|scheme|sector))? \d{1,2}[a-c]?$/, '');
}

/** The places that differ only in their number. */
export const familyOf = (place: Place, places: SearchablePlace[]): SearchablePlace[] =>
  places.filter((other) => familyName(other) === familyName(place));
