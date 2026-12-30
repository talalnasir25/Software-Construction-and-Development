CREATE TABLE users (
  id            integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  full_name     text NOT NULL,
  email         text NOT NULL CONSTRAINT users_email_unique UNIQUE CHECK (email = lower(email)),
  phone         text NOT NULL,
  password_hash text NOT NULL,   -- never the password itself
  role          text NOT NULL CHECK (role IN ('rider', 'driver', 'admin')),
  is_active     boolean NOT NULL DEFAULT true,
  created_at    timestamptz NOT NULL DEFAULT now()
);

-- One row per login. The phone keeps the token, we only keep its fingerprint (hash).
CREATE TABLE sessions (
  id         integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id    integer NOT NULL REFERENCES users ON DELETE CASCADE,
  token_hash text NOT NULL UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL
);

CREATE TABLE driver_profiles (
  user_id   integer PRIMARY KEY REFERENCES users ON DELETE CASCADE,
  is_online boolean NOT NULL DEFAULT false
);

CREATE TABLE vehicles (
  id        integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  driver_id integer NOT NULL UNIQUE REFERENCES users ON DELETE CASCADE,
  type      text NOT NULL CHECK (type IN ('car', 'bike')),
  model     text NOT NULL,
  color     text NOT NULL,
  plate     text NOT NULL CONSTRAINT vehicles_plate_unique UNIQUE,
  seats     integer NOT NULL CHECK (seats >= 1)   -- passengers, without the driver
);
