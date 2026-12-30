// An AI that says exactly what a test tells it to say. With it, the tests can check what
// the backend does when an AI is wrong, without waiting for a real model.

import type { AiAnswer, AiProvider, AiRequest } from '../provider.ts';

export type FakeStep = AiAnswer | ((request: AiRequest) => AiAnswer | Promise<AiAnswer>);

export interface FakeProvider extends AiProvider {
  /** Everything that was sent to the AI. */
  requests: AiRequest[];
}

export const says = (text: string): AiAnswer => ({ text, toolCalls: [] });
export const uses = (name: string, input: unknown = {}): AiAnswer => ({ text: '', toolCalls: [{ name, input }] });

/** Goes through the steps one by one. The last step repeats, like an AI that never learns. */
export function fake(...steps: FakeStep[]): FakeProvider {
  const requests: AiRequest[] = [];
  return {
    name: 'fake',
    requests,
    isReady: async () => true,
    async ask(request) {
      const step = steps[Math.min(requests.length, steps.length - 1)]!;
      requests.push({ ...request, messages: [...request.messages] });
      return typeof step === 'function' ? step(request) : step;
    },
  };
}
