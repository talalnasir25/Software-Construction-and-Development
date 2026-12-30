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

export async function loadPlaces(): Promise<number> {
  const file = join(backendDir, 'db', 'seed', 'locations.json');
  const places = placeList.parse(JSON.parse(readFileSync(file, 'utf8')));

  await inTransaction(async (db) => {
    await db.query('DELETE FROM location_aliases');
    for (const place of places) {
      const { rows } = await db.query(
        `INSERT INTO locations (name, area, city, latitude, longitude) VALUES ($1, $2, $3, $4, $5)
         ON CONFLICT (name) DO UPDATE SET area = $2, city = $3, latitude = $4, longitude = $5
         RETURNING id`,
        [place.name, place.area, place.city, place.latitude, place.longitude],
      );
      for (const alias of place.aliases) {
        await db.query('INSERT INTO location_aliases (location_id, alias) VALUES ($1, $2)', [rows[0].id, alias]);
      }
    }
  });
  return places.length;
}
