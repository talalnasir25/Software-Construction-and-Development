// Places in the database.

import { query } from '../db.ts';
import { byName, type SearchablePlace } from './search.ts';

export interface PlaceWithPosition extends SearchablePlace {
  latitude: number;
  longitude: number;
}

const selectPlaces = `
  SELECT l.id, l.name, l.area, l.city, l.latitude, l.longitude,
         coalesce(array_agg(a.alias) FILTER (WHERE a.alias IS NOT NULL), '{}') AS aliases
  FROM locations l
  LEFT JOIN location_aliases a ON a.location_id = l.id`;

export async function allPlaces(): Promise<PlaceWithPosition[]> {
  return (await query<PlaceWithPosition>(`${selectPlaces} GROUP BY l.id`)).sort(byName);
}

export async function findPlace(id: number): Promise<PlaceWithPosition | null> {
  const [place] = await query<PlaceWithPosition>(`${selectPlaces} WHERE l.id = $1 GROUP BY l.id`, [id]);
  return place ?? null;
}
