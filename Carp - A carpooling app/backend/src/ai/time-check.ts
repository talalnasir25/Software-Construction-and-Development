// Checks the pickup time that the AI wants to book against the rider's own words.
//
// The AI may read the words, but it may never guess. "At 8" without morning or evening
// has to lead to a question, even if the AI is sure that it knows the answer.
// Understands English and Roman Urdu: "kal subah sarhe 8 baje" is tomorrow, 8:30 AM.

import { baje } from '../locations/search.ts';

/** A date and time as a clock in Islamabad shows them. */
export interface ClockTime {
  date: string; // 2027-01-05
  time: string; // 08:30
}

export type TimeCheck =
  | { ok: true; isFromNow: boolean } // "now" or "in 20 minutes", not a time on the clock
  | { ok: false; problem: 'NO_TIME' } // the rider has not said any time
  | { ok: false; problem: 'AM_OR_PM'; hour: number; minute: number } // "8" could be both
  | { ok: false; problem: 'ARRIVAL_TIME' } // "I must be there by 9" is no pickup time
  | { ok: false; problem: 'WHICH_DAY'; isOver: boolean } // no clear day, perhaps because the time is over today
  | { ok: false; problem: 'WRONG_TIME'; said: string } // the AI's time is not what the rider said
  | { ok: false; problem: 'WRONG_DATE'; said: string[] }; // the days the rider said, or none if it can only be today

// ------------------------------------------------------------ Islamabad time

const minuteMs = 60_000;
const dayMs = 24 * 60 * minuteMs;
const aheadOfUtc = 5 * 60 * minuteMs; // Pakistan has no summer time

/** What a clock in Islamabad shows at this moment. */
export function islamabadClock(moment: Date): ClockTime {
  const text = new Date(moment.getTime() + aheadOfUtc).toISOString();
  return { date: text.slice(0, 10), time: text.slice(11, 16) };
}

/** The moment when a clock in Islamabad shows this, or null for a date or time that does not exist. */
export function fromIslamabadClock({ date, time }: ClockTime): Date | null {
  const moment = new Date(`${date}T${time}:00+05:00`);
  return Number.isNaN(moment.getTime()) || islamabadClock(moment).date !== date ? null : moment;
}

export const addDays = (date: string, days: number): string => new Date(Date.parse(date) + days * dayMs).toISOString().slice(0, 10);

const twoDigits = (value: string | number) => String(value).padStart(2, '0');

// ------------------------------------------------------- Words for the time

type Part = 'am' | 'pm' | 'morning' | 'noon' | 'afternoon' | 'evening' | 'night';

const partWords: [Part, string][] = [
  ['morning', 'mornings?|mrng|sub+[ae]*h|sub+ha|suba|sa[wv]er[ae]y?|fajr'],
  ['noon', 'noon|midday|d[ou]p[ae]*h[ae]*r|z[ou]ha?r'],
  ['afternoon', 'afterno+n|seh ?pehe?r'],
  ['evening', 'evenings?|evng|sha+m|maghrib|asr'],
  ['night', 'nights?|nite|tonight|tonite|midnight|ra+t|isha'],
];

/** "8 in the evening" is 20. Null if the words don't fit together, like "2 in the evening". */
function hourInPart(hour: number, part: Part): number | null {
  const inTheAfternoon = (hour % 12) + 12;
  switch (part) {
    case 'am':
      return hour % 12;
    case 'pm':
      return inTheAfternoon;
    case 'morning':
      return hour < 12 ? hour : null;
    case 'noon':
      return hour === 11 ? 11 : hour === 12 || hour <= 4 ? inTheAfternoon : null;
    case 'afternoon':
      return hour === 12 || hour <= 6 ? inTheAfternoon : null;
    case 'evening':
      return hour >= 3 && hour <= 11 ? inTheAfternoon : null;
    case 'night':
      return hour === 12 ? 0 : hour <= 4 ? hour : hour >= 6 ? inTheAfternoon : null;
  }
}

