-- Rides that drivers offer: "tomorrow at 8 I drive from Soan Garden to COMSATS". A rider nearby can take
-- one, and that makes a normal ride with this driver. An offer is free as long as it is not withdrawn
-- and the driver has no other ride around that time, so nothing here changes when somebody takes it.
CREATE TABLE offers (
  id           integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  driver_id    integer NOT NULL REFERENCES users ON DELETE CASCADE,
  pickup_id    integer NOT NULL REFERENCES locations,
  dropoff_id   integer NOT NULL REFERENCES locations,
  pickup_at    timestamptz NOT NULL,
  withdrawn_at timestamptz,
  created_at   timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT offers_different_places CHECK (pickup_id <> dropoff_id)
);
CREATE INDEX offers_open ON offers (pickup_at) WHERE withdrawn_at IS NULL;
CREATE INDEX offers_by_driver ON offers (driver_id, pickup_at);

-- The offers that a chat answer shows: [{"id": 7, "pickupKm": 1.3, "dropoffKm": 0}]
ALTER TABLE ai_messages ADD COLUMN offers jsonb NOT NULL DEFAULT '[]';
