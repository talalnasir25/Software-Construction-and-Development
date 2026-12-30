// GET /ai/status, and GET, POST and DELETE /ai/messages. For riders only.

import { Router } from 'express';
import { rateLimit } from 'express-rate-limit';
import { z } from 'zod';
import { currentUser, requireLogin } from '../auth/guard.ts';
import { AppError } from '../errors.ts';
import { messagesOf, sendMessage, startOver } from './chat.ts';
import { aiProvider } from './provider.ts';

const messageInput = z.object({
  text: z.string('Please type a message.').trim().min(1, 'Please type a message.').max(500, 'Please use at most 500 characters.'),
  requestKey: z.string().min(8).max(80),
});

const chatLimit = rateLimit({
  windowMs: 60_000,
  limit: 15,
  legacyHeaders: false,
  keyGenerator: (_req, res) => `rider ${currentUser(res).id}`,
  handler: () => {
    throw new AppError(429, 'TOO_MANY_MESSAGES', 'That was a lot of messages. Please wait a minute.');
  },
});

export const aiRoutes = Router();

aiRoutes.get('/ai/status', requireLogin('rider'), async (_req, res) => {
  res.json({ available: await aiProvider().isReady() });
});

aiRoutes.get('/ai/messages', requireLogin('rider'), async (_req, res) => {
  const [available, messages] = await Promise.all([aiProvider().isReady(), messagesOf(currentUser(res))]);
  res.json({ available, messages });
});

aiRoutes.post('/ai/messages', requireLogin('rider'), chatLimit, async (req, res) => {
  const { text, requestKey } = messageInput.parse(req.body);
  res.status(201).json({ messages: await sendMessage(currentUser(res), text, requestKey) });
});

aiRoutes.delete('/ai/messages', requireLogin('rider'), async (_req, res) => {
  await startOver(currentUser(res).id);
  res.json({ ok: true });
});
