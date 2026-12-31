// Rides that drivers offer, and how riders nearby find and take them.

import { z } from 'zod';
import { rules, type VehicleType } from '../config.ts';
import { inTransaction, isDuplicate, query, type Db } from '../db.ts';
import { AppError } from '../errors.ts';
import { fareFor, roadKm, straightKm } from '../fares/fares.ts';
import type { PlaceWithPosition } from '../locations/places.ts';
import type { Place } from '../locations/search.ts';
import { notify } from '../notify/notify.ts';
import { checkPassengers, checkPickupTime, planTrip, tripInput, wholeMinute } from '../rides/booking.ts';
import { findRide, type Ride } from '../rides/rides.ts';
import { ratingOf, type User } from '../users/users.ts';

export interface Offer {
  id: number;
  pickup: Place;
  dropoff: Place;
  pickupAt: Date;
  vehicleType: VehicleType;
  seats: number;
  distanceKm: number;
  fare: number;
  isFree: boolean; // still there for a rider
  driver: NonNullable<Ride['driver']>;
}

/** Which offer, and how far it is from the places that the rider wants, in a straight line. */
export interface OfferNearby {
  id: number;
  pickupKm: number;
  dropoffKm: number;
}

const { minMinutesBetweenRides } = rules.drivers;
const { maxDistanceKm, maxMinutesApart } = rules.nearbyRides;

export const offerInput = tripInput.extend({
  pickupAt: z.iso.datetime({ offset: true, error: 'Please choose a date and time.' }).transform((text) => new Date(text)),
});

/** SQL: not withdrawn, not too soon, and its driver has no ride around that time. */
const isFree = `(o.withdrawn_at IS NULL AND d.is_active AND o.pickup_at >= now() + make_interval(mins => ${rules.booking.minMinutesAhead})
  AND NOT EXISTS (SELECT 1 FROM rides r WHERE r.driver_id = o.driver_id AND r.status IN ('accepted', 'started')
    AND r.pickup_at > o.pickup_at - make_interval(mins => ${minMinutesBetweenRides}) AND r.pickup_at < o.pickup_at + make_interval(mins => ${minMinutesBetweenRides})))`;

type Row = Omit<Offer, 'distanceKm' | 'fare' | 'pickup' | 'dropoff'> & { pickup: PlaceWithPosition; dropoff: PlaceWithPosition };

const placeJson = (table: string) =>
  `json_build_object('id', ${table}.id, 'name', ${table}.name, 'area', ${table}.area, 'city', ${table}.city, 'latitude', ${table}.latitude, 'longitude', ${table}.longitude)`;

async function select(where: string, values: unknown[], db?: Db): Promise<Row[]> {
  return query<Row>(
    `SELECT o.id, o.pickup_at AS "pickupAt", v.type AS "vehicleType", v.seats, ${isFree} AS "isFree",
            ${placeJson('a')} AS pickup, ${placeJson('b')} AS dropoff,
            json_build_object('id', d.id, 'name', d.full_name, 'phone', d.phone, 'rating', ${ratingOf('d.id')},
              'vehicle', json_build_object('model', v.model, 'color', v.color, 'plate', v.plate)) AS driver
     FROM offers o
     JOIN locations a ON a.id = o.pickup_id
     JOIN locations b ON b.id = o.dropoff_id
     JOIN users d ON d.id = o.driver_id
     JOIN vehicles v ON v.driver_id = o.driver_id AND v.is_current
     WHERE ${where} ORDER BY o.pickup_at, o.id`,
    values,
    db,
  );
}

const withoutPosition = ({ id, name, area, city }: Place): Place => ({ id, name, area, city });

function offerOf({ pickup, dropoff, ...row }: Row): Offer {
  const distanceKm = roadKm(pickup, dropoff);
  return { ...row, pickup: withoutPosition(pickup), dropoff: withoutPosition(dropoff), distanceKm, fare: fareFor(row.vehicleType, distanceKm) };
}

// ------------------------------------------------------------- For drivers

