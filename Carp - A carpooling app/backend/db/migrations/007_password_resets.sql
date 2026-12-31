-- Codes for people who forgot their password. Only the newest code of an account works, and only for a
-- short time. Older rows stay for a day, to count how many codes someone asked for.
CREATE TABLE password_resets (
  id         integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id    integer NOT NULL REFERENCES users ON DELETE CASCADE,
  code_hash  text NOT NULL,              -- never the code itself
  tries      integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL
);
CREATE INDEX password_resets_by_user ON password_resets (user_id, id);
