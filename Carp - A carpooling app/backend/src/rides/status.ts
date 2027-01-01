// Moves a ride forward:
//
//   requested <--> accepted ---> started ---> completed
//       |              |
//       +--------------+---> cancelled
//
// It only goes back to "requested" if the driver cancels in time: then other drivers can take it.
// Every step only works if the ride is still in the expected status at that very
// moment. So if two drivers accept together, the database lets exactly one through.

import type pg from 'pg';
import { rules } from '../config.ts';
import { inTransaction, isDuplicate, query, type Db } from '../db.ts';
import { AppError } from '../errors.ts';
import { percentOf } from '../fares/fares.ts';
import { notify } from '../notify/notify.ts';
import type { User } from '../users/users.ts';
import { forgetPosition } from './live-map.ts';
import { findRide, gaveBack, type Ride, type RideStatus } from './rides.ts';

const notFound = () => new AppError(404, 'RIDE_NOT_FOUND', 'This ride does not exist.');

const statusMessages: Record<RideStatus, string> = {
  requested: 'No driver has accepted this ride yet.',
  accepted: 'This ride is already accepted.',
  started: 'This ride has already started.',
  completed: 'This ride is already completed.',
  cancelled: 'This ride is already cancelled.',
};
const wrongStatus = (ride: Ride) => new AppError(409, 'WRONG_STATUS', statusMessages[ride.status], { status: ride.status });
const alreadyStarted = () => new AppError(409, 'ALREADY_STARTED', "This ride has already started, so it can't be cancelled.");

async function saveEvent(db: Db, rideId: number, from: RideStatus, to: RideStatus, changedBy: number): Promise<void> {
  await query('INSERT INTO ride_events (ride_id, from_status, to_status, changed_by) VALUES ($1, $2, $3, $4)', [rideId, from, to, changedBy], db);
}

/** Locks a ride of this rider or driver, so that nobody else can change it at the same moment. */
async function lockOwnRide(db: Db, owner: 'rider_id' | 'driver_id', userId: number, rideId: number): Promise<Ride> {
  const [mine] = await query(`SELECT id FROM rides WHERE id = $1 AND ${owner} = $2 FOR UPDATE`, [rideId, userId], db);
  if (!mine) throw notFound();
  return (await findRide(rideId, db))!;
}

export async function acceptRide(driver: User, rideId: number): Promise<Ride> {
  const accepted = await inTransaction(async (db) => {
    // Locks this driver, so one driver can't accept two rides at the same moment.
    const [profile] = await query<{ isOnline: boolean; vehicleId: number; type: string; seats: number }>(
      `SELECT p.is_online AS "isOnline", v.id AS "vehicleId", v.type, v.seats
       FROM driver_profiles p JOIN vehicles v ON v.driver_id = p.user_id AND v.is_current
       WHERE p.user_id = $1 FOR UPDATE OF p`,
      [driver.id],
      db,
    );
    if (!profile?.isOnline) throw new AppError(409, 'DRIVER_OFFLINE', 'Please go online first.');

    const ride = await findRide(rideId, db);
    if (!ride) throw notFound();
    if (ride.status !== 'requested') throw rideTaken(ride);
    if (profile.type !== ride.vehicleType || profile.seats < ride.passengers) {
      throw new AppError(409, 'VEHICLE_DOES_NOT_FIT', 'Your vehicle does not fit this request.');
    }
    const [before] = await query<{ gaveBack: boolean }>(`SELECT ${gaveBack('$1', '$2')} AS "gaveBack"`, [driver.id, rideId], db);
    if (before!.gaveBack) throw new AppError(409, 'GAVE_BACK', 'You cancelled this ride before, so it is for other drivers now.');
    if (await isBusy(db, driver.id, ride.pickupAt)) {
      const { minMinutesBetweenRides } = rules.drivers;
      throw new AppError(409, 'DRIVER_BUSY', `You already have a ride within ${minMinutesBetweenRides} minutes of this one.`);
    }

    const changed = await query(
      `UPDATE rides SET status = 'accepted', driver_id = $2, vehicle_id = $3, updated_at = now()
       WHERE id = $1 AND status = 'requested' RETURNING id`,
      [rideId, driver.id, profile.vehicleId],
      db,
    );
    if (!changed.length) throw rideTaken((await findRide(rideId, db))!);
    await saveEvent(db, rideId, 'requested', 'accepted', driver.id);
    return (await findRide(rideId, db))!;
  });
  notify.accepted(accepted);
  return accepted;
}

const rideTaken = (ride: Ride) =>
  ride.status === 'cancelled'
    ? new AppError(409, 'RIDE_CANCELLED', 'The rider cancelled this request.')
    : new AppError(409, 'RIDE_TAKEN', 'Another driver was faster.');

/** Does this driver already have a ride around this time? */
async function isBusy(db: Db, driverId: number, pickupAt: Date): Promise<boolean> {
  const [other] = await query(
    `SELECT 1 FROM rides WHERE driver_id = $1 AND status IN ('accepted', 'started')
     AND pickup_at > $2::timestamptz - make_interval(mins => $3) AND pickup_at < $2::timestamptz + make_interval(mins => $3) LIMIT 1`,
    [driverId, pickupAt, rules.drivers.minMinutesBetweenRides],
    db,
  );
  return other !== undefined;
}

export async function startRide(driver: User, rideId: number): Promise<Ride> {
  try {
    const ride = await moveOwnRide(driver, rideId, 'accepted', 'started');
    notify.started(ride);
    return ride;
  } catch (error) {
    if (isDuplicate(error, 'rides_one_started')) {
      throw new AppError(409, 'ALREADY_DRIVING', 'Please complete your current ride first.');
    }
    throw error;
  }
}

