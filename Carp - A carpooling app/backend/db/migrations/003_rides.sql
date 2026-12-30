CREATE TABLE rides (
  id             integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  rider_id       integer NOT NULL REFERENCES users,
  driver_id      integer REFERENCES users,
  vehicle_id     integer REFERENCES vehicles,
  pickup_id      integer NOT NULL REFERENCES locations,
  dropoff_id     integer NOT NULL REFERENCES locations,
  pickup_at      timestamptz NOT NULL,
  passengers     integer NOT NULL CHECK (passengers >= 1),
  vehicle_type   text NOT NULL CHECK (vehicle_type IN ('car', 'bike')),
  distance_km    numeric(5, 1) NOT NULL CHECK (distance_km > 0),
  estimated_fare integer NOT NULL CHECK (estimated_fare >= 0),   -- whole rupees
  final_fare     integer CHECK (final_fare >= 0),                -- set when the ride is completed
  commission     integer CHECK (commission >= 0),                -- Carp's part of the final fare
  cancel_fee     integer NOT NULL DEFAULT 0 CHECK (cancel_fee >= 0),
  status         text NOT NULL DEFAULT 'requested'
                 CHECK (status IN ('requested', 'accepted', 'started', 'completed', 'cancelled')),
  booked_by      text NOT NULL CHECK (booked_by IN ('form', 'ai')),
  request_key    text NOT NULL,
  cancel_reason  text,
  created_at     timestamptz NOT NULL DEFAULT now(),
  updated_at     timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT rides_different_places CHECK (pickup_id <> dropoff_id),
  CONSTRAINT rides_need_driver CHECK (status IN ('requested', 'cancelled') OR driver_id IS NOT NULL),
  CONSTRAINT rides_final_fare CHECK ((status = 'completed') = (final_fare IS NOT NULL))
);

-- One tap on "Book" or one chat message makes one ride at most, even if it is sent twice.
CREATE UNIQUE INDEX rides_request_key ON rides (rider_id, request_key);

-- The same rider can't have two active rides with the same places and time.
CREATE UNIQUE INDEX rides_no_duplicates ON rides (rider_id, pickup_id, dropoff_id, pickup_at)
  WHERE status IN ('requested', 'accepted', 'started');

-- A driver can only drive one ride at a time.
CREATE UNIQUE INDEX rides_one_started ON rides (driver_id) WHERE status = 'started';

CREATE INDEX rides_by_driver ON rides (driver_id, pickup_at);
CREATE INDEX rides_open ON rides (pickup_at) WHERE status = 'requested';

-- Every change of status, so we can always see what happened and when.
CREATE TABLE ride_events (
  id          integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  ride_id     integer NOT NULL REFERENCES rides ON DELETE CASCADE,
  from_status text,
  to_status   text NOT NULL,
  changed_by  integer REFERENCES users,   -- empty: the backend itself, for example an expired request
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ride_events_by_ride ON ride_events (ride_id);
