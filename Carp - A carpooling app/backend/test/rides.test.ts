import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { call, newDriver, newRider, query, signUp, useBackend } from './helpers.ts';

const { inTransaction } = await import('../src/db.ts');
const { createRide } = await import('../src/rides/booking.ts');
const { cancelExpiredRides } = await import('../src/rides/status.ts');
const { fareFor, percentOf, roadKm } = await import('../src/fares/fares.ts');
const { listedPlaces, loadPlaces } = await import('../src/locations/load-places.ts');

interface Person {
  token: string;
  id: number;
}
let rider: Person;
let driver: Person;
let g11: number;
let comsats: number;
let hour = 24;

async function placeNamed(name: string, token: string): Promise<number> {
  const { body } = await call('GET', `/locations?search=${encodeURIComponent(name)}`, undefined, token);
  assert.equal(body.places[0].name, name);
  return body.places[0].id;
}

/** A valid request. Every call uses another hour, so rides don't get in each other's way. */
function trip(changes: object = {}) {
  hour += 2;
  return {
    pickupId: g11,
    dropoffId: comsats,
    pickupAt: new Date(Date.now() + hour * 3_600_000).toISOString(),
    passengers: 1,
    vehicleType: 'car',
    requestKey: randomUUID(),
    ...changes,
  };
}

async function book(changes: object = {}, person = rider) {
  const { status, body } = await call('POST', '/rides', trip(changes), person.token);
  assert.equal(status, 201, JSON.stringify(body));
  return body.ride;
}

const step = (ride: { id: number }, name: string, person: Person) => call('POST', `/rides/${ride.id}/${name}`, {}, person.token);

async function onlineDriver(changes: object = {}): Promise<Person> {
  const person = await signUp(newDriver(changes));
  await call('PUT', '/driver/online', { online: true }, person.token);
  return person;
}

useBackend(async () => {
  rider = await signUp(newRider({ name: 'Sara Malik' }));
  driver = await onlineDriver();
  g11 = await placeNamed('G-11 Markaz', rider.token);
  comsats = await placeNamed('COMSATS University', rider.token);
});

test('the app gets all places, and a search gives the whole family of a name', async () => {
  const names = async (path: string) => (await call('GET', path, undefined, rider.token)).body.places.map((place: any) => place.name);
  assert.equal((await names('/locations')).length, listedPlaces().length);
  assert.deepEqual(await names('/locations?search=askari'), Array.from({ length: 14 }, (_, i) => `Askari ${i + 1}`));
  assert.deepEqual(await names('/locations?search=I-8'), ['I-8 Markaz', 'I-8/1', 'I-8/2', 'I-8/3', 'I-8/4']);
});

test('a place that leaves the list leaves the app, unless a ride goes there', async () => {
  await book(); // from G-11 Markaz
  const left = listedPlaces().filter((place) => !['G-11 Markaz', 'Askari 14'].includes(place.name));
  await loadPlaces(left);
  const { places } = (await call('GET', '/locations', undefined, rider.token)).body;
  assert.equal(places.length, left.length + 1);
  assert.equal(places.find((place: any) => place.name === 'G-11 Markaz').id, g11);
  await loadPlaces();
});

test('fares are whole rupees, rounded up', () => {
  assert.equal(fareFor('car', 12.3), 150 + 615);
  assert.equal(fareFor('bike', 10.1), 60 + 223); // 222.2 rounded up
  assert.equal(percentOf(10, 765), 77); // 76.5 rounded up
  assert.equal(percentOf(0, 765), 0);
  const oneDegree = roadKm({ latitude: 33, longitude: 73 }, { latitude: 34, longitude: 73 });
  assert.ok(Math.abs(oneDegree - 111.2 * 1.3) < 0.2, String(oneDegree));
});

test('the estimate and the booking show the same fare, and it is in the database', async () => {
  const estimate = await call('POST', '/fares/estimate', { pickupId: g11, dropoffId: comsats }, rider.token);
  assert.equal(estimate.status, 200);
  const ride = await book({ passengers: 2 });
  assert.equal(ride.estimatedFare, estimate.body.fares.car);
  assert.equal(ride.distanceKm, estimate.body.distanceKm);
  assert.equal(ride.status, 'requested');
  assert.equal(ride.pickup.name, 'G-11 Markaz');
  const [row] = await query<{ status: string; passengers: number; booked_by: string }>('SELECT * FROM rides WHERE id = $1', [ride.id]);
  assert.deepEqual([row!.status, row!.passengers, row!.booked_by], ['requested', 2, 'form']);
});

