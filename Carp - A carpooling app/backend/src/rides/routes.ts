// Prices, booking, the ride list, one ride, and every change of status.

import { Router, type Request } from 'express';
import { z } from 'zod';
import { currentUser, requireLogin } from '../auth/guard.ts';
import { AppError } from '../errors.ts';
import { faresFor } from '../fares/fares.ts';
import { createRide, planTrip, rideInput, tripInput } from './booking.ts';
import { mapOf } from './live-map.ts';
import { rateRide, ratingInput } from './ratings.ts';
import { eventsOf, findRide, maySee, rideFor, ridesOf } from './rides.ts';
import { acceptRide, cancelAsDriver, cancelFeeOf, cancelRide, completeRide, startRide } from './status.ts';

const listInput = z.object({ list: z.enum(['upcoming', 'past'], 'Please ask for upcoming or past rides.') });

function rideId(req: Request): number {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id < 1 || id > 2_147_483_647) throw new AppError(404, 'RIDE_NOT_FOUND', 'This ride does not exist.');
  return id;
}

export const rideRoutes = Router();

rideRoutes.post('/fares/estimate', requireLogin('rider'), async (req, res) => {
  const { distanceKm } = await planTrip(tripInput.parse(req.body));
  res.json({ distanceKm, fares: faresFor(distanceKm) });
});

rideRoutes.post('/rides', requireLogin('rider'), async (req, res) => {
  const user = currentUser(res);
  const { ride, isNew } = await createRide(user.id, rideInput.parse(req.body), 'form');
  res.status(isNew ? 201 : 200).json({ ride: rideFor(user, ride) });
});

rideRoutes.get('/rides', requireLogin('rider', 'driver'), async (req, res) => {
  const user = currentUser(res);
  const { list } = listInput.parse(req.query);
  res.json({ rides: (await ridesOf(user, list)).map((ride) => rideFor(user, ride)) });
});

rideRoutes.get('/rides/:id', requireLogin(), async (req, res) => {
  const user = currentUser(res);
  const ride = await findRide(rideId(req));
  // Someone else's ride looks the same as no ride at all.
  if (!ride || !maySee(user, ride)) throw new AppError(404, 'RIDE_NOT_FOUND', 'This ride does not exist.');
  res.json({ ride: rideFor(user, ride), events: await eventsOf(ride.id), cancelFeeNow: cancelFeeOf(ride), map: await mapOf(ride) });
});

rideRoutes.post('/rides/:id/cancel', requireLogin('rider', 'driver'), async (req, res) => {
  const user = currentUser(res);
  const cancel = user.role === 'driver' ? cancelAsDriver : cancelRide;
  res.json({ ride: rideFor(user, await cancel(user, rideId(req))) });
});

rideRoutes.put('/rides/:id/rating', requireLogin('rider', 'driver'), async (req, res) => {
  const user = currentUser(res);
  res.json({ ride: rideFor(user, await rateRide(user, rideId(req), ratingInput.parse(req.body))) });
});

for (const [step, move] of [['accept', acceptRide], ['start', startRide], ['complete', completeRide]] as const) {
  rideRoutes.post(`/rides/:id/${step}`, requireLogin('driver'), async (req, res) => {
    const user = currentUser(res);
    res.json({ ride: rideFor(user, await move(user, rideId(req))) });
  });
}
