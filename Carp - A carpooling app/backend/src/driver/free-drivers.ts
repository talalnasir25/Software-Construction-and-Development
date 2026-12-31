// Finds the drivers who could take a ride.

import { rules, type VehicleType } from '../config.ts';
import { query } from '../db.ts';
import { gaveBack } from '../rides/rides.ts';

interface Wish {
  id?: number;
  vehicleType: VehicleType;
  passengers: number;
  pickupAt: Date;
}

/** Everyone who is online, has the right vehicle and no other ride at that time, and did not cancel this ride before. */
export async function freeDrivers({ id = 0, vehicleType, passengers, pickupAt }: Wish): Promise<number[]> {
  const drivers = await query<{ id: number }>(
    `SELECT p.user_id AS id FROM driver_profiles p JOIN vehicles v ON v.driver_id = p.user_id AND v.is_current
     WHERE p.is_online AND v.type = $1 AND v.seats >= $2
       AND NOT EXISTS (
         SELECT 1 FROM rides r WHERE r.driver_id = p.user_id AND r.status IN ('accepted', 'started')
         AND r.pickup_at > $3::timestamptz - make_interval(mins => $4) AND r.pickup_at < $3::timestamptz + make_interval(mins => $4)
       )
       AND NOT ${gaveBack('p.user_id', '$5')}`,
    [vehicleType, passengers, pickupAt, rules.drivers.minMinutesBetweenRides, id],
  );
  return drivers.map((driver) => driver.id);
}