test('bad bookings are refused with a clear reason', async () => {
  const minutes = (n: number) => new Date(Date.now() + n * 60_000).toISOString();
  const cases: [object, string][] = [
    [{ pickupAt: minutes(-5) }, 'PAST_TIME'],
    [{ pickupAt: minutes(5) }, 'TOO_SOON'],
    [{ pickupAt: minutes(31 * 24 * 60) }, 'TOO_FAR'],
    [{ dropoffId: 999_999 }, 'UNKNOWN_PLACE'],
    [{ dropoffId: g11 }, 'SAME_PLACE'],
    [{ passengers: 5 }, 'TOO_MANY_PASSENGERS'],
    [{ passengers: 2, vehicleType: 'bike' }, 'TOO_MANY_PASSENGERS'],
    [{ passengers: 0 }, 'INVALID_INPUT'],
    [{ passengers: 1.5 }, 'INVALID_INPUT'],
    [{ vehicleType: 'rocket' }, 'INVALID_INPUT'],
    [{ pickupAt: 'tomorrow' }, 'INVALID_INPUT'],
    [{ pickupAt: undefined }, 'INVALID_INPUT'],
    [{ pickupId: "1; DROP TABLE rides" }, 'INVALID_INPUT'],
  ];
  const before = await query('SELECT id FROM rides');
  for (const [changes, code] of cases) {
    const { status, body } = await call('POST', '/rides', trip(changes), rider.token);
    assert.equal(body.error?.code, code, JSON.stringify({ changes, body }));
    assert.ok(status >= 400 && status < 500);
  }
  assert.equal((await query('SELECT id FROM rides')).length, before.length);
});

test('the same request sent twice makes one ride', async () => {
  const request = trip();
  const answers = await Promise.all([1, 2, 3, 4].map(() => call('POST', '/rides', request, rider.token)));
  assert.equal(new Set(answers.map((answer) => answer.body.ride.id)).size, 1);
  assert.equal(answers.filter((answer) => answer.status === 201).length, 1);
});

test('the same ride can not be booked twice, but can after cancelling', async () => {
  const request = trip();
  const first = await call('POST', '/rides', request, rider.token);
  const again = await call('POST', '/rides', { ...request, requestKey: randomUUID() }, rider.token);
  assert.equal(again.status, 409);
  assert.equal(again.body.error.code, 'DUPLICATE_RIDE');
  assert.equal(again.body.error.rideId, first.body.ride.id);
  await step(first.body.ride, 'cancel', rider);
  assert.equal((await call('POST', '/rides', { ...request, requestKey: randomUUID() }, rider.token)).status, 201);
});

test('a ride goes from requested to completed', async () => {
  const ride = await book();
  const requests = await call('GET', '/driver/requests', undefined, driver.token);
  const seen = requests.body.requests.find((request: { id: number }) => request.id === ride.id);
  assert.equal(seen.rider.name, 'Sara'); // only the first name and no phone number yet
  assert.equal(seen.rider.phone, null);

  const accepted = await step(ride, 'accept', driver);
  assert.equal(accepted.body.ride.status, 'accepted');
  assert.equal(accepted.body.ride.rider.phone, '0300-0000001'); // now they may call each other
  const forRider = await call('GET', `/rides/${ride.id}`, undefined, rider.token);
  assert.equal(forRider.body.ride.driver.phone, '0300-0000002');
  assert.equal(forRider.body.ride.driver.vehicle.model, 'Suzuki Alto');

  assert.equal((await step(ride, 'complete', driver)).body.error.code, 'WRONG_STATUS'); // not started yet
  assert.equal((await step(ride, 'start', driver)).body.ride.status, 'started');
  assert.equal((await step(ride, 'cancel', rider)).body.error.code, 'ALREADY_STARTED');
  const done = await step(ride, 'complete', driver);
  assert.equal(done.body.ride.status, 'completed');
  assert.equal(done.body.ride.finalFare, ride.estimatedFare);
  assert.equal(done.body.ride.commission, Math.ceil(ride.estimatedFare / 10));
  assert.equal(done.body.ride.rider.phone, null); // the ride is over

  const end = await call('GET', `/rides/${ride.id}`, undefined, rider.token);
  assert.deepEqual(end.body.events.map((event: { status: string }) => event.status), ['requested', 'accepted', 'started', 'completed']);
  assert.equal(end.body.ride.commission, null); // riders don't see Carp's part
  for (const person of [rider, driver]) {
    const past = await call('GET', '/rides?list=past', undefined, person.token);
    assert.ok(past.body.rides.some((item: { id: number }) => item.id === ride.id));
    const upcoming = await call('GET', '/rides?list=upcoming', undefined, person.token);
    assert.ok(!upcoming.body.rides.some((item: { id: number }) => item.id === ride.id));
  }
});

