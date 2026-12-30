// GET /me, PATCH /me, PUT /me/vehicle

import { Router } from 'express';
import { currentUser, requireLogin } from '../auth/guard.ts';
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
