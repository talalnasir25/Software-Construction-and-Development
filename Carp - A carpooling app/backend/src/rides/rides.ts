// Reads rides from the database, and decides what each person may see of them.

import type { VehicleType } from '../config.ts';
import { query, type Db } from '../db.ts';
import type { Place } from '../locations/search.ts';
import { ratingOf, type Rating, type User } from '../users/users.ts';

export const rideStatuses = ['requested', 'accepted', 'started', 'completed', 'cancelled'] as const;
export type RideStatus = (typeof rideStatuses)[number];

/** What one person gave for one ride. */
export interface GivenRating {
  stars: number;
  comment: string | null;
}

export interface Ride {
  id: number;
  status: RideStatus;
  pickup: Place;
  dropoff: Place;
  pickupAt: Date;
  passengers: number;
  vehicleType: VehicleType;
  distanceKm: number;
  estimatedFare: number;
  finalFare: number | null;
  commission: number | null;
  cancelFee: number;
  cancelReason: string | null;
  bookedBy: 'form' | 'ai';
  createdAt: Date;
  rider: { id: number; name: string; phone: string | null; rating: Rating | null };
  driver: {
    id: number;
    name: string;
    phone: string | null;
    rating: Rating | null;
    vehicle: { model: string; color: string; plate: string };
  } | null;
  ratings: { byRider: GivenRating | null; byDriver: GivenRating | null };
}

const ratingBy = (person: string) =>
  `(SELECT json_build_object('stars', stars, 'comment', comment) FROM ratings WHERE ride_id = r.id AND rated_by = ${person})`;

export const selectRide = `
  SELECT r.id, r.status, r.pickup_at AS "pickupAt", r.passengers, r.vehicle_type AS "vehicleType",
         r.distance_km AS "distanceKm", r.estimated_fare AS "estimatedFare", r.final_fare AS "finalFare",
         r.commission, r.cancel_fee AS "cancelFee", r.cancel_reason AS "cancelReason",
         r.booked_by AS "bookedBy", r.created_at AS "createdAt",
         json_build_object('id', a.id, 'name', a.name, 'area', a.area, 'city', a.city) AS pickup,
         json_build_object('id', b.id, 'name', b.name, 'area', b.area, 'city', b.city) AS dropoff,
         json_build_object('id', u.id, 'name', u.full_name, 'phone', u.phone, 'rating', ${ratingOf('u.id')}) AS rider,
         CASE WHEN d.id IS NOT NULL THEN json_build_object(
           'id', d.id, 'name', d.full_name, 'phone', d.phone, 'rating', ${ratingOf('d.id')},
           'vehicle', json_build_object('model', v.model, 'color', v.color, 'plate', v.plate)
         ) END AS driver,
         json_build_object('byRider', ${ratingBy('r.rider_id')}, 'byDriver', ${ratingBy('r.driver_id')}) AS ratings
  FROM rides r
  JOIN locations a ON a.id = r.pickup_id
  JOIN locations b ON b.id = r.dropoff_id
  JOIN users u ON u.id = r.rider_id
  LEFT JOIN users d ON d.id = r.driver_id
  LEFT JOIN vehicles v ON v.id = r.vehicle_id`;

export async function findRide(id: number, db?: Db): Promise<Ride | null> {
  const [ride] = await query<Ride>(`${selectRide} WHERE r.id = $1`, [id], db);
  return ride ?? null;
}

export async function ridesOf(user: User, list: 'upcoming' | 'past'): Promise<Ride[]> {
  const mine = user.role === 'driver' ? 'r.driver_id' : 'r.rider_id';
  return list === 'upcoming'
    ? query<Ride>(`${selectRide} WHERE ${mine} = $1 AND r.status IN ('requested', 'accepted', 'started') ORDER BY r.pickup_at, r.id`, [user.id])
    : query<Ride>(`${selectRide} WHERE ${mine} = $1 AND r.status IN ('completed', 'cancelled') ORDER BY r.pickup_at DESC, r.id DESC LIMIT 100`, [user.id]);
}

export async function eventsOf(rideId: number) {
  return query<{ from: RideStatus | null; status: RideStatus; at: Date }>(
    'SELECT from_status AS "from", to_status AS status, created_at AS at FROM ride_events WHERE ride_id = $1 ORDER BY id',
    [rideId],
  );
}

/** SQL: did this driver accept the ride before, and then cancel it? Such a ride is only for other drivers. */
export const gaveBack = (driverId: string, rideId: string): string =>
  `EXISTS (SELECT 1 FROM ride_events WHERE ride_id = ${rideId} AND changed_by = ${driverId} AND from_status = 'accepted' AND to_status = 'requested')`;

/** Only the rider, the driver and the admin can open a ride. */
export function maySee(user: User, ride: Ride): boolean {
  return user.role === 'admin' || ride.rider.id === user.id || ride.driver?.id === user.id;
}

/**
 * Phone numbers are only shared while two people need them, and only drivers see the commission.
 * Of the two ratings, everyone only sees the one that they gave.
 */
export function rideFor(user: User, ride: Ride): Ride {
  if (user.role === 'admin') return ride;
  const canCall = ride.status === 'accepted' || ride.status === 'started';
  const { byRider, byDriver } = ride.ratings;
  return {
    ...ride,
    ratings: user.role === 'driver' ? { byRider: null, byDriver } : { byRider, byDriver: null },
    commission: user.role === 'driver' ? ride.commission : null,
    rider: { ...ride.rider, phone: canCall ? ride.rider.phone : null },
    driver: ride.driver && { ...ride.driver, phone: canCall ? ride.driver.phone : null },
  };
}
