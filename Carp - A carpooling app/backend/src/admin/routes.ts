// GET /admin/summary, /admin/rides, /admin/users
// The admin can look at everything, but can't change anything.

import { Router } from 'express';
import { z } from 'zod';
import { requireLogin } from '../auth/guard.ts';
import { query } from '../db.ts';
import { rideStatuses, selectRide, type Ride } from '../rides/rides.ts';
import { selectUser, type User } from '../users/users.ts';

const limit = z.coerce.number().int().min(1).max(5000).default(50);
const rideList = z.object({ status: z.enum(rideStatuses).optional(), limit });
const userList = z.object({ role: z.enum(['rider', 'driver']).optional(), limit });

export const adminRoutes = Router();

adminRoutes.use('/admin', requireLogin('admin'));

adminRoutes.get('/admin/summary', async (_req, res) => {
  const perStatus = rideStatuses.map((status) => `'${status}', count(*) FILTER (WHERE status = '${status}')`).join(', ');
  const [summary] = await query(`
    SELECT
      (SELECT json_build_object(
         'riders', count(*) FILTER (WHERE role = 'rider'),
         'drivers', count(*) FILTER (WHERE role = 'driver'),
         'driversOnline', (SELECT count(*) FROM driver_profiles WHERE is_online)
       ) FROM users WHERE is_active) AS users,
      (SELECT json_build_object('total', count(*), 'byChat', count(*) FILTER (WHERE booked_by = 'ai'), ${perStatus}) FROM rides) AS rides,
      (SELECT json_build_object(
         'fares', coalesce(sum(final_fare), 0),
         'commission', coalesce(sum(commission), 0)
       ) FROM rides WHERE status = 'completed') AS money`);
  res.json(summary);
});

/** Newest first. The app asks for more by raising the limit. */
adminRoutes.get('/admin/rides', async (req, res) => {
  const { status, limit } = rideList.parse(req.query);
  const filter = 'WHERE ($1::text IS NULL OR r.status = $1)';
  const [count] = await query<{ total: number }>(`SELECT count(*) AS total FROM rides r ${filter}`, [status]);
  const rides = await query<Ride>(`${selectRide} ${filter} ORDER BY r.id DESC LIMIT $2`, [status, limit]);
  res.json({ total: count!.total, rides });
});

adminRoutes.get('/admin/users', async (req, res) => {
  const { role, limit } = userList.parse(req.query);
  const filter = `WHERE u.is_active AND u.role <> 'admin' AND ($1::text IS NULL OR u.role = $1)`;
  const [count] = await query<{ total: number }>(`SELECT count(*) AS total FROM users u ${filter}`, [role]);
  const users = await query<User & { rideCount: number }>(
    `SELECT found.*, (SELECT count(*) FROM rides r WHERE found.id IN (r.rider_id, r.driver_id)) AS "rideCount"
     FROM (${selectUser} ${filter} ORDER BY u.id DESC LIMIT $2) found ORDER BY found.id DESC`,
    [role, limit],
  );
  res.json({ total: count!.total, users });
});
