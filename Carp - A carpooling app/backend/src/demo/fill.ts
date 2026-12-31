// Deletes all accounts and rides, then fills the database with demo data.
// Run it with scripts\demo-data.cmd, which asks first.

import type pg from 'pg';
import { hashPassword } from '../auth/passwords.ts';
import { rules, type VehicleType } from '../config.ts';
import { inTransaction, pool, query } from '../db.ts';
import { fareFor, percentOf, roadKm } from '../fares/fares.ts';
import { loadPlaces } from '../locations/load-places.ts';
import { allPlaces, type PlaceWithPosition } from '../locations/places.ts';
import { migrate } from '../migrate.ts';
import { setUpAdmin } from '../users/admin.ts';
import { demoDrivers, demoEmail, demoPassword, demoRiders } from './accounts.ts';

const pastRides = 200;
const pastDays = 60;

const minute = 60_000;
const hour = 60 * minute;
const day = 24 * hour;
/** Start of today in Islamabad, which is always 5 hours ahead of UTC. */
const today = Math.floor((Date.now() + 5 * hour) / day) * day - 5 * hour;

// The same "random" numbers at every run, so the demo data always looks alike.
let seed = 2026;
function random(): number {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 2 ** 32;
}
const between = (low: number, high: number) => low + Math.floor(random() * (high - low + 1));
const pick = <Item>(list: readonly Item[]): Item => list[between(0, list.length - 1)]!;

const homes = [
  'G-11 Markaz', 'G-10 Markaz', 'G-9 Markaz (Karachi Company)', 'G-13', 'F-10 Markaz', 'F-11 Markaz', 'F-8 Markaz', 'I-8 Markaz',
  'I-10 Markaz', 'E-11', 'B-17 (Multi Gardens)', 'Bhara Kahu', 'Ghauri Town', 'PWD Housing Society', 'Bahria Town Phase 4',
  'DHA Phase 2', 'Chak Shahzad', 'Saddar', 'Commercial Market', 'Gulberg Greens', 'I-8/3', 'F-11/2', 'Askari 14', 'Chaklala Scheme 3',
  'Airport Housing Society', 'Soan Garden', 'Bahria Town Phase 8',
];
const goals = [
  'COMSATS University', 'COMSATS University', 'NUST', 'Quaid-i-Azam University', 'Bahria University', 'Air University', 'FAST University',
  'NUML', 'Blue Area', 'Blue Area', 'Centaurus Mall', 'Giga Mall', 'PIMS Hospital', 'Shifa International Hospital', 'Faisal Mosque',
  'F-7 Markaz', 'F-6 Markaz', 'Lake View Park', 'Secretariat', 'Faizabad', 'Islamabad International Airport', 'Rawalpindi Railway Station',
];

const aboutDrivers = {
  good: ['On time and friendly', 'Clean car, safe driving', 'Very polite', 'Knew a faster way', 'Helped with my bags'],
  bad: ['Came 10 minutes late', 'Drove too fast', 'Was on the phone while driving'],
};
const aboutRiders = {
  good: ['Was ready on time', 'Very polite', 'Paid the exact amount'],
  bad: ['I had to wait 10 minutes', 'The pickup point was hard to find'],
};

interface DemoRide {
  riderId: number;
  driver: Driver | null;
  pickup: PlaceWithPosition;
  dropoff: PlaceWithPosition;
  at: number;
  vehicleType: VehicleType;
  passengers: number;
  bookedBy: 'form' | 'ai';
  bookedAt: number;
  end: 'requested' | 'accepted' | 'completed' | 'cancelled by rider' | 'no driver';
}

interface Driver {
  id: number;
  vehicleId: number;
  type: VehicleType;
  seats: number;
  busyAt: number[];
}

