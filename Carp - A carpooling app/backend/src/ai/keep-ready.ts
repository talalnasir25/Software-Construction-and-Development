// Loads the AI in the background when the backend starts, and again if it was restarted.
// Until it is ready, the app tells riders to use the booking form.

import { setTimeout as wait } from 'node:timers/promises';
import { loadAi } from './agent.ts';
import { aiProvider } from './provider.ts';

let ready = false;

/** What the last look showed. start.cmd waits for it. */
export const isAiReady = (): boolean => ready;

export async function keepAiReady(): Promise<never> {
  const log = (text: string) => console.log(new Date().toISOString(), `AI: ${text}`);
  let lastProblem = '';
  for (;;) {
    let isReady = await aiProvider().isReady();
    if (!isReady) {
      ready = false;
      try {
        await loadAi();
        isReady = await aiProvider().isReady();
        if (isReady) log(`${aiProvider().name} is ready.`);
        lastProblem = '';
      } catch (error) {
        const { message } = error as Error;
        if (message !== lastProblem) log(message); // not the same line every few seconds
        lastProblem = message;
      }
    }
    ready = isReady;
    await wait(15_000);
  }
}
