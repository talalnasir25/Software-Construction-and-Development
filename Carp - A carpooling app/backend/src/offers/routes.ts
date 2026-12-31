// Drivers offer rides, riders look for offers nearby and take one.

import { Router, type Request } from 'express';
import { z } from 'zod';
import { currentUser, requireLogin } from '../auth/guard.ts';
import { AppError } from '../errors.ts';
import { planTrip } from '../rides/booking.ts';
import { rideFor } from '../rides/rides.ts';
import { addOffer, offerInput, offersBy, offersNear, takeInput, takeOffer, withdrawOffer } from './offers.ts';

const searchInput = z.object({
  pickupId: z.coerce.number('Please choose a pickup place.').int(),
  dropoffId: z.coerce.number('Please choose a drop-off place.').int(),
  passengers: z.coerce.number().int().min(1).default(1),
  pickupAt: z.iso.datetime({ offset: true }).transform((text) => new Date(text)).optional(),
});

function offerId(req: Request): number {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id < 1 || id > 2_147_483_647) throw new AppError(404, 'OFFER_NOT_FOUND', 'This offer does not exist.');
  return id;
}

export const offerRoutes = Router();

offerRoutes.get('/driver/offers', requireLogin('driver'), async (_req, res) => {
  res.json({ offers: await offersBy(currentUser(res)) });
});

offerRoutes.post('/driver/offers', requireLogin('driver'), async (req, res) => {
  res.status(201).json({ offer: await addOffer(currentUser(res), offerInput.parse(req.body)) });
});

offerRoutes.delete('/driver/offers/:id', requireLogin('driver'), async (req, res) => {
  await withdrawOffer(currentUser(res), offerId(req));
  res.json({ ok: true });
});

offerRoutes.get('/offers', requireLogin('rider'), async (req, res) => {
  const { passengers, pickupAt, ...places } = searchInput.parse(req.query);
  const { pickup, dropoff } = await planTrip(places);
  res.json({ offers: (await offersNear({ pickup, dropoff, passengers, pickupAt })).slice(0, 20) });
});

offerRoutes.post('/offers/:id/take', requireLogin('rider'), async (req, res) => {
  const user = currentUser(res);
  res.status(201).json({ ride: rideFor(user, await takeOffer(user, offerId(req), takeInput.parse(req.body), 'form')) });
});
