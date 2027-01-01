// The backend asks its questions with buttons, but riders also answer with words: "subah" instead
// of "8:00 AM", "yes" instead of the only button, or "the airport one" instead of a long ride.

import { normalize, type SearchablePlace } from '../locations/search.ts';
import { hasName, takePlaces } from './places-said.ts';
import { canMean, clockIn, namesTime, otherWords } from './time-check.ts';
import { isYes } from './words.ts';

const numbers = [/^(?:first|1st|pa?e?hl[aeiy]+)$/, /^(?:second|2nd|d[ou]+sr[aeiy]+)$/, /^(?:third|3rd|teesr[aeiy]+)$/];
const smallWords = /^(?:the|one|ride|wal[aeiy]+|please|pls|plz|cancel|change|kar|do|karo|dein|ji|i|ll|will|want|take|book|le|lo|lelo|lena|hai)$/;
const beforeNumber = /^(?:phase|scheme|sector|number|no|yes|ha+n|its?|is|woh?|se)$/;

/** Undefined if the answer fits none of the buttons, or several, or if it says more than that. */
export function buttonMeant(answer: string, buttons: string[], places: SearchablePlace[], now: Date): string | undefined {
  if (buttons.includes(answer)) return answer;
  if (isYes(answer)) return buttons.length === 1 ? buttons[0] : undefined;

  const words = (answer.toLowerCase().match(/[a-z0-9]+/g) ?? []).filter((word) => !smallWords.test(word));
  const position = numbers.findIndex((pattern) => words.length === 1 && pattern.test(words[0]!)); // "the second one"
  if (position >= 0) return buttons[position];

  // "14" or "phase 8", when the buttons are Askari 1 to 14 or the phases of Bahria Town
  const [number, another] = normalize(answer).split(' ').filter((word) => !smallWords.test(word) && !beforeNumber.test(word));
  if (number && !another && /^\d{1,2}[a-c]?$/.test(number)) {
    const numbered = buttons.filter((button) => normalize(button).endsWith(` ${number}`));
    if (numbered.length === 1) return numbered[0];
  }

  const { found, rest } = takePlaces(answer, places);
  const named = [...found, ...otherWords(rest)]; // also "mosque", if one button has that word
  if (!named.length && !namesTime(rest)) return undefined;
  const fitting = buttons.filter((button) => named.every((name) => hasName(button, name)) && canMean(rest, clockIn(button, now), now));
  return fitting.length === 1 ? fitting[0] : undefined;
}