export async function completeRide(driver: User, rideId: number): Promise<Ride> {
  const completed = await moveOwnRide(driver, rideId, 'started', 'completed', async (db, ride) => {
    const fare = ride.estimatedFare; // the price is fixed when booking, whatever way the driver takes
    await query('UPDATE rides SET status = $2, final_fare = $3, commission = $4, updated_at = now() WHERE id = $1', [
      ride.id,
      'completed',
      fare,
      percentOf(rules.commissionPercent, fare),
    ], db);
    await forgetPosition(db, driver.id);
  });
  notify.completed(completed);
  return completed;
}

async function moveOwnRide(
  driver: User,
  rideId: number,
  from: RideStatus,
  to: RideStatus,
  update?: (db: pg.PoolClient, ride: Ride) => Promise<void>,
): Promise<Ride> {
  return inTransaction(async (db) => {
    const ride = await lockOwnRide(db, 'driver_id', driver.id, rideId);
    if (ride.status !== from) throw wrongStatus(ride);
    if (update) await update(db, ride);
    else await query('UPDATE rides SET status = $2, updated_at = now() WHERE id = $1', [rideId, to], db);
    await saveEvent(db, rideId, from, to, driver.id);
    return (await findRide(rideId, db))!;
  });
}

/** What cancelling would cost the rider right now. */
export const cancelFeeOf = (ride: Ride): number =>
  ride.status === 'accepted' ? percentOf(rules.cancellation.feePercentAfterAccept, ride.estimatedFare) : 0;

export async function cancelRide(rider: User, rideId: number): Promise<Ride> {
  const ride = await inTransaction((db) => cancelRideIn(db, rider.id, rideId));
  if (ride.driver) notify.riderCancelled(ride);
  return ride;
}

/** The same as a part of something bigger, for example when a ride is replaced by a changed one. */
export async function cancelRideIn(db: Db, riderId: number, rideId: number, { onlyRequested = false } = {}): Promise<Ride> {
  const ride = await lockOwnRide(db, 'rider_id', riderId, rideId);
  if (ride.status === 'started') throw alreadyStarted();
  if (ride.status !== 'requested' && ride.status !== 'accepted') throw wrongStatus(ride);
  if (onlyRequested && ride.status === 'accepted') {
    throw new AppError(409, 'ALREADY_ACCEPTED', 'A driver has already accepted this ride. To change it, cancel it and book a new one.');
  }
  await query(
    `UPDATE rides SET status = 'cancelled', cancel_reason = 'rider', cancel_fee = $2, updated_at = now() WHERE id = $1`,
    [rideId, cancelFeeOf(ride)],
    db,
  );
  if (ride.driver) await forgetPosition(db, ride.driver.id);
  await saveEvent(db, rideId, ride.status, 'cancelled', riderId);
  return (await findRide(rideId, db))!;
}

/**
 * A driver can't take an accepted ride after all. Before the pickup time, the ride goes back to the
 * other drivers, because the rider still needs one. After it, the ride is over: then usually the
 * rider did not come.
 */
export async function cancelAsDriver(driver: User, rideId: number): Promise<Ride> {
  const cancelled = await inTransaction(async (db) => {
    const ride = await lockOwnRide(db, 'driver_id', driver.id, rideId);
    if (ride.status === 'started') throw alreadyStarted();
    if (ride.status !== 'accepted') throw wrongStatus(ride);
    const isEarly = ride.pickupAt.getTime() > Date.now();
    await query(
      isEarly
        ? `UPDATE rides SET status = 'requested', driver_id = NULL, vehicle_id = NULL, updated_at = now() WHERE id = $1`
        : `UPDATE rides SET status = 'cancelled', cancel_reason = 'driver', updated_at = now() WHERE id = $1`,
      [rideId],
      db,
    );
    // The driver can't come at that time, so an own offer around it would be wrong too.
    await query(
      `UPDATE offers SET withdrawn_at = now() WHERE driver_id = $1 AND withdrawn_at IS NULL
       AND pickup_at > $2::timestamptz - make_interval(mins => $3) AND pickup_at < $2::timestamptz + make_interval(mins => $3)`,
      [driver.id, ride.pickupAt, rules.drivers.minMinutesBetweenRides],
      db,
    );
    await forgetPosition(db, driver.id);
    await saveEvent(db, rideId, 'accepted', isEarly ? 'requested' : 'cancelled', driver.id);
    return (await findRide(rideId, db))!;
  });
  if (cancelled.status === 'requested') {
    notify.driverLeft(cancelled);
    notify.newRequest(cancelled);
  } else {
    notify.driverCancelled(cancelled);
  }
  return cancelled;
}

/** Cancels requests that no driver wanted. Runs every minute. */
export async function cancelExpiredRides(): Promise<number> {
  const expired = await query<{ id: number }>(
    `WITH expired AS (
       UPDATE rides SET status = 'cancelled', cancel_reason = 'no_driver', updated_at = now()
       WHERE status = 'requested' AND pickup_at < now() - make_interval(mins => $1)
       RETURNING id
     )
     INSERT INTO ride_events (ride_id, from_status, to_status) SELECT id, 'requested', 'cancelled' FROM expired RETURNING ride_id AS id`,
    [rules.booking.cancelUnacceptedAfterMinutes],
  );
  for (const { id } of expired) notify.noDriver((await findRide(id))!);
  return expired.length;
}