/** The offers of a driver that still wait for a rider. */
export const offersBy = async (driver: User): Promise<Offer[]> => (await select(`o.driver_id = $1 AND ${isFree}`, [driver.id])).map(offerOf);

export async function addOffer(driver: User, input: z.infer<typeof offerInput>): Promise<Offer> {
  const { pickup, dropoff } = await planTrip(input);
  const pickupAt = wholeMinute(input.pickupAt);
  checkPickupTime(pickupAt);
  return inTransaction(async (db) => {
    await lockDriver(db, driver.id);
    const [other] = await query(
      `SELECT 1 FROM (
         SELECT pickup_at FROM offers WHERE driver_id = $1 AND withdrawn_at IS NULL
         UNION ALL SELECT pickup_at FROM rides WHERE driver_id = $1 AND status IN ('accepted', 'started')
       ) AS mine WHERE pickup_at > $2::timestamptz - make_interval(mins => $3) AND pickup_at < $2::timestamptz + make_interval(mins => $3) LIMIT 1`,
      [driver.id, pickupAt, minMinutesBetweenRides],
      db,
    );
    if (other) throw new AppError(409, 'DRIVER_BUSY', `You already have a ride or an offer within ${minMinutesBetweenRides} minutes of this one.`);
    const [created] = await query<{ id: number }>(
      'INSERT INTO offers (driver_id, pickup_id, dropoff_id, pickup_at) VALUES ($1, $2, $3, $4) RETURNING id',
      [driver.id, pickup.id, dropoff.id, pickupAt],
      db,
    );
    return offerOf((await select('o.id = $1', [created!.id], db))[0]!);
  });
}

export async function withdrawOffer(driver: User, offerId: number): Promise<void> {
  const changed = await query('UPDATE offers SET withdrawn_at = coalesce(withdrawn_at, now()) WHERE id = $1 AND driver_id = $2 RETURNING id', [offerId, driver.id]);
  if (!changed.length) throw new AppError(404, 'OFFER_NOT_FOUND', 'This offer does not exist.');
}

/** One driver can only do one thing at a time: offer, accept or be taken by a rider. */
async function lockDriver(db: Db, driverId: number): Promise<void> {
  await query('SELECT user_id FROM driver_profiles WHERE user_id = $1 FOR UPDATE', [driverId], db);
}

// -------------------------------------------------------------- For riders

export interface Search {
  pickup: PlaceWithPosition;
  dropoff: PlaceWithPosition;
  passengers?: number | undefined;
  vehicleType?: VehicleType | undefined;
  /** The time that the rider wants. Without it, all coming offers count. */
  pickupAt?: Date | undefined;
  /** Only offers on this day in Islamabad, like 2027-01-05. */
  date?: string | undefined;
}

/** Free offers that start near the pickup and end near the drop-off. The best ones come first. */
export async function offersNear({ pickup, dropoff, passengers = 1, vehicleType, pickupAt, date }: Search): Promise<(Offer & OfferNearby)[]> {
  const rows = await select(
    `${isFree} AND v.seats >= $1 AND ($2::text IS NULL OR v.type = $2)
     AND ($3::timestamptz IS NULL OR o.pickup_at BETWEEN $3::timestamptz - make_interval(mins => $4) AND $3::timestamptz + make_interval(mins => $4))
     AND ($5::date IS NULL OR (o.pickup_at AT TIME ZONE 'Asia/Karachi')::date = $5::date)`,
    [passengers, vehicleType ?? null, pickupAt ?? null, maxMinutesApart, date ?? null],
  );
  const apart = (offer: Offer) => (pickupAt ? Math.abs(offer.pickupAt.getTime() - pickupAt.getTime()) : offer.pickupAt.getTime());
  return rows
    .map((row) => ({ offer: row, pickupKm: straightKm(pickup, row.pickup), dropoffKm: straightKm(dropoff, row.dropoff) }))
    .filter(({ pickupKm, dropoffKm }) => pickupKm <= maxDistanceKm && dropoffKm <= maxDistanceKm)
    .map(({ offer, pickupKm, dropoffKm }) => ({ ...offerOf(offer), pickupKm: oneDecimal(pickupKm), dropoffKm: oneDecimal(dropoffKm) }))
    .sort((a, b) => apart(a) - apart(b) || a.pickupKm + a.dropoffKm - (b.pickupKm + b.dropoffKm));
}

