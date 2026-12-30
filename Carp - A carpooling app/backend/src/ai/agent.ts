// The booking agent. The AI reads the chat and asks for tools, the backend runs them and
// gives the results back, until there is an answer for the rider.
//
// The AI only suggests. What counts is in the database: a ride is only called "booked" when
// the tool has saved it, and that sentence is written by the backend, not by the AI.

import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { allPlaces } from '../locations/places.ts';
import { placesIn } from '../locations/search.ts';
import { findRide, ridesOf } from '../rides/rides.ts';
import type { User } from '../users/users.ts';
import { languageOf, phrases, type Language } from './phrases.ts';
import { aiProvider, type AiMessage, type ToolCall, type ToolSpec } from './provider.ts';
import { saysTime, saysWhen } from './time-check.ts';
import { calendarFor, callsFrom, forms, runTool, toolSpecs, type Reply, type ToolContext } from './tools.ts';
import { asksAboutRides, asksForPrice, asksForWayBack, asksNeedlessly, asksToCancel, givesUp, isAsking, isYes, soundsLikeChange } from './words.ts';

const instructions = readFileSync(join(import.meta.dirname, 'instructions.md'), 'utf8');
const maxRounds = 8;
const maxMistakes = 3; // after that many wrong tool calls we ask the rider ourselves
const maxSeconds = 45;

export interface ChatLine {
  sender: 'rider' | 'assistant';
  text: string;
  choices: string[]; // the buttons below it
  rideId: number | null; // the ride that this line booked or cancelled
}

export interface ToolStep {
  tool: string;
  input: unknown;
  result: object;
  succeeded: boolean;
  milliseconds: number;
  model: string;
}

export interface Turn {
  rider: User;
  lines: ChatLine[]; // the chat so far, ending with the rider's new message
  requestKey: string;
  now: Date;
  log: (step: ToolStep) => Promise<void> | void;
}

export async function answerRider(turn: Turn): Promise<Reply> {
  const provider = aiProvider();
  const context = contextOf(turn);
  const facts = await factsIn(context);
  const messages: AiMessage[] = turn.lines.map((line) => ({ role: line.sender === 'rider' ? 'user' : 'assistant', text: line.text }));
  const newest = messages.length - 1;
  const request = {
    instructions: [instructions, calendarFor(turn.now), ...facts.hints].join('\n'),
    messages,
    tools: toolSpecs,
    signal: AbortSignal.timeout(maxSeconds * 1000),
  };
  const say = (phrase: Record<Language, string>) => reply(phrase[context.language]);
  const usedTools: string[] = [];
  let choices: string[] = [];
  let mistakes = 0;
  let isSecondTry = false;
  let claim: Claim = null;

  /** The AI only talks. If the rider's wish is clear, it has to act instead. */
  const actInstead = async (text: string): Promise<ToolCall[]> => {
    const fillIn = async (form: ToolSpec) => callsFrom((await provider.ask({ ...request, form })).toolCalls); // can't be answered with talk
    const asks = isAsking(text);
    if (facts.wantsToCancel && (claim === 'cancelled' || !asks)) return [{ name: 'cancel_booking', input: {} }];
    if (facts.asksAboutRides && !asks && !usedTools.length) return [{ name: 'list_my_bookings', input: {} }];

    const hasOnlyLooked = !choices.length && !mistakes && !usedTools.some((tool) => tool.includes('booking'));
    if (hasOnlyLooked) {
      if (facts.isComplete && (claim || !text || asks)) return fillIn(forms.ride);
      if (facts.hasOpenRide && (claim === 'changed' || (facts.soundsLikeChange && !asks))) return fillIn(forms.change);
      if (facts.hasDetails && asksNeedlessly(text)) return fillIn(forms.ride);
    }
    return claim === 'price' && facts.hasPlaces ? fillIn(forms.price) : [];
  };

  for (let round = 0; round < maxRounds && mistakes < maxMistakes; round++) {
    let { text, toolCalls } = await provider.ask(request);

    if (!toolCalls.length) {
      if (usedTools.includes('list_my_bookings') && !text.includes('?')) {
        const rides = await ridesOf(turn.rider, 'upcoming');
        return say(rides.length ? phrases.yourRides(rides) : phrases.noRides());
      }
      claim = claimIn(text, messages);
      toolCalls = await actInstead(text);
      if (toolCalls.length) text = '';
    }

    if (!toolCalls.length) {
      if (text && !claim) return reply(text, choices.length ? choices : timesIn(text));
      // The AI says something that it can't know, so its words are not shown.
      if (isSecondTry) break;
      isSecondTry = true;
      messages[newest] = { role: 'user', text: `${turn.lines[newest]!.text}\n\n${correction}` };
      continue;
    }

    messages.push({ role: 'assistant', text, toolCalls });
    choices = [];
    for (const { name, input } of toolCalls) {
      const started = performance.now();
      const outcome = await runTool(name, input, context);
      const milliseconds = Math.round(performance.now() - started);
      await turn.log({ tool: name, input, result: outcome.result, succeeded: outcome.succeeded, milliseconds, model: provider.name });
      if (outcome.reply) return outcome.reply;
      if (!outcome.succeeded) mistakes += 1;
      usedTools.push(name);
      choices.push(...(outcome.choices ?? []));
      messages.push({ role: 'tool', tool: name, result: JSON.stringify(outcome.result) });
    }
  }
  if (claim === 'cancelled') return say(phrases.notCancelled());
  const isChange = facts.hasOpenRide && (claim === 'changed' || usedTools.at(-1) === 'change_booking');
  return say(isChange ? phrases.notChanged() : phrases.sayItAgain());
}

