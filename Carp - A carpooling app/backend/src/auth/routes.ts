// POST /auth/signup, /auth/login, /auth/logout, /auth/forgot, /auth/reset

import { Router } from 'express';
import { ipKeyGenerator, rateLimit } from 'express-rate-limit';
import { z } from 'zod';
import { AppError } from '../errors.ts';
import { createUser, findLogin, findUser, signupInput } from '../users/users.ts';
import { requireLogin, tokenOf } from './guard.ts';
import { forgotInput, resetInput, resetPassword, sendCode } from './password-reset.ts';
import { hashPassword, isCorrectPassword } from './passwords.ts';
import { createSession, deleteSession } from './sessions.ts';

const minutes = 60_000;
const tooMany = (message: string) => () => {
  throw new AppError(429, 'TOO_MANY_TRIES', message);
};

// Ten wrong passwords or codes for one account from one network, then a 15 minute break.
const tenWrongTries = () =>
  rateLimit({
    windowMs: 15 * minutes,
    limit: 10,
    skipSuccessfulRequests: true,
    legacyHeaders: false,
    keyGenerator: (req) => `${ipKeyGenerator(req.ip ?? '')} ${String(req.body?.email ?? '').trim().toLowerCase()}`,
    handler: tooMany('Too many wrong tries. Please wait 15 minutes.'),
  });
// Somebody could also try a few common passwords on very many accounts.
const wrongTriesPerNetwork = rateLimit({
  windowMs: 15 * minutes,
  limit: 100,
  skipSuccessfulRequests: true,
  legacyHeaders: false,
  handler: tooMany('Too many wrong tries from this network. Please wait 15 minutes.'),
});
const loginLimit = tenWrongTries();
const resetLimit = tenWrongTries();

// A whole class can share one network, so this limit is higher.
const signupLimit = rateLimit({
  windowMs: 60 * minutes,
  limit: 60,
  legacyHeaders: false,
  handler: tooMany('Too many new accounts from this network. Please try again later.'),
});

// Each account has its own, lower limit in password-reset.ts.
const forgotLimit = rateLimit({
  windowMs: 60 * minutes,
  limit: 60,
  legacyHeaders: false,
  handler: tooMany('Too many codes for this network. Please try again later.'),
});

const loginInput = z.object({
  email: z.string('Please enter your email.'),
  password: z.string('Please enter your password.').max(100, 'Wrong email or password.'),
});

// Unknown emails are checked against this, so they take as long as known ones.
const nobody = await hashPassword('nobody has this password');

export const authRoutes = Router();

authRoutes.post('/auth/signup', signupLimit, async (req, res) => {
  const { password, ...user } = signupInput.parse(req.body);
  const id = await createUser({ ...user, passwordHash: await hashPassword(password) });
  res.status(201).json({ token: await createSession(id), user: await findUser(id) });
});

authRoutes.post('/auth/login', wrongTriesPerNetwork, loginLimit, async (req, res) => {
  const { email, password } = loginInput.parse(req.body);
  const login = await findLogin(email);
  const correct = await isCorrectPassword(password, login?.passwordHash ?? nobody);
  if (!login || !correct) throw new AppError(401, 'WRONG_LOGIN', 'Wrong email or password.');
  res.json({ token: await createSession(login.id), user: await findUser(login.id) });
});

authRoutes.post('/auth/logout', requireLogin(), async (req, res) => {
  await deleteSession(tokenOf(req)!);
  res.json({ ok: true });
});

/** The answer is the same whether the account exists or not. Only demo accounts get their code here. */
authRoutes.post('/auth/forgot', forgotLimit, async (req, res) => {
  const { email } = forgotInput.parse(req.body);
  res.json({ ok: true, ...(await sendCode(email)) });
});

/** A new password with the code from the email. It also logs in, and logs out every other phone. */
authRoutes.post('/auth/reset', wrongTriesPerNetwork, resetLimit, async (req, res) => {
  const id = await resetPassword(resetInput.parse(req.body));
  res.json({ token: await createSession(id), user: await findUser(id) });
});
