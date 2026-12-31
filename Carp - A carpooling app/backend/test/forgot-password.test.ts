import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import { call, newRider, query, signUp, useBackend } from './helpers.ts';

const { hashPassword } = await import('../src/auth/passwords.ts');
const { useMailer } = await import('../src/mail.ts');
const { createUser } = await import('../src/users/users.ts');

const mails: { to: string; subject: string; text: string }[] = [];
const catchMails = async (mail: (typeof mails)[number]) => mails.push(mail);

useBackend();
beforeEach(() => {
  mails.length = 0;
  useMailer(catchMails);
});

let count = 0;
/** An account with an address that could be real. Its emails are caught above, so nothing is ever sent. */
async function newAccount() {
  const account = newRider({ email: `someone${++count}@mail.pk` });
  return { ...account, ...(await signUp(account)) };
}
const forgot = (email: string) => call('POST', '/auth/forgot', { email });
const reset = (email: string, code: string, password = 'a-new-password') => call('POST', '/auth/reset', { email, code, password });
const login = (email: string, password: string) => call('POST', '/auth/login', { email, password });
/** Asks for a code and reads it in the email. */
async function codeFor(email: string): Promise<string> {
  await forgot(email);
  return /\b\d{6}\b/.exec(mails.at(-1)!.text)![0];
}
/** As if this account asked for its codes some minutes ago. */
const wait = (id: number, minutes: number) =>
  query('UPDATE password_resets SET created_at = created_at - make_interval(mins => $2), expires_at = expires_at - make_interval(mins => $2) WHERE user_id = $1', [id, minutes]);
/** A code that is certainly wrong. */
const other = (code: string) => String((Number(code) + 1) % 1_000_000).padStart(6, '0');

test('a code from the email gives a new password and logs in', async () => {
  const { email, password, token, name, id } = await newAccount();
  const answer = await forgot(`  ${email.toUpperCase()} `);
  assert.deepEqual([answer.status, answer.body], [200, { ok: true }]); // the code is only in the email
  assert.equal(mails.length, 1);
  assert.equal(mails[0]!.to, email);
  const code = /\b\d{6}\b/.exec(mails[0]!.text)![0];
  assert.ok(mails[0]!.subject.includes(code) && mails[0]!.text.includes(name));

  const [saved] = await query<{ code_hash: string }>('SELECT code_hash FROM password_resets WHERE user_id = $1', [id]);
  assert.match(saved!.code_hash, /^scrypt\$/);

  assert.equal((await reset(email, other(code))).body.error.code, 'WRONG_CODE');
  const done = await reset(email, `${code.slice(0, 3)} ${code.slice(3)}`);
  assert.deepEqual([done.status, done.body.user.id], [200, id]);
  assert.equal((await call('GET', '/me', undefined, done.body.token)).status, 200);

  assert.equal((await call('GET', '/me', undefined, token)).status, 401); // the other phones are logged out
  assert.equal((await login(email, password)).status, 401);
  assert.equal((await login(email, 'a-new-password')).status, 200);
  assert.equal((await reset(email, code)).body.error.code, 'WRONG_CODE'); // it works once
});

test('the answer does not tell whether an account exists', async () => {
  const { email } = await newAccount();
  const [known, unknown] = [await forgot(email), await forgot('nobody@mail.pk')];
  assert.deepEqual(known, unknown);
  assert.equal(mails.length, 1);
  assert.deepEqual(await reset(email, '000000'), await reset('nobody@mail.pk', '000000'));
});

test('after five wrong tries the code is dead, also when they come at the same moment', async () => {
  const { email } = await newAccount();
  const code = await codeFor(email);
  const answers = await Promise.all(Array.from({ length: 5 }, () => reset(email, other(code))));
  assert.ok(answers.every((answer) => answer.body.error.code === 'WRONG_CODE'));
  assert.equal((await reset(email, code)).body.error.code, 'WRONG_CODE');
});

