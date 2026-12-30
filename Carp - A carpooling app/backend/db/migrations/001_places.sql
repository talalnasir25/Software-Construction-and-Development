-- Places that can be a pickup or a drop-off.
CREATE TABLE locations (
  id        integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name      text NOT NULL UNIQUE,
  area      text NOT NULL,
  city      text NOT NULL,
  latitude  double precision NOT NULL,
  longitude double precision NOT NULL
);

-- Other names people use for a place, for example "comsats" or "karachi company".
CREATE TABLE location_aliases (
  alias       text PRIMARY KEY,
  location_id integer NOT NULL REFERENCES locations ON DELETE CASCADE
);
