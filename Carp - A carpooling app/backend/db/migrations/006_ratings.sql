-- After a ride, the rider rates the driver and the driver rates the rider. Everyone rates a ride once,
-- and may change that rating later.
CREATE TABLE ratings (
  ride_id    integer NOT NULL REFERENCES rides ON DELETE CASCADE,
  rated_by   integer NOT NULL REFERENCES users ON DELETE CASCADE,
  rated_user integer NOT NULL REFERENCES users ON DELETE CASCADE,
  stars      integer NOT NULL CHECK (stars BETWEEN 1 AND 5),
  comment    text,                                   -- only the admin can read it
  created_at timestamptz NOT NULL DEFAULT now(),

  PRIMARY KEY (ride_id, rated_by),
  CONSTRAINT ratings_not_yourself CHECK (rated_by <> rated_user)
);
CREATE INDEX ratings_by_rated_user ON ratings (rated_user);

-- What other people see: 4.8 stars from 23 rides.
CREATE VIEW user_ratings AS
  SELECT rated_user AS user_id, round(avg(stars), 1) AS average, count(*) AS count
  FROM ratings GROUP BY rated_user;