test('a code works for 15 minutes', async () => {
  const { email, id } = await newAccount();
  const code = await codeFor(email);
  await wait(id, 14);
  assert.equal((await reset(email, 'abc')).body.error.code, 'INVALID_INPUT');
  assert.equal((await reset(email, code, 'short')).body.error.code, 'INVALID_INPUT'); // the code still works after that
  await wait(id, 2);
  assert.equal((await reset(email, code)).body.error.code, 'WRONG_CODE');
});

test('one email a minute, ten a day, and only the newest code counts', async () => {
  const { email, id } = await newAccount();
  await Promise.all([forgot(email), forgot(email), forgot(email)]);
  assert.equal(mails.length, 1);
  const first = /\b\d{6}\b/.exec(mails[0]!.text)![0];
  await wait(id, 2);
  const second = await codeFor(email);
  assert.equal(mails.length, 2);
  if (first !== second) assert.equal((await reset(email, first)).body.error.code, 'WRONG_CODE');
  for (let i = 0; i < 12; i++) {
    await wait(id, 2);
    await forgot(email);
  }
  assert.equal(mails.length, 10);
  await wait(id, 24 * 60);
  await forgot(email);
  assert.equal(mails.length, 11);
});

test('two phones with the same code: only one of them sets the password', async () => {
  const { email } = await newAccount();
  const code = await codeFor(email);
  const answers = await Promise.all([reset(email, code, 'password-one'), reset(email, code, 'password-two')]);
  assert.deepEqual(answers.map((answer) => answer.status).sort(), [200, 400]);
});

test('a demo account shows its code in the app, but only while its password is the public one', async () => {
  const email = 'ayesha.tariq@example.com';
  await signUp(newRider({ email, password: 'demo1234' }));
  const isOnLoginScreen = async () => (await call('GET', '/config')).body.demoLogins.some((demo: { email: string }) => demo.email === email);
  assert.equal(await isOnLoginScreen(), true);
  const { body } = await forgot(email);
  assert.match(body.demoCode, /^\d{6}$/);
  assert.equal(mails.length, 0);
  assert.equal((await reset(email, body.demoCode, 'now-it-is-private')).status, 200);
  assert.equal(await isOnLoginScreen(), false); // that button would no longer work
  assert.equal((await forgot(email)).body.error.code, 'NO_MAILBOX');
});

test('made-up addresses get an honest answer instead of an email', async () => {
  for (const email of ['someone@example.com', 'someone@mail.example.org', 'someone@carp.test']) {
    assert.equal((await forgot(email)).body.error.code, 'NO_MAILBOX', email);
  }
  assert.equal((await forgot('someone@myexample.com')).status, 200);
});

test('the admin can not be reset, and without mail settings the app says so', async () => {
  await createUser({ name: 'Boss', email: 'boss@mail.pk', phone: '0300-0000000', role: 'admin', passwordHash: await hashPassword('test-password') });
  assert.deepEqual((await forgot('boss@mail.pk')).body, { ok: true });
  assert.equal(mails.length, 0);

  useMailer(null);
  const { email } = await newAccount();
  for (const address of [email, 'nobody@mail.pk']) {
    const answer = await forgot(address);
    assert.deepEqual([answer.status, answer.body.error.code], [503, 'NO_MAIL']);
  }
});

test('a mail server that fails does not stop the backend', async () => {
  useMailer(async () => {
    throw new Error('Invalid login');
  });
  const { email } = await newAccount();
  assert.equal((await forgot(email)).status, 200);
  assert.equal((await call('GET', '/health')).status, 200);
});

test('ten wrong codes from one network are enough', async () => {
  const { email } = await newAccount();
  const answers = [];
  for (let i = 0; i < 11; i++) answers.push(await reset(email, '123456'));
  assert.equal(answers.at(-1)!.body.error.code, 'TOO_MANY_TRIES');
});
