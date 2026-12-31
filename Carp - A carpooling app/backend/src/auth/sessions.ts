// A login gives the phone a random token. The database only keeps the token's fingerprint.

import { createHash, randomBytes } from 'node:crypto';
import { inTransaction, query } from '../db.ts';
import { findUser, type User } from '../users/users.ts';

const daysLoggedIn = 30;

const fingerprint = (token: string) => createHash('sha256').update(token).digest('hex');

export async function createSession(userId: number): Promise<string> {
  const token = randomBytes(32).toString('base64url');
  await query('DELETE FROM sessions WHERE user_id = $1 AND expires_at < now()', [userId]);
  await query(
    `INSERT INTO sessions (user_id, token_hash, expires_at) VALUES ($1, $2, now() + make_interval(days => $3))`,
    [userId, fingerprint(token), daysLoggedIn],
  );
  return token;
}

export async function findUserByToken(token: string): Promise<User | null> {
  const [session] = await query<{ userId: number }>(
    'SELECT user_id AS "userId" FROM sessions WHERE token_hash = $1 AND expires_at > now()',
    [fingerprint(token)],
  );
  return session ? findUser(session.userId) : null;
}

export async function deleteSession(token: string): Promise<void> {
  await query('DELETE FROM sessions WHERE token_hash = $1', [fingerprint(token)]);
}

/** Notifications for this login go to this phone from now on, and no longer to whoever used the phone before. */
export async function savePushId(token: string, pushId: string | null): Promise<void> {
  await inTransaction(async (db) => {
    await query('UPDATE sessions SET push_id = NULL WHERE push_id = $1', [pushId], db);
    await query('UPDATE sessions SET push_id = $2 WHERE token_hash = $1', [fingerprint(token), pushId], db);
  });
}