const oneDecimal = (km: number) => Math.round(km * 10) / 10;

/** The phone number is only for riders who can still take the offer. */
export const offerFor = <Shown extends Offer>(offer: Shown): Shown => (offer.isFree ? offer : { ...offer, driver: { ...offer.driver, phone: null } });

/** Offers that a chat answer showed, as they are now. */
export async function offersShown(shown: OfferNearby[]): Promise<(Offer & OfferNearby)[]> {
  if (!shown.length) return [];
  const rows = await select('o.id = ANY($1)', [shown.map((offer) => offer.id)]);
  const now = new Map(rows.map((row) => [row.id, offerFor(offerOf(row))]));
  return shown.flatMap((offer) => (now.has(offer.id) ? [{ ...now.get(offer.id)!, ...offer }] : []));
}

export const takeInput = z.object({
  passengers: z.number('Please choose the number of passengers.').int().min(1, 'At least 1 passenger is needed.'),
  requestKey: z.string().min(8).max(80),
});

/** Makes a ride out of an offer. Its driver has agreed by offering it, so the ride is accepted at once. */
export async function takeOffer(rider: User, offerId: number, { passengers, requestKey }: z.infer<typeof takeInput>, bookedBy: 'form' | 'ai'): Promise<Ride> {
  const saved = async () => (await query<{ id: number }>('SELECT id FROM rides WHERE rider_id = $1 AND request_key = $2', [rider.id, requestKey]))[0];
  const before = await saved(); // a second tap, or the internet dropped
  if (before) return (await findRide(before.id))!;

  const gone = () => new AppError(409, 'OFFER_GONE', 'This ride is not available any more.');
  try {
    const ride = await inTransaction(async (db) => {
      const [offered] = await query<{ driverId: number }>('SELECT driver_id AS "driverId" FROM offers WHERE id = $1', [offerId], db);
      if (!offered) throw gone();
      await lockDriver(db, offered.driverId);
      const [row] = await select(`o.id = $1 AND ${isFree}`, [offerId], db);
      if (!row) throw gone();
      const { pickup, dropoff, pickupAt, vehicleType, seats, distanceKm, fare, driver } = offerOf(row);
      checkPassengers(vehicleType, passengers, seats);

      const [created] = await query<{ id: number }>(
        `INSERT INTO rides (rider_id, driver_id, vehicle_id, status, pickup_id, dropoff_id, pickup_at, passengers, vehicle_type,
                            distance_km, estimated_fare, booked_by, request_key)
         VALUES ($1, $2, (SELECT id FROM vehicles WHERE driver_id = $2 AND is_current), 'accepted', $3, $4, $5, $6, $7, $8, $9, $10, $11) RETURNING id`,
        [rider.id, driver.id, pickup.id, dropoff.id, pickupAt, passengers, vehicleType, distanceKm, fare, bookedBy, requestKey],
        db,
      );
      await query(
        `INSERT INTO ride_events (ride_id, from_status, to_status, changed_by) VALUES ($1, NULL, 'requested', $2), ($1, 'requested', 'accepted', $3)`,
        [created!.id, rider.id, driver.id],
        db,
      );
      return (await findRide(created!.id, db))!;
    });
    notify.offerTaken(ride);
    return ride;
  } catch (error) {
    if (isDuplicate(error, 'rides_request_key')) return (await findRide((await saved())!.id))!;
    if (isDuplicate(error, 'rides_no_duplicates')) throw new AppError(409, 'DUPLICATE_RIDE', 'You already booked a ride with the same places and time.');
    throw error;
  }
}
