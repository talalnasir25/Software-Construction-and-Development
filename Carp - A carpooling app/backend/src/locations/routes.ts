// GET /locations            all places
// GET /locations?search=g11 the best matches

import { Router } from 'express';
import { z } from 'zod';
import { requireLogin } from '../auth/guard.ts';
import { allPlaces } from './places.ts';
import { searchPlaces } from './search.ts';

const mostResults = 30; // enough for Askari 1 to 14, or a sector with all its parts

const searchInput = z.object({ search: z.string().max(80, 'Please search with fewer letters.').default('') });

export const locationRoutes = Router();

locationRoutes.get('/locations', requireLogin(), async (req, res) => {
  const { search } = searchInput.parse(req.query);
  const places = await allPlaces();
  const found = search.trim()
    ? searchPlaces(search, places, mostResults).map((match) => match.place)
    : places.map(({ id, name, area, city }) => ({ id, name, area, city }));
  res.json({ places: found });
});
