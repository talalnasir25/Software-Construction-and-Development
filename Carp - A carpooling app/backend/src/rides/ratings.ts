// After a ride, the rider rates the driver and the driver rates the rider.

import { z } from 'zod';
import { query } from '../db.ts';
import { AppError } from '../errors.ts';
import type { User } from '../users/users.ts';
import { findRide, maySee, type Ride } from './rides.ts';

const oneToFive = 'Please choose 1 to 5 stars.';

export const ratingInput = z.object({
  stars: z.number(oneToFive).int(oneToFive).min(1, oneToFive).max(5, oneToFive),
  comment: z.string('Please write the comment as text.').trim().max(300, 'Please use at most 300 characters.').nullish(),
});

/** Saves a rating, or changes the one that this person gave before. */
export async function rateRide(user: User, rideId: number, { stars, comment }: z.infer<typeof ratingInput>): Promise<Ride> {
  const ride = await findRide(rideId);
  if (!ride || !maySee(user, ride)) throw new AppError(404, 'RIDE_NOT_FOUND', 'This ride does not exist.');
  if (ride.status !== 'completed') throw new AppError(409, 'NOT_COMPLETED', 'You can rate a ride when it is completed.');
  const ratedUser = user.id === ride.rider.id ? ride.driver!.id : ride.rider.id;
  await query(
    `INSERT INTO ratings (ride_id, rated_by, rated_user, stars, comment) VALUES ($1, $2, $3, $4, $5)
     ON CONFLICT (ride_id, rated_by) DO UPDATE SET stars = excluded.stars, comment = excluded.comment, created_at = now()`,
    [ride.id, user.id, ratedUser, stars, comment || null],
  );
  return (await findRide(rideId))!;
}