/** Loads the AI and lets it read its instructions once, so that no rider has to wait for that. */
export async function loadAi(): Promise<void> {
  await aiProvider().load?.({
    instructions: `${instructions}\n${calendarFor(new Date())}`,
    messages: [{ role: 'user', text: 'hello' }],
    tools: toolSpecs,
    signal: AbortSignal.timeout(5 * 60_000),
  });
}

const reply = (text: string, choices: string[] = []): Reply => ({ text, choices: [...new Set(choices)].slice(0, 5), rideId: null });

const correction =
  '(Note from Carp, not from the rider: your last answer was thrown away, because it said something that no tool has done or told you. ' +
  'Use the right tool now, or ask the rider one short question.)';

// ------------------------------------------------------- Before the AI is asked

function contextOf({ rider, lines, requestKey, now }: Turn): ToolContext {
  // A new request starts after the last ride that was booked or cancelled. So "book the
  // return ride too" never takes over the old time by itself.
  const lastRide = lines.findLastIndex((line) => line.rideId !== null);
  const words = lines.slice(lastRide + 1).flatMap((line, index, all) => {
    if (line.sender !== 'rider') return [];
    // "Should I book it for tomorrow?" has one button. "Yes" means the same as pressing it.
    const choices = all[index - 1]?.choices ?? [];
    return choices.length === 1 && isYes(line.text) ? choices : [line.text];
  });
  return {
    rider,
    requestKey,
    words,
    chat: lines.map((line) => line.text).join('\n'),
    lastRideId: lines[lastRide]?.rideId ?? null,
    language: languageOf(words.join(' '), lines.filter((line) => line.sender === 'rider').map((line) => line.text).join(' ')),
    now,
  };
}