export async function fillDemoData({ withAdmin }: { withAdmin: boolean }): Promise<string> {
  await migrate();
  await loadPlaces();
  const places = await allPlaces();
  const passwordHash = await hashPassword(demoPassword);

  await inTransaction(async (db) => {
    await db.query('TRUNCATE users RESTART IDENTITY CASCADE'); // also empties everything that belongs to a user

    const riders: { id: number; busyAt: number[] }[] = [];
    for (const [index, name] of demoRiders.entries()) {
      riders.push({ id: await addUser(db, name, 'rider', index + 1, passwordHash), busyAt: [] });
    }
    const drivers: Driver[] = [];
    for (const [index, { name, vehicle, isOnline }] of demoDrivers.entries()) {
      const id = await addUser(db, name, 'driver', index + 51, passwordHash);
      await db.query('INSERT INTO driver_profiles (user_id, is_online) VALUES ($1, $2)', [id, isOnline]);
      const { rows } = await db.query(
        'INSERT INTO vehicles (driver_id, type, model, color, plate, seats) VALUES ($1, $2, $3, $4, $5, $6) RETURNING id',
        [id, vehicle.type, vehicle.model, vehicle.color, vehicle.plate, vehicle.seats],
      );
      drivers.push({ id, vehicleId: rows[0].id, type: vehicle.type, seats: vehicle.seats, busyAt: [] });
    }

    const placeNamed = (name: string) => {
      const place = places.find((other) => other.name === name);
      if (!place) throw new Error(`The demo data uses an unknown place: ${name}`);
      return place;
    };
    const isFree = (person: { busyAt: number[] }, at: number) => person.busyAt.every((other) => Math.abs(other - at) >= 2 * hour);

    // 1. Rides that are over
    const rides: DemoRide[] = [];
    while (rides.length < pastRides) {
      const morning = random() < 0.6;
      const [home, goal] = [placeNamed(pick(homes)), placeNamed(pick(goals))];
      const [pickup, dropoff] = morning ? [home, goal] : [goal, home];
      const at = today - between(1, pastDays) * day + (morning ? between(7, 11) : between(15, 21)) * hour + between(0, 11) * 5 * minute;
      const vehicleType: VehicleType = roadKm(pickup, dropoff) < 15 && random() < 0.4 ? 'bike' : 'car';
      const passengers = vehicleType === 'bike' ? 1 : pick([1, 1, 1, 2, 2, 3]);
      const rider = random() < 0.25 ? riders[between(0, 1)]! : pick(riders); // the two demo logins ride more often
      const luck = random();
      const end = luck < 0.82 ? 'completed' : luck < 0.94 ? 'cancelled by rider' : 'no driver';
      const driver = end === 'completed' ? drivers.filter((other) => other.type === vehicleType && other.seats >= passengers && isFree(other, at)) : [];
      if (!isFree(rider, at) || (end === 'completed' && !driver.length)) continue;

      const chosen = driver.length ? pick(driver) : null;
      rider.busyAt.push(at);
      chosen?.busyAt.push(at);
      rides.push({
        riderId: rider.id, driver: chosen, pickup, dropoff, at, vehicleType, passengers, end,
        bookedBy: random() < 0.45 ? 'ai' : 'form',
        bookedAt: at - between(20, 900) * minute,
      });
    }

    // 2. Rides that are still to come: one for each demo login, the rest waits for a driver
    const soon = Math.ceil(Date.now() / (5 * minute)) * 5 * minute;
    const tomorrow = today + day;
    const next = (rider: number, from: string, to: string, at: number, vehicleType: VehicleType, passengers: number, driver?: number): DemoRide => ({
      riderId: riders[rider]!.id, driver: driver === undefined ? null : drivers[driver]!, pickup: placeNamed(from), dropoff: placeNamed(to),
      at, vehicleType, passengers, end: driver === undefined ? 'requested' : 'accepted',
      bookedBy: rider % 2 ? 'ai' : 'form', bookedAt: Date.now() - between(5, 50) * minute,
    });
    rides.push(
      next(0, 'F-10 Markaz', 'Centaurus Mall', tomorrow + 17 * hour, 'car', 2, 0),
      next(1, 'I-8 Markaz', 'NUST', tomorrow + 9.5 * hour, 'bike', 1, 1),
      next(4, 'G-13', 'Blue Area', soon + 1.25 * hour, 'car', 1),
      next(7, 'E-11', 'Quaid-i-Azam University', soon + 3 * hour, 'bike', 1),
      next(9, 'Bahria Town Phase 4', 'Islamabad International Airport', tomorrow + 6 * hour, 'car', 3),
      next(12, 'G-9 Markaz (Karachi Company)', 'PIMS Hospital', tomorrow + 11 * hour, 'bike', 1),
      next(15, 'Ghauri Town', 'COMSATS University', tomorrow + 13 * hour, 'car', 2),
      next(18, 'DHA Phase 2', 'F-7 Markaz', tomorrow + 19 * hour, 'car', 4),
    );

    for (const ride of rides.sort((a, b) => a.bookedAt - b.bookedAt)) await addRide(db, ride);

    // 3. Rides that drivers offer. "PWD to COMSATS" in the chat finds the first ones.
    const offers: [driver: number, from: string, to: string, at: number][] = [
      [2, 'Soan Garden', 'COMSATS University', tomorrow + 8 * hour],
      [3, 'PWD Housing Society', 'Tramri Chowk', tomorrow + 9 * hour],
      [0, 'G-11 Markaz', 'COMSATS University', tomorrow + 8.5 * hour],
      [5, 'G-10 Markaz', 'NUST', tomorrow + 8 * hour],
      [4, 'Bahria Town Phase 7', 'Blue Area', tomorrow + 8 * hour],
      [6, 'COMSATS University', 'Soan Garden', tomorrow + 17 * hour],
      [1, 'COMSATS University', 'G-11 Markaz', tomorrow + 17 * hour],
      [2, 'Soan Garden', 'COMSATS University', tomorrow + day + 8 * hour],
      [3, 'F-10 Markaz', 'Quaid-i-Azam University', tomorrow + day + 8.5 * hour],
    ];
    for (const [driver, from, to, at] of offers) {
      await db.query('INSERT INTO offers (driver_id, pickup_id, dropoff_id, pickup_at) VALUES ($1, $2, $3, $4)', [
        drivers[driver]!.id, placeNamed(from).id, placeNamed(to).id, new Date(at),
      ]);
    }

    // 4. Ratings. They come last, so that the "random" rides above stay the same.
    await addRatings(db, [riders[0]!.id, riders[1]!.id, drivers[0]!.id, drivers[1]!.id]);
  });

  if (withAdmin) await setUpAdmin();
  const [count] = await query<Record<string, number>>(`SELECT
    (SELECT count(*) FROM locations) AS places,
    (SELECT count(*) FROM users WHERE role = 'admin') AS admins,
    (SELECT count(*) FROM users WHERE role = 'driver') AS drivers,
    (SELECT count(*) FROM users WHERE role = 'rider') AS riders,
    (SELECT count(*) FROM rides WHERE status IN ('completed', 'cancelled')) AS past,
    (SELECT count(*) FROM rides WHERE status IN ('requested', 'accepted')) AS upcoming,
    (SELECT count(*) FROM offers) AS offers,
    (SELECT count(*) FROM ratings) AS ratings`);
  const { places: placeCount, admins, drivers, riders, past, upcoming, offers, ratings } = count!;
  return (
    `${placeCount} places, ${admins} admin, ${drivers} drivers with vehicles, ${riders} riders, ` +
    `${past} past rides, ${upcoming} upcoming rides, ${offers} offered rides, ${ratings} ratings`
  );
}