// These words only count as numbers next to a word like "baje". Alone, "do" and "no" mean other things.
const numberWords: Record<string, number> = {
  ek: 1, aik: 1, one: 1, do: 2, dou: 2, two: 2, teen: 3, tin: 3, three: 3, char: 4, chaar: 4, four: 4, panch: 5, paanch: 5, five: 5,
  chay: 6, chey: 6, chhe: 6, chhay: 6, six: 6, saat: 7, sat: 7, seven: 7, aath: 8, ath: 8, aat: 8, eight: 8, nau: 9, nao: 9, no: 9, nine: 9,
  das: 10, dus: 10, ten: 10, gyarah: 11, gyara: 11, giyara: 11, giyarah: 11, eleven: 11, barah: 12, bara: 12, baara: 12, twelve: 12,
};
const toNumber = (word: string): number => numberWords[word] ?? Number(word);
const anyWord = Object.keys(numberWords).join('|');
const anyNumber = String.raw`(\d{1,2}|${anyWord})`;
const isClock = `(?! ?(?:am|pm|:|${baje})\\b)`; // what must not follow a number that is no time

const months = 'jan feb mar apr may jun jul aug sep oct nov dec'.split(' ');
const anyMonth =
  'jan|january|feb|february|mar|march|apr|april|may|june?|july?|aug|august|sept?|september|oct|october|nov|november|dec|december';

const weekdays: [RegExp, day: number][] = [
  [/\b(?:sundays?|itwa+r)\b/, 0],
  [/\b(?:mondays?|mon|somwa+r|pee?r(?! wa))\b/, 1],
  [/\b(?:tuesdays?|tues?|mangal)\b/, 2],
  [/\b(?:wednesdays?|wed|budh)\b/, 3],
  [/\b(?:thursdays?|thurs?|jumm?[ae]?ra+t)\b/, 4],
  [/\b(?:fridays?|fri|jum+(?:ah?|ay|ey?))\b/, 5],
  [/\b(?:saturdays?|sanic?ha+r|haft(?:[ae]y?)(?= ko))\b/, 6],
];

// Numbers that have nothing to do with a time.
const people = 'log|logo|logon|people|persons?|ppl|pax|passengers?|sawari|seats?|band[aeoy]|afra+d|dost|friends?|bach[aeoy]y?|kids?|of us';
const subSector = String.raw`(?: ?/ ?\d{1,2}|-\d\b${isClock})?\b`; // the last part of i-8/4 or i8-4, but not in "g11-4 baje"
const numberedPlaces = '(?:askari|dha|defen[cs]e|chaklala|gulrai?z|gulrez|westridge|(?:bahria|gauri|gh(?:au|ou|o)ri|fazal)(?: town)?|airport(?: housing)? society|top ?city)'; // Askari 14, DHA 5
const otherNumbers = [
  new RegExp(String.raw`\b[a-io]-?\d{1,2}${subSector}`), // g-11, f10, i-8/4, o-9
  new RegExp(String.raw`\b[b-i] \d{1,2}${subSector}${isClock}`), // g 11
  /\b(?:phase|ph|scheme|street|gali|house|block|gate|sector|flat|plot|terminal)[ -]?(?:no |number )?\d+\b/,
  new RegExp(String.raw`\b${numberedPlaces}[ -]?(?:no |number )?\d{1,2}\b${isClock}`),
  /\b\d+ ?(?:st|nd|rd|th) (?:road|avenue)\b/,
  new RegExp(String.raw`\b\d+ ?(?:${people}|kms?)\b`),
  new RegExp(String.raw`\b(?:hum|ham|we are|we re|family of|group of|total) \d+\b${isClock}`),
  /\b(?:rs|rupees|pkr) ?\d[\d,]*\b|\b\d[\d,]* ?(?:rs|rupees|rupa+y|pkr)\b/,
  /(?<!\d)(?!\d{4}-\d\d?-\d\d?\b)\+?\d[\d-]{8,}\d/, // phone numbers, but not 2027-01-05
];

// What makes a number count something. But in "askari 10 subah 8 baje" the morning belongs to the 8, so the 10 is still a part of Askari 10.
const ownUnit = new RegExp(
  String.raw`^ ?(?:(?:am|pm|${baje}|${people}|kms?|hours?|hrs?|ghant[aey]+|min(?:ute)?s?|mint|rs|rupees)\b|(?:(?:in the|at) )?(?:${partWords.map(([, words]) => words).join('|')})\b(?!(?: [a-z]+){0,2} \d))`,
);
/** Does the number before these words count something, like in "3 log", "8 baje" or "5 in the evening"? Then it is no part of a name. */
export const countsSomething = (wordsAfter: string): boolean => ownUnit.test(wordsAfter);

