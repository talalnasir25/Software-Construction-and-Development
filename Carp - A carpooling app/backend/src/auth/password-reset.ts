// For people who forgot their password: a 6-digit code goes to their email, and with it they choose
// a new one.
//
// The app gets the same answer for every email, so nobody can find out who has an account. The demo
// accounts have no mailbox and a public password, so their code is shown in the app instead.

import { randomInt } from 'node:crypto';
import { z } from 'zod';
import { inTransaction, query } from '../db.ts';
import { isDemoAccount } from '../demo/accounts.ts';
import { AppError } from '../errors.ts';
import { canSendMail, isMadeUp, sendMail } from '../mail.ts';
import { emailInput, newPassword } from '../users/users.ts';
import { hashPassword, isCorrectPassword } from './passwords.ts';

const minutesValid = 15;
const triesPerCode = 5;
const codesPerDay = 10;

export const forgotInput = z.object({ email: emailInput });

export const resetInput = z.object({
  email: emailInput,
  code: z.string('Please enter the code.').transform((text) => text.replace(/\D/g, '')).refine((code) => code.length === 6, 'The code has 6 digits.'),
  password: newPassword,
});

// Unknown emails and used codes are checked against this, so they take as long as real ones.
const noCode = await hashPassword('no code');

/** Sends a code. Returns it only for a demo account. */
export async function sendCode(email: string): Promise<{ demoCode?: string }> {
  const isDemo = await isDemoAccount(email);
  if (!isDemo && isMadeUp(email)) {
    throw new AppError(400, 'NO_MAILBOX', "This is a made-up address, so it can't get emails. Please create a new account.");
  }
  if (!isDemo && !canSendMail()) {
    throw new AppError(503, 'NO_MAIL', "This server can't send emails yet, so it can't send you a code.");
  }

  const code = String(randomInt(1_000_000)).padStart(6, '0');
  const codeHash = await hashPassword(code);
  const saved = await inTransaction(async (db) => {
    // Locks the account, so that many requests at the same moment still make only one code.
    const [user] = await query<{ id: number; name: string }>(
      `SELECT id, full_name AS name FROM users WHERE email = $1 AND is_active AND role <> 'admin' FOR UPDATE`,
      [email],
      db,
    );
    if (!user) return null;
    await query(`DELETE FROM password_resets WHERE user_id = $1 AND created_at < now() - interval '1 day'`, [user.id], db);
    const [recent] = await query<{ today: number; justNow: boolean }>(
      `SELECT count(*) AS today, coalesce(bool_or(created_at > now() - interval '1 minute'), false) AS "justNow"
       FROM password_resets WHERE user_id = $1`,
      [user.id],
      db,
    );
    if (!isDemo && (recent!.justNow || recent!.today >= codesPerDay)) return null; // the last code still works
    await query('INSERT INTO password_resets (user_id, code_hash, expires_at) VALUES ($1, $2, now() + make_interval(mins => $3))', [
      user.id, codeHash, minutesValid,
    ], db);
    return user;
  });
  if (isDemo) return saved ? { demoCode: code } : {};
  if (saved) {
    sendMail({
      to: email,
      subject: `${code} is your code for Carp`,
      text: [
        `Hello ${saved.name},`,
        `your code for a new password is ${code}. It works for ${minutesValid} minutes.`,
        "If you didn't ask for it, you can ignore this email. Your password stays the same. Never give this code to anyone.",
        'Carp',
      ].join('\n\n'),
    });
  }
  return {};
}

const wrongCode = () => new AppError(400, 'WRONG_CODE', 'This code is wrong or too old. Please check it, or ask for a new one.');

/** Saves the new password and ends every login of this account. Returns the user's id. */
export async function resetPassword({ email, code, password }: z.infer<typeof resetInput>): Promise<number> {
  // Counts the try before the code is checked, so many tries at the same moment don't help either.
  const [reset] = await query<{ id: number; userId: number; codeHash: string }>(
    `UPDATE password_resets SET tries = tries + 1
     WHERE id = (SELECT max(r.id) FROM password_resets r JOIN users u ON u.id = r.user_id WHERE u.email = $1 AND u.is_active)
       AND tries < $2 AND expires_at > now()
     RETURNING id, user_id AS "userId", code_hash AS "codeHash"`,
    [email, triesPerCode],
  );
  const isCorrect = await isCorrectPassword(code, reset?.codeHash ?? noCode);
  if (!reset || !isCorrect) throw wrongCode();

  const passwordHash = await hashPassword(password);
  return inTransaction(async (db) => {
    const used = await query('DELETE FROM password_resets WHERE id = $1 RETURNING id', [reset.id], db);
    if (!used.length) throw wrongCode(); // the same code was sent twice at the same moment
    await query('DELETE FROM password_resets WHERE user_id = $1', [reset.userId], db);
    await query('UPDATE users SET password_hash = $2 WHERE id = $1', [reset.userId, passwordHash], db);
    await query('DELETE FROM sessions WHERE user_id = $1', [reset.userId], db);
    return reset.userId;
  });
}
