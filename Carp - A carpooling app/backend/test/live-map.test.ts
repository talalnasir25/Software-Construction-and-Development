import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bookAs, call, newRider, onlineDriver, query, signUp, step, useBackend, type Person } from './helpers.ts';

const { forgetOldPositions } = await import('../src/rides/live-map.ts');

const here = { latitude: 33.65, longitude: 73.07 };
let rider: Person;

useBackend(async () => {
  rider = await signUp(newRider());
});

const mapFor = async (ride: { id: number }, person: Person) => (await call('GET', `/rides/${ride.id}`, undefined, person.token)).body.map;
const send = (driver: Person, position: object = here) => call('PUT', '/driver/position', position, driver.token);
const isLive = async (driver: Person) => (await call('GET', '/driver/live', undefined, driver.token)).body.live;
const soon = () => ({ pickupAt: new Date(Date.now() + 30 * 60_000).toISOString() });

async function acceptedRide(changes: object = {}) {
  const [person, driver] = await Promise.all([signUp(newRider()), onlineDriver()]);
  const ride = await bookAs(person, changes);
  assert.equal((await step(ride, 'accept', driver)).status, 200);
  return { person, driver, ride };
}

test('a ride has a map with both places, also without a driver', async () => {
  const map = await mapFor(await bookAs(rider), rider);
  assert.ok(Math.abs(map.pickup.latitude - 33.6) < 0.3 && Math.abs(map.dropoff.longitude - 73.1) < 0.3);
  assert.deepEqual([map.isLive, map.driver, map.minutesBeforePickup], [false, null, 60]);
});

test('the rider sees the driver from shortly before the pickup until the end', async () => {
  const { person, driver, ride } = await acceptedRide(soon());
  assert.equal(await isLive(driver), true);
  assert.equal((await mapFor(ride, person)).driver, null); // nothing sent yet
  assert.deepEqual((await send(driver)).body, { live: true });
  const { driver: seen, isLive: live } = await mapFor(ride, person);
  assert.deepEqual([live, seen.latitude, seen.longitude], [true, here.latitude, here.longitude]);
  assert.ok(seen.secondsAgo >= 0 && seen.secondsAgo < 30);

  await step(ride, 'start', driver);
  await send(driver, { latitude: 33.66, longitude: 73.08 });
  assert.equal((await mapFor(ride, person)).driver.latitude, 33.66);

  await step(ride, 'complete', driver);
  const end = await mapFor(ride, person);
  assert.deepEqual([end.isLive, end.driver], [false, null]);
  assert.deepEqual((await send(driver)).body, { live: false }); // the phone stops
  assert.equal(await isLive(driver), false);
});

test('long before the pickup nothing is saved or shown', async () => {
  const { person, driver, ride } = await acceptedRide();
  assert.equal(await isLive(driver), false);
  assert.deepEqual((await send(driver)).body, { live: false });
  assert.equal((await query('SELECT 1 FROM driver_positions WHERE driver_id = $1', [driver.id])).length, 0);
  assert.equal((await mapFor(ride, person)).driver, null);
});

test('the rider of a later ride does not see where the driver is during another one', async () => {
  const { person, driver, ride } = await acceptedRide();
  const now = await bookAs(rider, soon());
  await step(now, 'accept', driver);
  await send(driver);
  assert.ok((await mapFor(now, rider)).driver);
  assert.equal((await mapFor(ride, person)).driver, null);
});

test('after the driver cancels, the rider does not see that driver any more', async () => {
  const { person, driver, ride } = await acceptedRide(soon());
  await send(driver);
  await step(ride, 'cancel', driver);
  const map = await mapFor(ride, person);
  assert.deepEqual([map.isLive, map.driver], [false, null]);
  assert.equal(await isLive(driver), false);
});

test('the next rider does not see where the driver was during the ride before', async () => {
  const { driver, ride } = await acceptedRide(soon());
  await send(driver);
  await step(ride, 'start', driver);
  await step(ride, 'complete', driver);
  const next = await bookAs(rider, { pickupAt: new Date(Date.now() + 45 * 60_000).toISOString() });
  assert.equal((await step(next, 'accept', driver)).status, 200);
  const map = await mapFor(next, rider);
  assert.deepEqual([map.isLive, map.driver], [true, null]);
});

test('strangers see nothing, and only drivers send positions', async () => {
  const { driver, ride } = await acceptedRide(soon());
  await send(driver);
  const stranger = await onlineDriver();
  assert.equal((await call('GET', `/rides/${ride.id}`, undefined, rider.token)).status, 404);
  assert.equal((await call('GET', `/rides/${ride.id}`, undefined, stranger.token)).status, 404);
  assert.deepEqual((await send(stranger)).body, { live: false }); // no ride of their own
  assert.equal((await send(rider)).status, 403);
  assert.equal((await call('GET', '/driver/live', undefined, rider.token)).status, 403);
  assert.equal((await call('PUT', '/driver/position', here)).status, 401);
});

test('a position that is not on earth is refused', async () => {
  const { driver } = await acceptedRide(soon());
  for (const wrong of [{}, { latitude: 91, longitude: 73 }, { latitude: 33, longitude: 181 }, { latitude: '33', longitude: 73 }, { latitude: null, longitude: 73 }]) {
    const { status, body } = await send(driver, wrong);
    assert.deepEqual([status, body.error?.code], [400, 'INVALID_INPUT'], JSON.stringify(wrong));
  }
});

test('old positions are hidden at once and then deleted', async () => {
  const { person, driver, ride } = await acceptedRide(soon());
  const other = await acceptedRide(soon());
  await Promise.all([send(driver), send(other.driver)]);
  await query("UPDATE driver_positions SET saved_at = now() - interval '11 minutes' WHERE driver_id = $1", [driver.id]);
  assert.equal((await mapFor(ride, person)).driver, null);
  await forgetOldPositions();
  const left = (await query<{ id: number }>('SELECT driver_id AS id FROM driver_positions')).map(({ id }) => id);
  assert.ok(!left.includes(driver.id) && left.includes(other.driver.id));
});

test('a ride that nobody completed stops being live', async () => {
  const { driver, ride } = await acceptedRide(soon());
  await step(ride, 'start', driver);
  await query("UPDATE rides SET pickup_at = now() - interval '7 hours' WHERE id = $1", [ride.id]);
  assert.deepEqual((await send(driver)).body, { live: false });
});
