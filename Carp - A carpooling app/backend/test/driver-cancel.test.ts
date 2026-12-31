import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bookAs, call, newRider, onlineDriver, query, signUp, step, useBackend, type Person } from './helpers.ts';

let rider: Person;
let driver: Person;

useBackend(async () => {
  [rider, driver] = await Promise.all([signUp(newRider()), onlineDriver()]);
});

const openRide = async (ride: { id: number }, person: Person) => (await call('GET', `/rides/${ride.id}`, undefined, person.token)).body;
const requestsOf = async (person: Person): Promise<number[]> =>
  (await call('GET', '/driver/requests', undefined, person.token)).body.requests.map((request: { id: number }) => request.id);

test('a ride that the driver cancels in time goes back to the other drivers', async () => {
  const other = await onlineDriver();
  const ride = await bookAs(rider);
  assert.equal((await step(ride, 'accept', driver)).status, 200);
  const given = await step(ride, 'cancel', driver);
  assert.deepEqual([given.status, given.body.ride.status, given.body.ride.driver], [200, 'requested', null]);
  assert.equal(given.body.ride.rider.phone, null); // no reason to call any more

  const { ride: seen, events } = await openRide(ride, rider);
  assert.deepEqual([seen.status, seen.driver, seen.cancelReason], ['requested', null, null]);
  assert.deepEqual(events.map(({ from, status }: { from: string; status: string }) => [from, status]), [
    [null, 'requested'],
    ['requested', 'accepted'],
    ['accepted', 'requested'],
  ]);

  // The driver who cancelled is out, everyone else can take it.
  assert.equal((await call('GET', `/rides/${ride.id}`, undefined, driver.token)).status, 404);
  assert.ok(!(await requestsOf(driver)).includes(ride.id));
  assert.equal((await step(ride, 'accept', driver)).body.error.code, 'GAVE_BACK');
  assert.ok((await requestsOf(other)).includes(ride.id));
  assert.equal((await step(ride, 'accept', other)).status, 200);
  assert.equal((await openRide(ride, rider)).ride.driver.id, other.id);
});

test('after cancelling, the driver is free for another ride at that time', async () => {
  const [first, second] = [await bookAs(rider), await signUp(newRider())];
  await step(first, 'accept', driver);
  const sameTime = await bookAs(second, { pickupAt: first.pickupAt });
  assert.equal((await step(sameTime, 'accept', driver)).body.error.code, 'DRIVER_BUSY');
  await step(first, 'cancel', driver);
  assert.equal((await step(sameTime, 'accept', driver)).status, 200);
});

test('when the pickup time is over, the ride ends', async () => {
  const ride = await bookAs(rider);
  await step(ride, 'accept', driver);
  await query("UPDATE rides SET pickup_at = now() - interval '5 minutes' WHERE id = $1", [ride.id]);
  const { body } = await step(ride, 'cancel', driver);
  assert.deepEqual([body.ride.status, body.ride.cancelReason, body.ride.cancelFee], ['cancelled', 'driver', 0]);
  assert.equal(body.ride.driver.id, driver.id); // it stays in the history of both
  assert.equal((await step(ride, 'cancel', driver)).body.error.code, 'WRONG_STATUS');
  for (const person of [rider, driver]) {
    const past = (await call('GET', '/rides?list=past', undefined, person.token)).body.rides;
    assert.ok(past.some((item: { id: number }) => item.id === ride.id));
  }
});

test('a driver can only cancel an own ride, and not after the start', async () => {
  const other = await onlineDriver();
  const ride = await bookAs(rider);
  assert.equal((await step(ride, 'cancel', driver)).status, 404); // not accepted yet
  await step(ride, 'accept', driver);
  assert.equal((await step(ride, 'cancel', other)).status, 404);
  await step(ride, 'start', driver);
  assert.equal((await step(ride, 'cancel', driver)).body.error.code, 'ALREADY_STARTED');
  await step(ride, 'complete', driver);
  assert.equal((await step(ride, 'cancel', driver)).body.error.code, 'WRONG_STATUS');
});

test('when rider and driver cancel at the same moment, the ride ends in one clear state', async () => {
  const ride = await bookAs(rider);
  await step(ride, 'accept', driver);
  await Promise.all([step(ride, 'cancel', rider), step(ride, 'cancel', driver)]);
  const { ride: end, events } = await openRide(ride, rider);
  assert.equal(end.status, 'cancelled');
  assert.equal(events.at(-1).status, 'cancelled');
  events.slice(1).forEach((event: { from: string }, index: number) => assert.equal(event.from, events[index].status));
});
