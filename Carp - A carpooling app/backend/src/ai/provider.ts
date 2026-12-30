// What every AI model must be able to do for Carp. The booking agent only knows this
// file, so the model can be changed with one line in backend/.env: AI_PROVIDER=...

import { env } from '../config.ts';
import { ollama } from './providers/ollama.ts';

/** A tool the AI may ask for. [parameters] is a JSON schema. */
export interface ToolSpec {
  name: string;
  description: string;
  parameters: object;
}

export interface ToolCall {
  name: string;
  input: unknown;
}

export type AiMessage =
  | { role: 'user'; text: string }
  | { role: 'assistant'; text: string; toolCalls?: ToolCall[] }
  | { role: 'tool'; tool: string; result: string };

export interface AiRequest {
  instructions: string;
  messages: AiMessage[];
  tools: ToolSpec[];
  /** If set, the AI has to fill in exactly this now. The answer is a tool call with its name. */
  form?: ToolSpec;
  signal: AbortSignal;
}

/** Either words for the rider, or tools that the AI wants to use first. */
export interface AiAnswer {
  text: string;
  toolCalls: ToolCall[];
}

export interface AiProvider {
  /** For the log, for example "ollama qwen3.5:9b". */
  name: string;
  /** Can it answer right now? */
  isReady(): Promise<boolean>;
  /** Only for an AI that has to be loaded first. The request looks like the ones that will follow. */
  load?(request: AiRequest): Promise<void>;
  ask(request: AiRequest): Promise<AiAnswer>;
}

/** The AI is not running, answers nonsense, or takes too long. */
export class AiUnavailable extends Error {}

const off: AiProvider = {
  name: 'off',
  isReady: async () => false,
  ask: async () => {
    throw new AiUnavailable('The AI is switched off in backend/.env.');
  },
};

function fromSettings(): AiProvider {
  switch (env.AI_PROVIDER) {
    case 'ollama':
      return ollama(env.AI_MODEL);
    case 'off':
      return off;
  }
}

let current = fromSettings();

export const aiProvider = (): AiProvider => current;

/** Lets tests use a scripted AI instead of a real one. */
export function useProvider(provider: AiProvider): void {
  current = provider;
}
