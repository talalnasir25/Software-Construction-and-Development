// Copies the list of places from db/seed/locations.json into the database.
// Runs at every start, so a new place only needs a new line in that file.

import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { z } from 'zod';
import { backendDir } from '../config.ts';
import { inTransaction } from '../db.ts';

const placeList = z.array(
  z.object({
    name: z.string().min(2),
    area: z.string(),
    city: z.string(),
    latitude: z.number(),
    longitude: z.number(),
    aliases: z.array(z.string()),
  }),
);
export type ListedPlace = z.infer<typeof placeList>[number];

export const listedPlaces = (): ListedPlace[] =>
  placeList.parse(JSON.parse(readFileSync(join(backendDir, 'db', 'seed', 'locations.json'), 'utf8')));

export async function loadPlaces(places = listedPlaces()): Promise<number> {
  await inTransaction(async (db) => {
    await db.query('DELETE FROM location_aliases');
    // A place that left the list also leaves the app. Only rides that go there keep it.
    await db.query(
      `DELETE FROM locations l
       WHERE l.name <> ALL ($1) AND NOT EXISTS (SELECT 1 FROM rides r WHERE l.id IN (r.pickup_id, r.dropoff_id))`,
      [places.map((place) => place.name)],
    );
    // One statement for the whole list, that is much faster than one for each place.
    const list = JSON.stringify(places);
    await db.query(
      `INSERT INTO locations (name, area, city, latitude, longitude)
       SELECT name, area, city, latitude, longitude
       FROM jsonb_to_recordset($1) AS p (name text, area text, city text, latitude float8, longitude float8)
       ON CONFLICT (name) DO UPDATE
       SET area = excluded.area, city = excluded.city, latitude = excluded.latitude, longitude = excluded.longitude`,
      [list],
    );
    await db.query(
      `INSERT INTO location_aliases (location_id, alias)
       SELECT l.id, alias
       FROM jsonb_to_recordset($1) AS p (name text, aliases jsonb)
       JOIN locations l ON l.name = p.name, jsonb_array_elements_text(p.aliases) AS alias`,
      [list],
    );
  });
  return places.length;
}
