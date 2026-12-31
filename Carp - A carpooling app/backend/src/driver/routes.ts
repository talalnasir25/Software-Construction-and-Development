// PUT /driver/online, GET /driver/requests

import { Router } from 'express';
import { z } from 'zod';
import { currentUser, requireLogin } from '../auth/guard.ts';
import { rules } from '../config.ts';
import { query } from '../db.ts';
import { gaveBack, selectRide, type Ride } from '../rides/rides.ts';
import { findUser } from '../users/users.ts';

const onlineInput = z.object({ online: z.boolean('Please choose online or offline.') });

export const driverRoutes = Router();

driverRoutes.put('/driver/online', requireLogin('driver'), async (req, res) => {
  const { id } = currentUser(res);
  const { online } = onlineInput.parse(req.body);
  await query('UPDATE driver_profiles SET is_online = $2 WHERE user_id = $1', [id, online]);
  res.json({ user: await findUser(id) });
});

/** Open requests that this driver could really take: right vehicle, enough seats, no other ride at that time, not cancelled before. */
driverRoutes.get('/driver/requests', requireLogin('driver'), async (_req, res) => {
  const user = currentUser(res);
  if (!user.isOnline || !user.vehicle) {
    res.json({ online: false, requests: [] });
    return;
  }
  const requests = await query<Ride>(
    `${selectRide}
     WHERE r.status = 'requested' AND r.vehicle_type = $1 AND r.passengers <= $2
       AND r.pickup_at > now() - make_interval(mins => $4)
       AND NOT EXISTS (
         SELECT 1 FROM rides mine WHERE mine.driver_id = $3 AND mine.status IN ('accepted', 'started')
         AND mine.pickup_at > r.pickup_at - make_interval(mins => $5) AND mine.pickup_at < r.pickup_at + make_interval(mins => $5)
       )
       AND NOT ${gaveBack('$3', 'r.id')}
     ORDER BY r.pickup_at, r.id LIMIT 50`,
    [user.vehicle.type, user.vehicle.seats, user.id, rules.booking.cancelUnacceptedAfterMinutes, rules.drivers.minMinutesBetweenRides],
  );
  // Before accepting, a driver only sees the rider's first name.
  const visible = requests.map((ride) => ({
    ...ride,
    commission: null,
    rider: { ...ride.rider, name: ride.rider.name.split(' ')[0], phone: null },
  }));
  res.json({ online: true, requests: visible });
});