test('when many drivers accept at once, exactly one gets the ride', async () => {
  const drivers = await Promise.all(Array.from({ length: 6 }, () => onlineDriver()));
  const ride = await book();
  const answers = await Promise.all(drivers.map((person) => step(ride, 'accept', person)));
  assert.equal(answers.filter((answer) => answer.status === 200).length, 1);
  assert.equal(answers.filter((answer) => answer.body.error?.code === 'RIDE_TAKEN').length, 5);
  const events = await query('SELECT id FROM ride_events WHERE ride_id = $1', [ride.id]);
  assert.equal(events.length, 2);
});

test('one driver can not take two rides at nearly the same time', async () => {
  const person = await onlineDriver();
  const other = await signUp(newRider());
  const start = Date.now() + 500 * 3_600_000;
  const first = await book({ pickupAt: new Date(start).toISOString() });
  const second = await book({ pickupAt: new Date(start + 30 * 60_000).toISOString() }, other);
  const later = await book({ pickupAt: new Date(start + 60 * 60_000).toISOString() }, other);
  const answers = await Promise.all([step(first, 'accept', person), step(second, 'accept', person)]);
  assert.deepEqual(answers.map((answer) => answer.status).sort(), [200, 409]);
  assert.equal(answers.find((answer) => answer.status === 409)!.body.error.code, 'DRIVER_BUSY');

  // The one that no longer fits is gone from the list, a later one is still there.
  const list = (await call('GET', '/driver/requests', undefined, person.token)).body.requests.map((item: { id: number }) => item.id);
  assert.ok(!list.includes(first.id) && !list.includes(second.id));
  assert.equal(list.includes(later.id), answers[0]!.status === 200);
});

test('only one ride can be started at a time', async () => {
  const person = await onlineDriver();
  const [first, second] = [await book(), await book()];
  for (const ride of [first, second]) assert.equal((await step(ride, 'accept', person)).status, 200);
  assert.equal((await step(first, 'start', person)).status, 200);
  assert.equal((await step(second, 'start', person)).body.error.code, 'ALREADY_DRIVING');
});

test('requests only reach drivers whose vehicle fits', async () => {
  const biker = await onlineDriver({ vehicle: { type: 'bike', model: 'Honda CD 70', color: 'Red', plate: 'BIK-1', seats: 1 } });
  const small = await onlineDriver({ vehicle: { type: 'car', model: 'Suzuki Mehran', color: 'Blue', plate: 'CAR-1', seats: 2 } });
  const four = await book({ passengers: 4 });
  const bike = await book({ vehicleType: 'bike' });
  const seenBy = async (person: Person) => (await call('GET', '/driver/requests', undefined, person.token)).body.requests.map((item: { id: number }) => item.id);
  assert.deepEqual([(await seenBy(biker)).includes(bike.id), (await seenBy(biker)).includes(four.id)], [true, false]);
  assert.deepEqual([(await seenBy(small)).includes(bike.id), (await seenBy(small)).includes(four.id)], [false, false]);
  assert.equal((await step(four, 'accept', small)).body.error.code, 'VEHICLE_DOES_NOT_FIT');

  await call('PUT', '/driver/online', { online: false }, biker.token);
  assert.deepEqual((await call('GET', '/driver/requests', undefined, biker.token)).body, { online: false, requests: [] });
  assert.equal((await step(bike, 'accept', biker)).body.error.code, 'DRIVER_OFFLINE');
});

test("nobody can see or change someone else's ride", async () => {
  const stranger = await signUp(newRider());
  const otherDriver = await onlineDriver();
  const ride = await book();
  await step(ride, 'accept', driver);

  assert.equal((await call('GET', `/rides/${ride.id}`, undefined, stranger.token)).status, 404);
  assert.equal((await call('GET', `/rides/${ride.id}`, undefined, otherDriver.token)).status, 404);
  assert.equal((await step(ride, 'cancel', stranger)).status, 404);
  assert.equal((await step(ride, 'start', otherDriver)).status, 404);
  assert.equal((await step(ride, 'cancel', driver)).status, 403); // drivers can't cancel yet
  assert.equal((await step(ride, 'accept', rider)).status, 403);
  assert.equal((await call('GET', '/driver/requests', undefined, rider.token)).status, 403);
  assert.equal((await call('POST', '/rides', trip(), driver.token)).status, 403);
  assert.equal((await call('GET', '/rides?list=past')).status, 401);
  assert.equal((await call('GET', '/rides/abc', undefined, rider.token)).status, 404);
  assert.equal((await call('GET', '/rides/99999999999', undefined, rider.token)).status, 404);
});

