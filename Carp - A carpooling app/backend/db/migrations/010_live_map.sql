-- Where a driver is right now. One line per driver, overwritten all the time, so there is no history.
-- src/rides/live-map.ts decides who may see it, and old lines are deleted every minute.
CREATE TABLE driver_positions (
  driver_id integer PRIMARY KEY REFERENCES users ON DELETE CASCADE,
  latitude  double precision NOT NULL CHECK (latitude BETWEEN -90 AND 90),
  longitude double precision NOT NULL CHECK (longitude BETWEEN -180 AND 180),
  saved_at  timestamptz NOT NULL DEFAULT now()
);
