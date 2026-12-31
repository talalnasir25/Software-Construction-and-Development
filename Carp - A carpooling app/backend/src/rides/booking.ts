// Books a ride. The form and the AI agent both use createRide, so both follow the same rules.

import { z } from 'zod';
import { rules, vehicleTypes, type VehicleType } from '../config.ts';
import { inTransaction, isDuplicate, query } from '../db.ts';
import { AppError } from '../errors.ts';
import { fareFor, roadKm } from '../fares/fares.ts';
import { findPlace, type PlaceWithPosition } from '../locations/places.ts';
import { notify } from '../notify/notify.ts';
import { findRide, type Ride } from './rides.ts';
import { cancelRideIn } from './status.ts';

const placeId = (which: string) => z.number(`Please choose a ${which} place.`).int();

export const tripInput = z.object({
  pickupId: placeId('pickup'),
  dropoffId: placeId('drop-off'),
});

export const rideInput = tripInput.extend({
  pickupAt: z.iso.datetime({ offset: true, error: 'Please choose a date and time.' }).transform((text) => new Date(text)),
  passengers: z.number('Please choose the number of passengers.').int().min(1, 'At least 1 passenger is needed.'),
  vehicleType: z.enum(vehicleTypes, 'Please choose car or bike.'),
  requestKey: z.string().min(8).max(80),
});

export type RideRequest = z.infer<typeof rideInput>;

/** Both places and the distance between them, or an error if that is no real trip. */
export async function planTrip({ pickupId, dropoffId }: z.infer<typeof tripInput>) {
  const [pickup, dropoff] = await Promise.all([findPlace(pickupId), findPlace(dropoffId)]);
  if (!pickup || !dropoff) throw new AppError(400, 'UNKNOWN_PLACE', "We don't know this place. Please choose one from the list.");
  if (pickup.id === dropoff.id) throw new AppError(400, 'SAME_PLACE', 'Pickup and drop-off are the same place.');
  return { pickup, dropoff, distanceKm: roadKm(pickup, dropoff) } satisfies {
    pickup: PlaceWithPosition;
    dropoff: PlaceWithPosition;
    distanceKm: number;
  };
}

const minute = 60_000;

export const wholeMinute = (moment: Date): Date => new Date(Math.floor(moment.getTime() / minute) * minute);

export function checkPickupTime(pickupAt: Date, now = new Date()): void {
  const { minMinutesAhead, maxDaysAhead } = rules.booking;
  const wait = pickupAt.getTime() - now.getTime();
  if (wait < 0) throw new AppError(400, 'PAST_TIME', 'This time has already passed. Please choose a later one.');
  if (wait < minMinutesAhead * minute) {
    throw new AppError(400, 'TOO_SOON', `Please choose a time at least ${minMinutesAhead} minutes from now.`);
  }
  if (wait > maxDaysAhead * 24 * 60 * minute) {
    throw new AppError(400, 'TOO_FAR', `Rides can be booked up to ${maxDaysAhead} days ahead.`);
  }
}

export function checkPassengers(vehicleType: VehicleType, passengers: number, seats = Infinity): void {
  const maxPassengers = Math.min(seats, rules.vehicles[vehicleType].maxPassengers);
  if (passengers <= maxPassengers) return;
  const people = maxPassengers === 1 ? '1 passenger' : `${maxPassengers} passengers`;
  throw new AppError(400, 'TOO_MANY_PASSENGERS', `${seats === Infinity ? `A ${vehicleType}` : `This ${vehicleType}`} takes at most ${people}.`, { maxPassengers });
}

/** [replaces] is a booked ride that is cancelled in the same step: either both happen or nothing. */
export async function createRide(
  riderId: number,
  request: RideRequest,
  bookedBy: 'form' | 'ai',
  { now = new Date(), replaces }: { now?: Date; replaces?: number | undefined } = {},
): Promise<{ ride: Ride; isNew: boolean }> {
  // The same request again (a second tap, or the internet dropped): show the ride that was already saved.
  const saved = await findByRequestKey(riderId, request.requestKey);
  if (saved) return { ride: saved, isNew: false };

  const { pickup, dropoff, distanceKm } = await planTrip(request);
  const pickupAt = wholeMinute(request.pickupAt);
  checkPickupTime(pickupAt, now);
  const { vehicleType, passengers } = request;
  checkPassengers(vehicleType, passengers);

  try {
    const id = await inTransaction(async (db) => {
      if (replaces !== undefined) await cancelRideIn(db, riderId, replaces, { onlyRequested: true });
      const [ride] = await query<{ id: number }>(
        `INSERT INTO rides (rider_id, pickup_id, dropoff_id, pickup_at, passengers, vehicle_type,
                            distance_km, estimated_fare, booked_by, request_key)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) RETURNING id`,
        [riderId, pickup.id, dropoff.id, pickupAt, passengers, vehicleType, distanceKm, fareFor(vehicleType, distanceKm), bookedBy, request.requestKey],
        db,
      );
      await query('INSERT INTO ride_events (ride_id, to_status, changed_by) VALUES ($1, $2, $3)', [ride!.id, 'requested', riderId], db);
      return ride!.id;
    });
    const ride = (await findRide(id))!;
    notify.newRequest(ride);
    return { ride, isNew: true };
  } catch (error) {
    if (isDuplicate(error, 'rides_request_key')) {
      return { ride: (await findByRequestKey(riderId, request.requestKey))!, isNew: false };
    }
    if (isDuplicate(error, 'rides_no_duplicates')) {
      const [same] = await query<{ id: number }>(
        `SELECT id FROM rides WHERE rider_id = $1 AND pickup_id = $2 AND dropoff_id = $3 AND pickup_at = $4
         AND status IN ('requested', 'accepted', 'started')`,
        [riderId, pickup.id, dropoff.id, pickupAt],
      );
      throw new AppError(409, 'DUPLICATE_RIDE', 'You already booked this ride.', { rideId: same?.id });
    }
    throw error;
  }
}

async function findByRequestKey(riderId: number, requestKey: string): Promise<Ride | null> {
  const [row] = await query<{ id: number }>('SELECT id FROM rides WHERE rider_id = $1 AND request_key = $2', [riderId, requestKey]);
  return row ? findRide(row.id) : null;
}
