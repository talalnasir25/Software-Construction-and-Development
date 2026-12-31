import assert from 'node:assert/strict';
import { test } from 'node:test';
import { call, newDriver, newRider, query, realPasswordCost, signUp, useBackend } from './helpers.ts';

const { hashPassword, isCorrectPassword, passwordCost } = await import('../src/auth/passwords.ts');

useBackend();

test('a rider can sign up, log in, read the profile and log out', async () => {
  const account = newRider({ email: 'Sana@Example.com', phone: '+92 300 0000009' });
  const created = await call('POST', '/auth/signup', account);
  assert.equal(created.status, 201);
  assert.equal(created.body.user.email, 'sana@example.com');
  assert.equal(created.body.user.phone, '0300-0000009');
  assert.equal(created.body.user.role, 'rider');
  assert.equal(JSON.stringify(created.body).includes('password'), false);

  const login = await call('POST', '/auth/login', { email: ' SANA@example.com ', password: account.password });
  assert.equal(login.status, 200);
  const me = await call('GET', '/me', undefined, login.body.token);
  assert.equal(me.body.user.name, account.name);

  await call('POST', '/auth/logout', {}, login.body.token);
  assert.equal((await call('GET', '/me', undefined, login.body.token)).status, 401);
  assert.equal((await call('GET', '/me', undefined, created.body.token)).status, 200); // the other phone stays logged in
});

test('a driver signs up with a vehicle', async () => {
  const { token } = await signUp(newDriver({ vehicle: { type: 'bike', model: 'Honda CD 70', color: 'Red', plate: 'ict-21-555', seats: 1 } }));
  const me = await call('GET', '/me', undefined, token);
  assert.deepEqual(me.body.user.vehicle, { type: 'bike', model: 'Honda CD 70', color: 'Red', plate: 'ICT-21-555', seats: 1 });
  assert.equal(me.body.user.isOnline, false);
});

test('wrong logins are refused with the same message', async () => {
  const account = newRider();
  await signUp(account);
  const wrongPassword = await call('POST', '/auth/login', { email: account.email, password: 'wrong-password' });
  const unknownEmail = await call('POST', '/auth/login', { email: 'nobody@example.com', password: 'wrong-password' });
  assert.equal(wrongPassword.status, 401);
  assert.deepEqual(wrongPassword.body, unknownEmail.body);
});

test('ten wrong passwords lock the account for a while', async () => {
  const account = newRider();
  await signUp(account);
  const tries = [];
  for (let i = 0; i < 11; i++) tries.push(call('POST', '/auth/login', { email: account.email, password: 'wrong-password' }));
  const codes = (await Promise.all(tries)).map((answer) => answer.body.error.code);
  assert.equal(codes.filter((code) => code === 'WRONG_LOGIN').length, 10);
  assert.equal(codes.filter((code) => code === 'TOO_MANY_TRIES').length, 1);
});

test('bad sign ups are refused with a readable message', async () => {
  const taken = newRider();
  await signUp(taken);
  const driver = newDriver();
  await signUp(driver);
  const cases: [object, string][] = [
    [newRider({ email: taken.email.toUpperCase() }), 'EMAIL_TAKEN'],
    [newDriver({ vehicle: driver.vehicle }), 'PLATE_TAKEN'],
    [newRider({ role: 'admin' }), 'INVALID_INPUT'],
    [newRider({ email: 'not-an-email' }), 'INVALID_INPUT'],
    [newRider({ password: 'short' }), 'INVALID_INPUT'],
    [newRider({ phone: '12345' }), 'INVALID_INPUT'],
    [newRider({ name: ' ' }), 'INVALID_INPUT'],
    [newDriver({ vehicle: undefined }), 'INVALID_INPUT'],
    [newDriver({ vehicle: { type: 'bike', model: 'Honda', color: 'Red', plate: 'ABC-1', seats: 2 } }), 'INVALID_INPUT'],
    [{}, 'INVALID_INPUT'],
  ];
  for (const [account, code] of cases) {
    const { status, body } = await call('POST', '/auth/signup', account);
    assert.equal(body.error?.code, code, JSON.stringify({ account, body }));
    assert.ok(status >= 400 && status < 500);
    assert.match(body.error.message, /^[A-Z].*\.$/);
  }
});

test('the profile and the vehicle can be edited, but only by the right role', async () => {
  const driver = await signUp(newDriver());
  const rider = await signUp(newRider());

  const profile = await call('PATCH', '/me', { name: 'New Name', phone: '0300 0000 003', role: 'admin' }, rider.token);
  assert.equal(profile.body.user.name, 'New Name');
  assert.equal(profile.body.user.role, 'rider'); // extra fields change nothing

  const vehicle = { type: 'car', model: 'Honda City', color: 'Black', plate: 'NEW-2024', seats: 3 };
  assert.deepEqual((await call('PUT', '/me/vehicle', vehicle, driver.token)).body.user.vehicle, vehicle);
  assert.equal((await call('PUT', '/me/vehicle', vehicle, rider.token)).status, 403);
  assert.equal((await call('PUT', '/me/vehicle', vehicle)).status, 401);
  assert.equal((await call('GET', '/me', undefined, 'made-up-token')).status, 401);
});

test('a real password hash is expensive to guess', async () => {
  const cheap = { ...passwordCost };
  Object.assign(passwordCost, realPasswordCost);
  const saved = await hashPassword('test-password');
  Object.assign(passwordCost, cheap);
  assert.match(saved, /^scrypt\$32768\$8\$3\$/);
  assert.equal(await isCorrectPassword('test-password', saved), true); // it keeps the cost that it was made with
  assert.equal(await isCorrectPassword('test-passwort', saved), false);
});

test('passwords and tokens are not readable in the database', async () => {
  const account = newRider();
  const { token, id } = await signUp(account);
  const [user] = await query<{ password_hash: string }>('SELECT password_hash FROM users WHERE id = $1', [id]);
  const [session] = await query<{ token_hash: string }>('SELECT token_hash FROM sessions WHERE user_id = $1', [id]);
  assert.match(user!.password_hash, /^scrypt\$/);
  assert.equal(user!.password_hash.includes(account.password), false);
  assert.notEqual(session!.token_hash, token);
});
