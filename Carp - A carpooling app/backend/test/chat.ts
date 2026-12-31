// Shared by the tests of the chat: a rider who writes, and a scripted AI that answers.
// test/ai/run.ts tests the real model.

import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { call, newRider, signUp, type Answer } from './helpers.ts';

const { isPostButton } = await import('../src/ai/phrases.ts');
const { useProvider } = await import('../src/ai/provider.ts');
const { fake, says, uses } = await import('../src/ai/providers/fake.ts');
const { addDays, islamabadClock } = await import('../src/ai/time-check.ts');

export { addDays, fake, islamabadClock, says, useProvider, uses };

export const tomorrow = () => addDays(islamabadClock(new Date()).date, 1);

/** The AI books G-11 to COMSATS tomorrow at 8 AM, apart from the [changes]. */
export const books = (changes: object = {}) => uses('create_booking', trip(changes));
const trip = (changes: object = {}) => ({ pickup: 'g11', dropoff: 'comsats', date: tomorrow(), time: '08:00', passengers: 1, vehicle: 'car', ...changes });

/** The AI fills in the form that it gets when it only talks about a ride. */
export const fills = (wants: string, changes: object = {}) => uses('ride_form', { rider_wants: wants, ...trip(changes) });

/** A new rider with an empty chat. */
export async function newChat() {
  const rider = await signUp(newRider());
  /** Sends a message and returns the answer that the rider sees. */
  async function ask(text: string) {
    const { status, body } = await send(text);
    assert.equal(status, 201, JSON.stringify(body));
    assert.equal(body.messages.length, 2);
    assert.equal(body.messages[0].text, text);
    return body.messages[1] as { text: string; choices: string[]; ride: any; offers: any[] };
  }
  const send = (text: string, requestKey: string = randomUUID()): Promise<Answer> => call('POST', '/ai/messages', { text, requestKey }, rider.token);
  return {
    rider,
    send,
    ask,
    /** The same, but if Carp asks "Should I post your ride?", the rider says yes. */
    async say(text: string) {
      const answer = await ask(text);
      return answer.choices.length === 1 && isPostButton(answer.choices[0]!) ? ask(answer.choices[0]!) : answer;
    },
    async rides() {
      return (await call('GET', '/rides?list=upcoming', undefined, rider.token)).body.rides as any[];
    },
  };
}
