import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bookAs, call, newRider, onlineDriver, signUp, step, useBackend, type Person } from './helpers.ts';

let rider: Person;
let driver: Person;

useBackend(async () => {
  [rider, driver] = await Promise.all([signUp(newRider()), onlineDriver()]);
});

const rate = (ride: { id: number }, person: Person, body: object) => call('PUT', `/rides/${ride.id}/rating`, body, person.token);
const openRide = async (ride: { id: number }, person: Person) => (await call('GET', `/rides/${ride.id}`, undefined, person.token)).body.ride;
const me = async (person: Person) => (await call('GET', '/me', undefined, person.token)).body.user;

async function completedRide(person = rider, by = driver) {
  const ride = await bookAs(person);
  for (const name of ['accept', 'start', 'complete']) assert.equal((await step(ride, name, by)).status, 200, name);
  return ride;
}

test('rider and driver rate each other, and the average is right', async () => {
  assert.equal((await me(driver)).rating, null);
  const [first, second] = [await completedRide(), await completedRide()];
  const answer = await rate(first, rider, { stars: 5, comment: '  Friendly and on time ' });
  assert.equal(answer.status, 200);
  assert.deepEqual(answer.body.ride.ratings.byRider, { stars: 5, comment: 'Friendly and on time' });
  await rate(second, rider, { stars: 4 });
  await rate(first, driver, { stars: 3 });

  assert.deepEqual((await me(driver)).rating, { average: 4.5, count: 2 });
  assert.deepEqual((await me(rider)).rating, { average: 3, count: 1 });
  const seen = await openRide(first, rider);
  assert.deepEqual([seen.driver.rating, seen.rider.rating], [{ average: 4.5, count: 2 }, { average: 3, count: 1 }]);
});

test('a rating can be changed, but still counts once', async () => {
  const person = await signUp(newRider());
  const ride = await completedRide(person);
  const before = (await me(driver)).rating.count;
  await rate(ride, person, { stars: 1, comment: 'Late' });
  await rate(ride, person, { stars: 5 });
  assert.deepEqual((await openRide(ride, person)).ratings.byRider, { stars: 5, comment: null });
  assert.equal((await me(driver)).rating.count, before + 1);
});

test('nobody sees what the other one gave', async () => {
  const ride = await completedRide();
  await rate(ride, rider, { stars: 2, comment: 'Too fast' });
  await rate(ride, driver, { stars: 5, comment: 'Nice' });
  assert.deepEqual((await openRide(ride, driver)).ratings, { byRider: null, byDriver: { stars: 5, comment: 'Nice' } });
  assert.deepEqual((await openRide(ride, rider)).ratings, { byRider: { stars: 2, comment: 'Too fast' }, byDriver: null });
  const past = (await call('GET', '/rides?list=past', undefined, driver.token)).body.rides;
  assert.ok(!JSON.stringify(past).includes('Too fast'));
});

test('only the two people of a completed ride can rate it', async () => {
  const [stranger, otherDriver] = await Promise.all([signUp(newRider()), onlineDriver()]);
  const ride = await bookAs(rider);
  assert.equal((await rate(ride, rider, { stars: 5 })).body.error.code, 'NOT_COMPLETED'); // no driver yet
  await step(ride, 'accept', driver);
  assert.equal((await rate(ride, driver, { stars: 5 })).body.error.code, 'NOT_COMPLETED');
  await step(ride, 'start', driver);
  await step(ride, 'complete', driver);
  assert.equal((await rate(ride, stranger, { stars: 1 })).status, 404);
  assert.equal((await rate(ride, otherDriver, { stars: 1 })).status, 404);
  assert.equal((await call('PUT', `/rides/${ride.id}/rating`, { stars: 1 })).status, 401);
  for (const bad of [{}, { stars: 0 }, { stars: 6 }, { stars: 4.5 }, { stars: '5' }, { stars: 5, comment: 'x'.repeat(301) }]) {
    assert.equal((await rate(ride, rider, bad)).body.error?.code, 'INVALID_INPUT', JSON.stringify(bad));
  }
  assert.equal((await openRide(ride, rider)).ratings.byRider, null);
});

test('a driver sees the stars of a rider before accepting', async () => {
  const [person, other] = [await signUp(newRider({ name: 'Bilal Ahmed' })), await onlineDriver()];
  const ride = await completedRide(person);
  await rate(ride, driver, { stars: 4 });
  const next = await bookAs(person);
  const { requests } = (await call('GET', '/driver/requests', undefined, other.token)).body;
  const seen = requests.find((request: { id: number }) => request.id === next.id);
  assert.deepEqual(seen.rider, { id: person.id, name: 'Bilal', phone: null, rating: { average: 4, count: 1 } });
  assert.deepEqual(seen.ratings, { byRider: null, byDriver: null });
});