test('a rider can cancel an accepted ride, and the driver is free again', async () => {
  const person = await onlineDriver();
  const ride = await book();
  await step(ride, 'accept', person);
  const cancelled = await step(ride, 'cancel', rider);
  assert.equal(cancelled.body.ride.status, 'cancelled');
  assert.equal(cancelled.body.ride.cancelReason, 'rider');
  assert.equal(cancelled.body.ride.cancelFee, 0);
  assert.equal((await step(ride, 'cancel', rider)).body.error.code, 'WRONG_STATUS');
  const again = await book({ pickupAt: ride.pickupAt });
  assert.equal((await step(again, 'accept', person)).status, 200);
});

test('a request that nobody accepted is cancelled after a while', async () => {
  const [old, fresh] = [await book(), await book()];
  await query("UPDATE rides SET pickup_at = now() - interval '16 minutes' WHERE id = $1", [old.id]);
  await query("UPDATE rides SET pickup_at = now() - interval '14 minutes' WHERE id = $1", [fresh.id]);
  assert.equal(await cancelExpiredRides(), 1);
  const ended = await call('GET', `/rides/${old.id}`, undefined, rider.token);
  assert.deepEqual([ended.body.ride.status, ended.body.ride.cancelReason], ['cancelled', 'no_driver']);
  assert.equal((await call('GET', `/rides/${fresh.id}`, undefined, rider.token)).body.ride.status, 'requested');
});

test('a driver can not swap the vehicle during an accepted ride', async () => {
  const person = await onlineDriver();
  const ride = await book();
  await step(ride, 'accept', person);
  const vehicle = { type: 'bike', model: 'Honda CD 70', color: 'Red', plate: 'SWP-1', seats: 1 };
  assert.equal((await call('PUT', '/me/vehicle', vehicle, person.token)).body.error.code, 'VEHICLE_IN_USE');
  await step(ride, 'cancel', rider);
  assert.equal((await call('PUT', '/me/vehicle', vehicle, person.token)).status, 200);
});

test('an old ride keeps the vehicle it was driven with', async () => {
  const person = await onlineDriver();
  const ride = await book();
  for (const name of ['accept', 'start', 'complete']) assert.equal((await step(ride, name, person)).status, 200, name);
  const vehicleOf = async () => (await call('GET', `/rides/${ride.id}`, undefined, rider.token)).body.ride.driver.vehicle;
  const old = await vehicleOf();
  const bike = { type: 'bike', model: 'Honda CD 70', color: 'Red', plate: 'NEW-7', seats: 1 };
  assert.equal((await call('PUT', '/me/vehicle', bike, person.token)).status, 200);
  assert.deepEqual(await vehicleOf(), old);
  assert.deepEqual((await call('GET', '/me', undefined, person.token)).body.user.vehicle, bike);
  // a new ride needs the new vehicle, and someone else may register the old plate
  assert.equal((await step(await book(), 'accept', person)).body.error.code, 'VEHICLE_DOES_NOT_FIT');
  assert.equal((await step(await book({ vehicleType: 'bike' }), 'accept', person)).status, 200);
  await signUp(newDriver({ vehicle: { type: 'car', model: 'Suzuki Alto', color: 'White', plate: old.plate, seats: 4 } }));
});

test('a changed ride never replaces one that a driver has just accepted', async () => {
  const person = await onlineDriver();
  const ride = await book();
  await step(ride, 'accept', person);
  const wish = trip();
  const change = createRide(rider.id, { ...wish, pickupAt: new Date(wish.pickupAt), vehicleType: 'car' }, 'ai', { replaces: ride.id });
  await assert.rejects(change, { code: 'ALREADY_ACCEPTED' });
  assert.equal((await call('GET', `/rides/${ride.id}`, undefined, rider.token)).body.ride.status, 'accepted');
});

test('a lost database connection does not stop the backend', async () => {
  const work = inTransaction(async (db) => {
    const [row] = (await db.query('SELECT pg_backend_pid() AS pid')).rows;
    await query('SELECT pg_terminate_backend($1)', [row.pid]);
    await new Promise((resolve) => setTimeout(resolve, 200));
    await db.query('SELECT 1');
  });
  await assert.rejects(work);
  assert.equal((await call('GET', '/health')).status, 200);
});

test('broken requests are the fault of the request, not of the server', async () => {
  assert.equal((await call('GET', '/rides/%E0%A4%A', undefined, rider.token)).status, 400);
  const answer = await call('PATCH', '/me', { name: 'Sara\u0000Malik', phone: '0300-1234567' }, rider.token);
  assert.deepEqual([answer.status, answer.body.error.code], [400, 'INVALID_INPUT']);
});