/** Lower case, one spelling for "a.m." and "8.30", and letters apart from digits. */
function simplify(text: string): string {
  return ` ${text.toLowerCase()} `
    .replace(/\b([ap])\s?\.\s?m\b\.?/g, '$1m')
    .replace(/o\s?['’]?\s?clock/g, 'oclock')
    .replace(/(\d)\s?[.:]\s?(\d\d)(?!\d)/g, '$1:$2')
    .replace(/(\d)([a-z])/g, '$1 $2')
    .replace(/[,;!?()"'’]/g, ' ')
    .replace(/\s+/g, ' ');
}

// ------------------------------------------------- Reading one message

interface Mention {
  hour: number;
  minute: number;
  part: Part | null; // only if it stands right next to the number
  isSure: boolean; // "8 baje" is a time for sure, a lonely "8" only probably
}

interface Reading {
  times: Mention[];
  parts: Part[]; // anywhere in the message
  fromNow: number | null; // minutes: "in half an hour" is 30, "now" is 0
  shift: number | null; // minutes, to change a ride: "one hour later" is 60, "half an hour earlier" is -30
  isArrival: boolean;
  days: ((today: string) => string[])[]; // the dates that the words can mean
  isVagueDay: boolean; // "next week", or a day that is over like "yesterday"
  others: string[]; // words that are left: none in "8 am please", "mosque" in "the mosque one at 8 am"
}

// Words that add nothing to an answer like "it's in the morning please" or "my ride to NUST".
const smallWords =
  /\b(?:am|pm|at|in|on|to|from|the|my|it|its|s|is|for|ko|ke|k|ki|ka|se|mer[aiey]+|hai|he|please|plz|pls|yes|ok|okay|haan|ji|hi|bhai|yaa?r|sir|thanks|make|kar|do|one|ride|wal[aeiy]+)\b/g;

function read(message: string): Reading {
  let text = simplify(message);
  /** Handles everything that matches and removes it, so that no number is read twice. */
  const take = (pattern: string | RegExp, handle: (...groups: (string | undefined)[]) => void) => {
    text = text.replace(new RegExp(pattern, 'g'), (_match, ...rest) => {
      handle(...rest.slice(0, -2));
      return ' # ';
    });
  };

  const others: string[] = [];
  for (const pattern of otherNumbers) take(pattern, () => others.push('number'));
  const days = readDays(take);
  const nextWeek = /\b(?:next week|agl[ae]y? haft[aey]+|kisi din|some ?day)\b/.test(text);
  const isOver = /\b(?:yesterday|last (?:night|week|\w+day)|pichl[aei]y?|gu[zs]isht[ae]y?)\b/.test(text);
  const isNext = /\b(?:next|agl[ae]y?)\b/.test(text);
  for (const [pattern, weekday] of weekdays) take(pattern, () => days.push(weekdayDates(weekday, isNext))); // "not friday, on saturday" has two
  if (isOver) days.length = 0; // "last friday" is not the coming one

  // "I must be at COMSATS by 9", but not "the ride should be at 9"
  const isArrival =
    /\b(?:reach|arrive|be there|be at|get there|p[aou]*h[aou]*n?ch\w*|p[aou]+nch\w*)\b/.test(text) &&
    !/\b(?:pick|leave|leaving|nikal\w*|(?:ride|trip|booking|one|it)(?: \w+){1,2} be at)\b/.test(text);
  const wait = readWait(take);
  const parts = partWords.filter(([, words]) => new RegExp(`\\b(?:${words})\\b`).test(text)).map(([part]) => part);
  // Now "subah 8" and "8 in the morning" look alike: "<morning> 8" and "8 in the <morning>"
  for (const [part, words] of partWords) text = text.replace(new RegExp(`\\b(?:${words})\\b`, 'g'), `<${part}>`);
  const times = readTimes(take);

  if (!times.length && /<noon>/.test(text) && /\b(?:noon|midday)\b/i.test(message)) times.push({ hour: 12, minute: 0, part: 'noon', isSure: true });
  if (!times.length && /\bmidnight\b/i.test(message)) times.push({ hour: 12, minute: 0, part: 'night', isSure: true });
  // "Tomorrow at 8 please, pm". For "am" that would be too risky, because of "I am".
  if (/\bpm\b/.test(text)) parts.push('pm');
  if (/^(?: #| in| at| the| its)* am(?: please| plz| pls| hai| ko)? $/.test(text)) parts.push('am');
  others.push(...(text.replace(/[#.:/-]|<\w+>/g, ' ').replace(smallWords, ' ').match(/\S+/g) ?? []));
  return { times, parts, ...wait, isArrival, days, isVagueDay: isOver || (nextWeek && !days.length), others };
}

type Take = (pattern: string | RegExp, handle: (...groups: (string | undefined)[]) => void) => void;

function readDays(take: Take): Reading['days'] {
  const days: Reading['days'] = [];
  const dayInYear = (day: string, month: number) =>
    days.push((today) => {
      const date = `${today.slice(0, 4)}-${twoDigits(month)}-${twoDigits(day)}`;
      return [date >= today ? date : `${Number(today.slice(0, 4)) + 1}${date.slice(4)}`];
    });
  const monthNumber = (word: string) => months.indexOf(word.slice(0, 3)) + 1;

  take(/\b(\d{4})-(\d\d?)-(\d\d?)\b/, (year, month, day) => days.push(() => [`${year}-${twoDigits(month!)}-${twoDigits(day!)}`]));
  take(String.raw`\b(\d\d?) ?(?:st|nd|rd|th)? (?:of )?(${anyMonth})\b`, (day, month) => dayInYear(day!, monthNumber(month!)));
  take(String.raw`\b(${anyMonth}) (\d\d?)(?: ?(?:st|nd|rd|th))?\b${isClock}`, (month, day) => dayInYear(day!, monthNumber(month!)));
  take(/\b(\d\d?)\/(\d\d?)(?:\/\d{2,4})?\b/, (day, month) => dayInYear(day!, Number(month)));
  take(/\b(\d\d?) ?(?:st|nd|rd|th)? (?:tareekh|tarikh|tareek|tarik)\b/, (day) =>
    days.push((today) => {
      const thisMonth = `${today.slice(0, 8)}${twoDigits(day!)}`;
      if (thisMonth >= today) return [thisMonth];
      return [`${addDays(`${today.slice(0, 8)}28`, 7).slice(0, 8)}${twoDigits(day!)}`]; // the 28th plus a week is always next month
    }),
  );
  take(/\b(?:the )?day after(?: (?:t[ou]m+or+ow|kal))?\b|\bp[ar]+so+n?\b/, () => days.push((today) => [addDays(today, 2)]));
  take(/\bt[ou]m+[oa]r+[oa]*w+\b|\btmrw?\b|\btmw\b|\bka?l\b/, () => days.push((today) => [addDays(today, 1)]));
  take(/\btoday\b|\ba+j\b/, () => days.push((today) => [today]));
  return days;
}

function weekdayDates(weekday: number, isNext: boolean) {
  return (today: string) => {
    const wait = (weekday - new Date(today).getUTCDay() + 7) % 7;
    const first = addDays(today, wait);
    // "Friday" said on a Friday, or "next Friday": the first and the second one both make sense.
    return wait === 0 || isNext ? [first, addDays(first, 7)] : [first];
  };
}

/** "In one hour" counts from now. "One hour later" does too, unless it is about a booked ride. */
function readWait(take: Take): Pick<Reading, 'fromNow' | 'shift'> {
  let fromNow: number | null = null;
  let shift: number | null = null;
  const amount = String.raw`(\d{1,3}(?:\.5)?|half an?|an?|a+dh[ae]|derh|dedh|dairh|dha+i|adha+i|${anyWord})`;
  const units: [string, number][] = [
    ['(?:hours?|hrs?|ghant[aey]+)', 60],
    ['(?:minutes?|mins?|mint?s?)', 1],
  ];
  const toMinutes = (word: string, unit: number) => {
    if (/^half|^a+dh[ae]$/.test(word)) return unit / 2;
    if (/^d.*rh$|^dedh$/.test(word)) return unit * 1.5;
    if (/^a?dha+i$/.test(word)) return unit * 2.5;
    return /^an?$/.test(word) ? unit : toNumber(word) * unit;
  };
  for (const [unit, size] of units) {
    take(String.raw`\b(?:in|within) ${amount} ${unit}\b|\b${amount} ${unit} (?:mein|main|me|from now)\b`, (a, b) => (fromNow = toMinutes((a ?? b)!, size)));
    take(String.raw`\bafter ${amount} ${unit}\b|\b${amount} ${unit} (?:(?:ke|k) )?(?:baad|bad|later?|aage|agay)\b`, (a, b) => (shift = toMinutes((a ?? b)!, size)));
    take(String.raw`\b${amount} ${unit} (?:(?:se|ke|k) )?(?:p[ae]?hl[ae]y?|p[ae]hel[aey]+|earl(?:y|ier)|before|jaldi)\b`, (a) => (shift = -toMinutes(a!, size)));
  }
  take(/\b(?:right now|now|asap|immediately|abhi|abi|foran)\b/, () => (fromNow ??= shift ?? 0));
  if (fromNow === null && shift !== null && shift > 0) fromNow = shift;
  return { fromNow, shift };
}

function readTimes(take: Take): Mention[] {
  const times: Mention[] = [];
  const add = (hour: number, minute: number, part: string | undefined, isSure = true) => {
    if (hour <= 23 && minute <= 59) times.push({ hour, minute, part: (part as Part) ?? null, isSure });
  };
  const small = '(?: (?:ko|ke|k|ki|in the|at|around|about))*';
  const before = `(?:<(\\w+)>${small} )?\\b`; // "<morning> "
  const after = `(?: (?:${baje}))?(?: ?(am|pm)\\b|${small} <(\\w+)>)?`; // " baje <morning>", " am"

  take(`${before}(?:s[ae]+r?h?d?h?[ae]y?|half past) ${anyNumber}\\b${after}`, (a, n, b, c) => add(toNumber(n!), 30, b ?? c ?? a)); // sarhe 8
  take(`${before}(?:sa[wv]a|quarter past) ${anyNumber}\\b${after}`, (a, n, b, c) => add(toNumber(n!), 15, b ?? c ?? a)); // sawa 8
  take(`${before}(?:pa?u?[nw]?[ou]?n[ae]y?|quarter to) ${anyNumber}\\b${after}`, (a, n, b, c) => add(toNumber(n!) - 1 || 12, 45, b ?? c ?? a)); // paune 8
  take(`${before}(?:derh|dedh|dairh)\\b${after}`, (a, b, c) => add(1, 30, b ?? c ?? a));
  take(`${before}(?:dhai|dhaai|adhai)\\b${after}`, (a, b, c) => add(2, 30, b ?? c ?? a));
  take(`${before}(\\d\\d?)(?::| )([0-5]\\d)\\b${after}`, (a, h, m, b, c) => add(Number(h), Number(m), b ?? c ?? a)); // 8:30, 8 30
  take(`${before}(${anyWord}) (?:thirty)\\b${after}`, (a, h, b, c) => add(toNumber(h!), 30, b ?? c ?? a)); // eight thirty
  take(`${before}${anyNumber} ?(am|pm)\\b`, (_a, n, b) => add(toNumber(n!), 0, b)); // 8 am
  take(`${before}${anyNumber} (?:${baje})\\b(?:${small} <(\\w+)>)?`, (a, n, b) => add(toNumber(n!), 0, b ?? a)); // 8 baje
  take(`<(\\w+)>${small} (\\d\\d?)\\b`, (a, n) => add(Number(n), 0, a)); // <evening> 8
  take(`\\b(\\d\\d?)${small} <(\\w+)>`, (n, b) => add(Number(n), 0, b)); // 8 in the <evening>
  take(`\\b(?:at|by|around|about|before|after|till|until) ${anyNumber}\\b`, (n) => add(toNumber(n!), 0, undefined)); // at 8
  take(/\b(\d\d?)\b/, (n) => {
    if (Number(n) >= 1 && Number(n) <= 12) add(Number(n), 0, undefined, false); // "kal 8 comsats jana hai"
  });
  return times;
}

/** Has the rider said any time at all, clear or not? */
export const saysTime = (messages: string[]): boolean =>
  messages.map(read).some((reading) => reading.times.length > 0 || reading.fromNow !== null);

/** Does it name a day or a time, like "kal", "subah" or "at 8"? "Now" and "one hour later" name none. */
export function namesTime(message: string): boolean {
  const { days, times, parts } = read(message);
  return days.length > 0 || times.length > 0 || parts.length > 0;
}

/** The words that have nothing to do with a day or a time, without small ones like "the" or "please". */
export const otherWords = (message: string): string[] => read(message).others;
export const saysMoreThanTime = (message: string): boolean => otherWords(message).length > 0;

/** An answer like "8 am please", and nothing else. */
export const saysOnlyTime = (message: string): boolean => namesTime(message) && !saysMoreThanTime(message);

/** Is it about the time of a ride in any way? "Now" and "one hour later" are enough. */
export function saysWhen(message: string): boolean {
  const { fromNow, shift } = read(message);
  return fromNow !== null || shift !== null || namesTime(message);
}

/** Can the words mean this date and time? "8" fits 08:00 and 20:00, "8 am" and "subah" only one of them. */
export function canMean(words: string, { date, time }: Partial<ClockTime>, now: Date): boolean {
  const { days, times, parts } = read(words);
  if (days.length && !days.flatMap((dates) => dates(islamabadClock(now).date)).includes(date ?? '')) return false;
  if (!times.length && !parts.length) return true;
  if (!time) return false;
  const [hour, minute] = time.split(':').map(Number) as [number, number];
  if (!times.length) return parts.some((part) => hourInPart(hour % 12 || 12, part) === hour);
  return times.some((said) => {
    if (said.minute !== minute) return false;
    if (said.hour > 12 || said.hour === 0) return said.hour === hour;
    const part = said.part ?? (parts.length === 1 ? parts[0]! : null);
    return part ? hourInPart(said.hour, part) === hour : said.hour % 12 === hour % 12;
  });
}

/** The day and the time in a text of the app, like "8:00 AM", "Kal" or "G-11 Markaz to NUST, tomorrow (Fri 1 Jan) at 8:00 AM". */
export function clockIn(text: string, now: Date): Partial<ClockTime> {
  const { days: [day], times: [time] } = read(text);
  const hour = time?.part ? hourInPart(time.hour, time.part) : null;
  return {
    ...(day && { date: day(islamabadClock(now).date)[0]! }),
    ...(hour !== null && { time: `${twoDigits(hour)}:${twoDigits(time!.minute)}` }),
  };
}

// ----------------------------------------------------------------- The check

const twelveHours = (hour: number, minute: number) =>
  `${hour % 12 || 12}:${String(minute).padStart(2, '0')} ${hour < 12 ? 'AM' : 'PM'}`;

export interface EarlierRide {
  /** The day of the ride before this one in the same chat: "and back at 5 pm" can mean today or that day. */
  lastDay?: string | null | undefined;
  /** The booked ride that is changed now. What the rider doesn't mention stays as it was. */
  booked?: ClockTime | undefined;
}

/** [messages] are the rider's own messages about this one ride, oldest first. */
export function checkTime(messages: string[], chosen: ClockTime, now: Date, { lastDay, booked }: EarlierRide = {}): TimeCheck {
  // A change is read as if the rider had said the old date and time before.
  const said = booked ? [`${booked.date} ${twelveHours(...(booked.time.split(':').map(Number) as [number, number]))}`, ...messages] : messages;
  const readings = said.map(read).reverse(); // newest first: "no, make it 9" replaces an earlier 8
  const { date: today } = islamabadClock(now);
  const [hour, minute] = chosen.time.split(':').map(Number) as [number, number];

  const daySaid = readings.find((reading) => reading.days.length)?.days.flatMap((dates) => dates(today));

  const index = readings.findIndex((reading) => reading.times.length > 0 || reading.fromNow !== null || (booked && reading.shift !== null));
  if (index < 0) return { ok: false, problem: 'NO_TIME' };
  const reading = readings[index]!;
  const sure = reading.times.filter((time) => time.isSure);

  // "Make it one hour later": than the ride that is booked.
  if (booked && reading.shift !== null && !sure.length) {
    const moments = daySaid!.map((date) => fromIslamabadClock({ date, time: booked.time })!.getTime() + reading.shift! * minuteMs);
    if (moments.includes(fromIslamabadClock(chosen)!.getTime())) return { ok: true, isFromNow: false };
    const wanted = islamabadClock(new Date(moments[0]!));
    return { ok: false, problem: 'WRONG_TIME', said: `${wanted.date} ${wanted.time}` };
  }

  // "In 20 minutes" or "now". There is no AM or PM to ask for, only a moment to compare.
  if (reading.fromNow !== null && !sure.length) {
    const wait = (fromIslamabadClock(chosen)!.getTime() - now.getTime()) / minuteMs;
    if (wait >= reading.fromNow - 5 && wait <= Math.max(35, reading.fromNow + 15)) return { ok: true, isFromNow: true };
    const wanted = islamabadClock(new Date(now.getTime() + Math.max(15, reading.fromNow) * minuteMs));
    return { ok: false, problem: 'WRONG_TIME', said: `${wanted.date} ${wanted.time}` };
  }
  if (reading.isArrival) return { ok: false, problem: 'ARRIVAL_TIME' };

  // 1. Is it one of the times that the rider said?
  const times = sure.length ? sure : reading.times;
  const same = times.filter((time) => time.minute === minute && (time.hour > 12 ? time.hour === hour : time.hour % 12 === hour % 12));
  if (!same.length) {
    const first = times[0]!;
    return { ok: false, problem: 'WRONG_TIME', said: `${first.hour}:${String(first.minute).padStart(2, '0')}` };
  }

  // 2. Morning or evening? A later answer counts most, then the words next to the number, then the rest.
  const later = readings.slice(0, index).flatMap((other) => other.parts);
  const earlier = readings.slice(index + 1).flatMap((other) => other.parts);
  const possible = same.flatMap((time) => {
    if (time.hour > 12 || time.hour === 0) return [time.hour]; // 20:00
    const parts = [later, time.part ? [time.part] : [], reading.parts, earlier].find((words) => words.length) ?? [];
    const hours = [...new Set(parts.map((part) => hourInPart(time.hour, part)).filter((value) => value !== null))];
    return hours.length === 1 ? hours : [];
  });
  if (!possible.length) {
    // "Today at 8", said in the afternoon: 8 AM is over, so only 8 PM is left.
    const morning = fromIslamabadClock({ date: today, time: `${String(hour % 12).padStart(2, '0')}${chosen.time.slice(2)}` })!;
    const onlyEveningLeft = daySaid?.length === 1 && daySaid[0] === today && chosen.date === today && hour >= 12 && morning < now;
    if (!onlyEveningLeft) return { ok: false, problem: 'AM_OR_PM', hour: hour % 12 || 12, minute };
  } else if (!possible.includes(hour)) {
    return { ok: false, problem: 'WRONG_TIME', said: twelveHours(possible[0]!, minute) };
  }

  // 3. The day. "Tonight at 1" is already the next day on the calendar.
  const isAfterMidnight = hour <= 4 && [later, reading.parts, earlier].some((parts) => parts.includes('night'));
  const isOver = fromIslamabadClock({ date: today, time: chosen.time })! < now;
  if (!daySaid) {
    if (readings.some((other) => other.isVagueDay)) return { ok: false, problem: 'WHICH_DAY', isOver: false };
    if (isOver && !isAfterMidnight) return { ok: false, problem: 'WHICH_DAY', isOver: true };
    if (lastDay && lastDay !== today) return { ok: false, problem: 'WHICH_DAY', isOver: false };
  }
  const allowed = [...new Set((daySaid ?? [today]).flatMap((date) => (isAfterMidnight ? [date, addDays(date, 1)] : [date])))];
  if (allowed.includes(chosen.date)) return { ok: true, isFromNow: false };
  return { ok: false, problem: 'WRONG_DATE', said: daySaid ? allowed : [] };
}
