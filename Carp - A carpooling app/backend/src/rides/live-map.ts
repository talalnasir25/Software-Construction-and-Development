// The live map: the driver's phone sends its position, and the people of the ride see it.
// This only works while the ride is "live": accepted and close to its pickup time, or started.

import { z } from 'zod';
import { rules } from '../config.ts';
import { query, type Db } from '../db.ts';
import type { Ride } from './rides.ts';

const { minutesBeforePickup, endHoursAfterPickup, forgetAfterMinutes } = rules.liveMap;

export const positionInput = z.object({
  latitude: z.number('The position is not valid.').min(-90).max(90),
  longitude: z.number('The position is not valid.').min(-180).max(180),
});
export type Position = z.infer<typeof positionInput>;

/** SQL. The last part ends rides that a driver forgot to complete. Otherwise the GPS would never stop. */
const isLive = `(
  (r.status = 'started' OR (r.status = 'accepted' AND r.pickup_at < now() + make_interval(mins => ${minutesBeforePickup})))
  AND r.pickup_at > now() - make_interval(hours => ${endHoursAfterPickup})
)`;

/** Does this driver have a live ride? Then the phone should send its position. */
export async function hasLiveRide(driverId: number): Promise<boolean> {
  const [ride] = await query(`SELECT 1 FROM rides r WHERE r.driver_id = $1 AND ${isLive} LIMIT 1`, [driverId]);
  return ride !== undefined;
}

/** Saves the position, but only during a live ride. Returns false if the phone should stop. */
export async function savePosition(driverId: number, { latitude, longitude }: Position): Promise<boolean> {
  const saved = await query(
    `INSERT INTO driver_positions (driver_id, latitude, longitude)
     SELECT $1::int, $2::float8, $3::float8 WHERE EXISTS (SELECT 1 FROM rides r WHERE r.driver_id = $1 AND ${isLive})
     ON CONFLICT (driver_id) DO UPDATE SET latitude = excluded.latitude, longitude = excluded.longitude, saved_at = now()
     RETURNING driver_id`,
    [driverId, latitude, longitude],
  );
  return saved.length > 0;
}

/** What the map of a ride shows, for people who may see the ride. The age is in seconds, because a phone's clock can be wrong. */
export async function mapOf(ride: Ride) {
  const [row] = await query<{ pickup: Position; dropoff: Position; isLive: boolean; driver: (Position & { secondsAgo: number }) | null }>(
    `SELECT json_build_object('latitude', a.latitude, 'longitude', a.longitude) AS pickup,
            json_build_object('latitude', b.latitude, 'longitude', b.longitude) AS dropoff,
            ${isLive} AS "isLive",
            CASE WHEN ${isLive} AND p.saved_at > now() - make_interval(mins => ${forgetAfterMinutes}) THEN json_build_object(
              'latitude', p.latitude, 'longitude', p.longitude,
              'secondsAgo', greatest(0, floor(extract(epoch FROM now() - p.saved_at)))::int
            ) END AS driver
     FROM rides r
     JOIN locations a ON a.id = r.pickup_id
     JOIN locations b ON b.id = r.dropoff_id
     LEFT JOIN driver_positions p ON p.driver_id = r.driver_id
     WHERE r.id = $1`,
    [ride.id],
  );
  return { ...row!, minutesBeforePickup };
}

/** When a ride ends. If the driver has another live ride, the phone sends the next position in a few seconds. */
export async function forgetPosition(db: Db, driverId: number): Promise<void> {
  await query('DELETE FROM driver_positions WHERE driver_id = $1', [driverId], db);
}

/** Runs every minute. */
export async function forgetOldPositions(): Promise<void> {
  await query('DELETE FROM driver_positions WHERE saved_at < now() - make_interval(mins => $1)', [forgetAfterMinutes]);
}