/** What the backend sees in the rider's words by itself. */
async function factsIn({ words, language, lastRideId }: ToolContext) {
  const text = words.join(' ');
  const newest = words.at(-1) ?? '';
  const places = placesIn(text, await allPlaces()).length;
  const hasPlaces = places >= 2;
  const lastRide = lastRideId === null ? null : await findRide(lastRideId);
  const hasOpenRide = lastRide?.status === 'requested' || lastRide?.status === 'accepted';

  const name = { english: 'English', urdu: 'Roman Urdu' }[language];
  const hints = [`The rider writes ${name}. All your questions and answers are in ${name}.`];
  if (lastRide && !hasPlaces) {
    const [home, there] = [lastRide.pickup.name, lastRide.dropoff.name];
    hints.push(`The last ride in this chat goes from ${home} to ${there}. A return ride (wapsi) goes from ${there} to ${home}.`);
  }
  const wantsPrice = asksForPrice(newest);
  return {
    hints,
    hasPlaces,
    hasOpenRide, // the last ride in this chat can still be changed or cancelled
    /** Pickup, drop-off and time are there, and the rider doesn't just ask what it costs. */
    isComplete: (hasPlaces || (lastRide !== null && asksForWayBack(text))) && saysTime(words) && !wantsPrice,
    hasDetails: (places > 0 || saysTime(words)) && !wantsPrice,
    soundsLikeChange: soundsLikeChange(newest) || saysWhen(newest),
    wantsToCancel: asksToCancel(newest) || (hasOpenRide && givesUp(newest)),
    asksAboutRides: asksAboutRides(newest) && !places,
  };
}

// -------------------------------------------------------- The AI's own words

type Claim = 'booked' | 'cancelled' | 'changed' | 'price' | null;

const negation = /\b(?:not|no|nothing|none|never|nahi|nahin|nai|yet|once|after|before|until|if|when|agar|jab)\b|n't/i;
const offer = /\b(?:can|could|only|help|to book|to cancel|to change|tell|please|want|need|sirf|sakt[aie]|madad|bata\w*)\b/i;
const isDone = String.raw`\b(?:ho ?g\w+|ho ?chuk\w+|(?:ka?r ?)?di(?:a|y\w+)?|ka?r ?raha)\b`; // "ho gayi", "kar di", "kar raha hoon"
const cancelled = new RegExp(String.raw`\bcancell?ed\b|\bcancel\b.*${isDone}`, 'i');
const booked = new RegExp(String.raw`\b(?:booked|confirmed|reserved|arranged|scheduled)\b|\b(?:book|booking|confirm)\b.*${isDone}`, 'i');
const changed = new RegExp(
  String.raw`\b(?:updated|changed|rescheduled|modified|moved|adjusted|postponed|done|all set|set (?:to|for|at))\b|\b(?:update|change|tabdeel|badal)\b.*${isDone}` +
    String.raw`|\b(?:ho ?ga?y[aie]\w*|ho ?chuk\w+|ka?r ?di(?:a|y\w+)?)\b`, // "time 9 baje kar diya gaya hai"
  'i',
);
const amount = /\b(?:rs|pkr|rupees|rup[aie]+y?[ae]?)\.? ?(\d[\d,]*)|(\d[\d,]*) ?(?:(?:rs|pkr|rupees|rup[aie]+y?[ae]?)\b|\/-)/gi;

/**
 * Does the AI say that something was booked, cancelled or changed, or name a price that no tool
 * has given? Only the backend knows these things. Also finds "I am booking your ride now".
 */
export function claimIn(text: string, messages: AiMessage[] = []): Claim {
  const sentences = text.split(/(?<=[.!?\n])\s*/).filter((sentence) => !sentence.includes('?') && !negation.test(sentence));
  const says = (pattern: RegExp, topic: RegExp) => sentences.some((sentence) => pattern.test(sentence) || (topic.test(sentence) && !offer.test(sentence)));
  if (says(cancelled, /\bcancel/i)) return 'cancelled';
  if (says(booked, /\b(?:book|confirm|reserv)/i)) return 'booked';
  if (says(changed, /\b(?:updat|chang|reschedul)/i)) return 'changed';
  const known = messages.map((message) => (message.role === 'tool' ? message.result : message.text)).join('\n').replaceAll(',', '');
  const prices = [...text.matchAll(amount)].map((match) => (match[1] ?? match[2])!.replaceAll(',', ''));
  return prices.some((price) => !known.includes(price)) ? 'price' : null;
}

/** "8 AM or 8 PM?" in the AI's own words: both become buttons. */
function timesIn(text: string): string[] {
  const times = text.match(/\b\d{1,2}(?::\d\d)? ?[ap]m\b|\b(?:subah|dopahar|shaam|raat) \d{1,2}(?::\d\d)? baje\b/gi) ?? [];
  return text.includes('?') && times.length > 1 ? times : [];
}
