// The free AI model on this PC, through Ollama. scripts/ai.ps1 starts it.

import { z } from 'zod';
import { env } from '../../config.ts';
import { AiUnavailable, type AiMessage, type AiProvider } from '../provider.ts';

const chatAnswer = z.object({
  message: z.object({
    content: z.string().default(''),
    tool_calls: z.array(z.object({ function: z.object({ name: z.string(), arguments: z.unknown() }) })).default([]),
  }),
});
const modelList = z.object({ models: z.array(z.object({ name: z.string() })) });

function toOllama(message: AiMessage): object {
  switch (message.role) {
    case 'user':
      return { role: 'user', content: message.text };
    case 'assistant':
      return {
        role: 'assistant',
        content: message.text,
        tool_calls: message.toolCalls?.map((call, index) => ({
          type: 'function',
          function: { index, name: call.name, arguments: call.input },
        })),
      };
    case 'tool':
      return { role: 'tool', tool_name: message.tool, content: message.result };
  }
}

/** A filled-in form comes as text. If that was cut off, nothing is filled in. */
function readForm(text: string): unknown {
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}

async function send(path: string, body: object | undefined, signal: AbortSignal): Promise<unknown> {
  try {
    const response = await fetch(`${env.OLLAMA_URL}${path}`, {
      method: body ? 'POST' : 'GET',
      headers: body ? { 'Content-Type': 'application/json' } : {},
      body: body && JSON.stringify(body),
      signal,
    });
    if (!response.ok) throw new Error(`${response.status} ${(await response.text()).slice(0, 200)}`);
    return await response.json();
  } catch (error) {
    throw new AiUnavailable(`Ollama does not answer: ${(error as Error).message}`);
  }
}

export function ollama(model: string): AiProvider {
  let isLoading = false;
  return {
    name: `ollama ${model}`,

    async isReady() {
      if (isLoading) return false;
      try {
        const { models } = modelList.parse(await send('/api/ps', undefined, AbortSignal.timeout(3000)));
        return models.some((loaded) => loaded.name === model);
      } catch {
        return false;
      }
    },

    // The first answer after a start takes up to 2 minutes, because 6 GB have to get from the
    // disk to the graphics card. After that, answers take about 2 seconds.
    async load(request) {
      isLoading = true;
      try {
        await this.ask(request);
      } finally {
        isLoading = false;
      }
    },

    async ask({ instructions, messages, tools, form, signal }) {
      const answer = await send(
        '/api/chat',
        {
          model,
          messages: [{ role: 'system', content: instructions }, ...messages.map(toOllama)],
          tools: tools.map((tool) => ({ type: 'function', function: tool })),
          format: form?.parameters, // then Ollama lets the model write nothing but this JSON
          stream: false,
          think: false, // answers in seconds; the backend checks every booking anyway
          // Always the likeliest words. Qwen's own setting punishes repeated words, which spoils tool calls.
          options: { temperature: 0, seed: 1, presence_penalty: 0, num_predict: 400 },
        },
        signal,
      );
      const { message } = chatAnswer.parse(answer);
      if (form) return { text: '', toolCalls: [{ name: form.name, input: readForm(message.content) }] };
      return {
        text: message.content.trim(),
        toolCalls: message.tool_calls.map((call) => ({ name: call.function.name, input: call.function.arguments })),
      };
    },
  };
}
