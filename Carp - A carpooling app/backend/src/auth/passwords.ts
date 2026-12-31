// Passwords are never saved. We save a slow, salted fingerprint (scrypt) instead,
// so even someone who steals the database can't read them.

import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';

const scryptAsync = promisify<string, Buffer, number, { N: number; r: number; p: number; maxmem: number }, Buffer>(scrypt);

/**
 * How hard it is to make a fingerprint: about 32 MB of memory per login. Every fingerprint keeps the
 * cost that it was made with. Only the tests lower this, because they create hundreds of accounts.
 */
export const passwordCost = { N: 32768, r: 8, p: 3 };

async function fingerprint(password: string, salt: Buffer, { N, r, p }: typeof passwordCost): Promise<Buffer> {
  return scryptAsync(password.normalize('NFKC'), salt, 32, { N, r, p, maxmem: 256 * N * r });
}

export async function hashPassword(password: string): Promise<string> {
  const salt = randomBytes(16);
  const { N, r, p } = passwordCost;
  const hash = await fingerprint(password, salt, { N, r, p });
  return ['scrypt', N, r, p, salt.toString('base64'), hash.toString('base64')].join('$');
}

export async function isCorrectPassword(password: string, saved: string): Promise<boolean> {
  const [, N, r, p, salt, hash] = saved.split('$');
  const expected = Buffer.from(hash!, 'base64');
  const actual = await fingerprint(password, Buffer.from(salt!, 'base64'), { N: Number(N), r: Number(r), p: Number(p) });
  return timingSafeEqual(actual, expected);
}