async function addUser(db: pg.PoolClient, name: string, role: string, number: number, passwordHash: string): Promise<number> {
  const { rows } = await db.query(
    'INSERT INTO users (full_name, email, phone, password_hash, role, created_at) VALUES ($1, $2, $3, $4, $5, $6) RETURNING id',
    [name, demoEmail(name), `0300-${String(number).padStart(7, '0')}`, passwordHash, role, new Date(today - between(pastDays + 5, 120) * day + between(8, 22) * hour)],
  );
  return rows[0].id;
}

/** Saves a ride with the same prices and the same history as a real one. */
async function addRide(db: pg.PoolClient, ride: DemoRide): Promise<void> {
  const km = roadKm(ride.pickup, ride.dropoff);
  const fare = fareFor(ride.vehicleType, km);
  const isCompleted = ride.end === 'completed';
  const status = ride.end === 'cancelled by rider' || ride.end === 'no driver' ? 'cancelled' : ride.end;
  const driverId = ride.driver?.id ?? null;

  // Who did what, and when
  const events: [status: string, at: number, by: number | null][] = [['requested', ride.bookedAt, ride.riderId]];
  const wait = Math.max(minute, Math.min(ride.at, Date.now()) - ride.bookedAt);
  if (driverId) events.push(['accepted', ride.bookedAt + wait * (0.05 + random() * 0.4), driverId]);
  if (isCompleted) {
    const started = ride.at + between(-3, 8) * minute;
    events.push(['started', started, driverId], ['completed', started + (km / 28) * hour + between(2, 10) * minute, driverId]);
  }
  if (ride.end === 'cancelled by rider') events.push(['cancelled', ride.bookedAt + wait * (0.2 + random() * 0.6), ride.riderId]);
  if (ride.end === 'no driver') events.push(['cancelled', ride.at + rules.booking.cancelUnacceptedAfterMinutes * minute, null]);

  const { rows } = await db.query(
    `INSERT INTO rides (rider_id, driver_id, vehicle_id, pickup_id, dropoff_id, pickup_at, passengers, vehicle_type, distance_km,
                        estimated_fare, final_fare, commission, status, cancel_reason, booked_by, request_key, created_at, updated_at)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18) RETURNING id`,
    [
      ride.riderId, driverId, ride.driver?.vehicleId ?? null, ride.pickup.id, ride.dropoff.id, new Date(ride.at), ride.passengers, ride.vehicleType, km,
      fare, isCompleted ? fare : null, isCompleted ? percentOf(rules.commissionPercent, fare) : null, status,
      ride.end === 'cancelled by rider' ? 'rider' : ride.end === 'no driver' ? 'no_driver' : null,
      ride.bookedBy, `demo-${ride.bookedAt}-${ride.at}`, new Date(ride.bookedAt), new Date(events.at(-1)![1]),
    ],
  );
  for (const [index, [to, at, by]] of events.entries()) {
    await db.query('INSERT INTO ride_events (ride_id, from_status, to_status, changed_by, created_at) VALUES ($1, $2, $3, $4, $5)', [
      rows[0].id, events[index - 1]?.[0] ?? null, to, by, new Date(at),
    ]);
  }
}

