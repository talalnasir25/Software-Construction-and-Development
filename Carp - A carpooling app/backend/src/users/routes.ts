// GET /me, PATCH /me, PUT /me/vehicle, PUT /me/phone

import { Router } from 'express';
import { z } from 'zod';
import { currentUser, requireLogin, tokenOf } from '../auth/guard.ts';
import { savePushId } from '../auth/sessions.ts';
import { findUser, profileInput, updateProfile, updateVehicle, vehicleInput } from './users.ts';

export const userRoutes = Router();

userRoutes.get('/me', requireLogin(), (_req, res) => {
  res.json({ user: currentUser(res) });
});

userRoutes.patch('/me', requireLogin(), async (req, res) => {
  const { id } = currentUser(res);
  await updateProfile(id, profileInput.parse(req.body));
  res.json({ user: await findUser(id) });
});

userRoutes.put('/me/vehicle', requireLogin('driver'), async (req, res) => {
  const { id } = currentUser(res);
  await updateVehicle(id, vehicleInput.parse(req.body));
  res.json({ user: await findUser(id) });
});

const phoneInput = z.object({ pushId: z.string().regex(/^[\w:-]{8,300}$/, 'This is not a Firebase ID.').nullable() });

/** The app tells where notifications for this login should go. Null switches them off. */
userRoutes.put('/me/phone', requireLogin(), async (req, res) => {
  await savePushId(tokenOf(req)!, phoneInput.parse(req.body).pushId);
  res.json({ ok: true });
});
