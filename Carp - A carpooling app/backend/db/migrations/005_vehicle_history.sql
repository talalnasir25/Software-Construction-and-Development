-- A driver who changes the vehicle keeps the old one here, so that old rides still show the car they were driven with.
ALTER TABLE vehicles ADD COLUMN is_current boolean NOT NULL DEFAULT true;

ALTER TABLE vehicles DROP CONSTRAINT vehicles_driver_id_key;
ALTER TABLE vehicles DROP CONSTRAINT vehicles_plate_unique;
CREATE UNIQUE INDEX vehicles_one_current ON vehicles (driver_id) WHERE is_current;
CREATE UNIQUE INDEX vehicles_plate_unique ON vehicles (plate) WHERE is_current;
CREATE INDEX vehicles_by_driver ON vehicles (driver_id);