/** Most people rate, and most ratings are good. The newest ride of the demo logins stays open, so you can try it there. */
async function addRatings(db: pg.PoolClient, demoLogins: number[]): Promise<void> {
  const { rows } = await db.query<{ id: number; rider: number; driver: number; endedAt: Date }>(
    `SELECT id, rider_id AS rider, driver_id AS driver, updated_at AS "endedAt" FROM rides WHERE status = 'completed' ORDER BY pickup_at DESC, id`,
  );
  const waiting = new Set(demoLogins);
  for (const { id, rider, driver, endedAt } of rows) {
    for (const [by, person, comments, commentChance] of [[rider, driver, aboutDrivers, 0.4], [driver, rider, aboutRiders, 0.15]] as const) {
      const [skips, quality, talks] = [random() > 0.75, random(), random() < commentChance];
      const comment = (stars: number) => pick(stars > 3 ? comments.good : comments.bad);
      if (waiting.delete(by) || skips) continue;
      const fiveStars = 0.55 + (person % 6) * 0.06; // some people are better than others
      const stars = quality < fiveStars ? 5 : quality < fiveStars + 0.7 * (1 - fiveStars) ? 4 : quality < 0.97 ? 3 : 2;
      await db.query('INSERT INTO ratings (ride_id, rated_by, rated_user, stars, comment, created_at) VALUES ($1, $2, $3, $4, $5, $6)', [
        id, by, person, stars, talks ? comment(stars) : null, new Date(endedAt.getTime() + between(1, 90) * minute),
      ]);
    }
  }
}

if (import.meta.main) {
  console.log(await fillDemoData({ withAdmin: !process.argv.includes('--without-admin') }));
  await pool.end();
}
