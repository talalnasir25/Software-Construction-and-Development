// Saves the chat and makes sure that every message is answered exactly once.

import { inTransaction, query, type Db } from '../db.ts';
import { AppError } from '../errors.ts';
import { offersShown, type Offer, type OfferNearby } from '../offers/offers.ts';
import { findRide, rideFor, type Ride } from '../rides/rides.ts';
import type { User } from '../users/users.ts';
import { answerRider, type ChatLine } from './agent.ts';
import { AiUnavailable } from './provider.ts';

const rememberedLines = 14; // more would make the local AI slow

interface SavedMessage {
  id: number;
  sender: 'rider' | 'assistant';
  text: string;
  choices: string[];
  rideId: number | null;
  offers: OfferNearby[];
  createdAt: Date;
}

/** A message as the app shows it. A booking comes with its ride, so the app can draw a card. */
export interface ChatMessage extends Omit<SavedMessage, 'rideId' | 'offers'> {
  ride: Ride | null;
  offers: (Offer & OfferNearby)[]; // the first choices take them, in the same order
}

const selectMessage = `
  SELECT id, sender, text, choices, ride_id AS "rideId", offers, created_at AS "createdAt" FROM ai_messages`;

async function forApp(rider: User, { rideId, offers, ...message }: SavedMessage): Promise<ChatMessage> {
  const ride = rideId === null ? null : await findRide(rideId);
  return { ...message, ride: ride && rideFor(rider, ride), offers: await offersShown(offers) };
}

async function latestConversation(riderId: number, db?: Db): Promise<number | undefined> {
  const [latest] = await query<{ id: number }>('SELECT id FROM ai_conversations WHERE rider_id = $1 ORDER BY id DESC LIMIT 1', [riderId], db);
  return latest?.id;
}

async function currentConversation(riderId: number): Promise<number> {
  const latest = await latestConversation(riderId);
  if (latest !== undefined) return latest;
  // A rider's very first message. The lock stops two of them from opening two conversations.
  return inTransaction(async (db) => {
    await query('SELECT id FROM users WHERE id = $1 FOR UPDATE', [riderId], db);
    return (await latestConversation(riderId, db)) ?? (await startOver(riderId, db));
  });
}

export async function startOver(riderId: number, db?: Db): Promise<number> {
  const [created] = await query<{ id: number }>('INSERT INTO ai_conversations (rider_id) VALUES ($1) RETURNING id', [riderId], db);
  return created!.id;
}

export async function messagesOf(rider: User): Promise<ChatMessage[]> {
  const conversation = await currentConversation(rider.id);
  const saved = await query<SavedMessage>(`${selectMessage} WHERE conversation_id = $1 ORDER BY id DESC LIMIT 50`, [conversation]);
  return Promise.all(saved.reverse().map((message) => forApp(rider, message)));
}

// The message that is being answered right now, for each rider.
const running = new Map<number, { messageId: number; answer: Promise<SavedMessage> }>();

/** Saves the rider's message and returns it together with the answer. */
export async function sendMessage(rider: User, text: string, requestKey: string): Promise<ChatMessage[]> {
  const conversation = await currentConversation(rider.id);
  await query(
    `INSERT INTO ai_messages (conversation_id, sender, text, request_key) VALUES ($1, 'rider', $2, $3)
     ON CONFLICT (conversation_id, request_key) DO NOTHING`,
    [conversation, text, requestKey],
  );
  const [message] = await query<SavedMessage>(`${selectMessage} WHERE conversation_id = $1 AND request_key = $2`, [conversation, requestKey]);

  // Sent twice, because the first answer got lost on the way: show the same answer again.
  const [saved] = await query<SavedMessage>(`${selectMessage} WHERE answers = $1`, [message!.id]);
  if (saved) return Promise.all([message!, saved].map((one) => forApp(rider, one)));

  const current = running.get(rider.id);
  if (current && current.messageId !== message!.id) {
    await query('DELETE FROM ai_messages WHERE id = $1', [message!.id]);
    throw new AppError(409, 'BUSY', 'Please wait, I am still working on your last message.');
  }
  const answer = current?.answer ?? answerMessage(rider, conversation, message!.id);
  running.set(rider.id, { messageId: message!.id, answer });
  try {
    return await Promise.all([forApp(rider, message!), answer.then((one) => forApp(rider, one))]);
  } finally {
    running.delete(rider.id);
  }
}

async function answerMessage(rider: User, conversation: number, messageId: number): Promise<SavedMessage> {
  const lines = await query<ChatLine>(
    `SELECT m.sender, m.text, m.choices, m.ride_id AS "rideId", m.offers,
            (SELECT json_build_object('name', t.tool, 'input', t.input) FROM ai_tool_calls t
             WHERE t.message_id = m.answers ORDER BY t.id DESC LIMIT 1) AS "lastCall"
     FROM ai_messages m WHERE m.conversation_id = $1 AND m.id <= $2 ORDER BY m.id DESC LIMIT $3`,
    [conversation, messageId, rememberedLines],
  );
  try {
    const reply = await answerRider({
      rider,
      lines: lines.reverse(),
      requestKey: `chat-${messageId}`,
      now: new Date(),
      log: async ({ tool, input, result, succeeded, milliseconds, model }) => {
        await query(
          'INSERT INTO ai_tool_calls (message_id, tool, input, result, succeeded, milliseconds, model) VALUES ($1, $2, $3, $4, $5, $6, $7)',
          [messageId, tool, JSON.stringify(input ?? null), JSON.stringify(result), succeeded, milliseconds, model],
        );
      },
    });
    const [saved] = await query<SavedMessage>(
      `INSERT INTO ai_messages (conversation_id, sender, text, choices, ride_id, offers, answers) VALUES ($1, 'assistant', $2, $3, $4, $5, $6)
       RETURNING id, sender, text, choices, ride_id AS "rideId", offers, created_at AS "createdAt"`,
      [conversation, reply.text, reply.choices, reply.rideId, JSON.stringify(reply.offers ?? []), messageId],
    );
    return saved!;
  } catch (error) {
    // Nothing was booked, because a booking is answered without asking the AI again. The app keeps
    // the text and can send it once more.
    await query('DELETE FROM ai_messages WHERE id = $1', [messageId]);
    if (!(error instanceof AiUnavailable)) throw error;
    console.error(new Date().toISOString(), 'AI:', error.message);
    throw new AppError(503, 'AI_UNAVAILABLE', "Chat booking isn't available right now. Please use the booking form.");
  }
}
