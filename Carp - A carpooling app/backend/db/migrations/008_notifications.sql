-- Where notifications go: the Firebase ID of the phone that a login belongs to.
ALTER TABLE sessions ADD COLUMN push_id text;

-- One phone gets the messages of one login only: the last person who logged in there.
CREATE UNIQUE INDEX sessions_one_per_phone ON sessions (push_id);
CREATE INDEX sessions_by_user ON sessions (user_id);
