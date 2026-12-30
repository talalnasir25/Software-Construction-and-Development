// The admin account comes from backend/.env, so its password is never in Git or in a
// database dump. Changing the password there and restarting changes it here too.

import { hashPassword, isCorrectPassword } from '../auth/passwords.ts';
import { env } from '../config.ts';
import { query } from '../db.ts';
import { createUser } from './users.ts';

export async function setUpAdmin(): Promise<void> {
  const { ADMIN_EMAIL: email, ADMIN_PASSWORD: password } = env;
  if (!password) return;
  const [admin] = await query<{ id: number; email: string; passwordHash: string }>(
    `SELECT id, email, password_hash AS "passwordHash" FROM users WHERE role = 'admin' ORDER BY id LIMIT 1`,
  );
  if (!admin) {
    await createUser({ name: 'Carp Admin', email, phone: '0300-0000000', role: 'admin', passwordHash: await hashPassword(password) });
    return;
  }
  if (admin.email === email && (await isCorrectPassword(password, admin.passwordHash))) return;
  await query('UPDATE users SET email = $2, password_hash = $3 WHERE id = $1', [admin.id, email, await hashPassword(password)]);
  await query('DELETE FROM sessions WHERE user_id = $1', [admin.id]); // the old password's logins end
}
