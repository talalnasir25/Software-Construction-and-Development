-- The chat with the AI booking agent. "Start over" in the app begins a new conversation.
CREATE TABLE ai_conversations (
  id         integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  rider_id   integer NOT NULL REFERENCES users ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ai_conversations_by_rider ON ai_conversations (rider_id, id);

CREATE TABLE ai_messages (
  id              integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  conversation_id integer NOT NULL REFERENCES ai_conversations ON DELETE CASCADE,
  sender          text NOT NULL CHECK (sender IN ('rider', 'assistant')),
  text            text NOT NULL,
  choices         text[] NOT NULL DEFAULT '{}',   -- quick answers, shown as buttons
  ride_id         integer REFERENCES rides,       -- the ride that this answer booked or cancelled
  request_key     text,                           -- from the app: a message that is sent twice counts once
  answers         integer REFERENCES ai_messages ON DELETE CASCADE,  -- the rider's message that this answers
  created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX ai_messages_request_key ON ai_messages (conversation_id, request_key);
CREATE UNIQUE INDEX ai_messages_one_answer ON ai_messages (answers);

-- Everything the AI did, so a strange answer can be explained later.
CREATE TABLE ai_tool_calls (
  id           integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  message_id   integer NOT NULL REFERENCES ai_messages ON DELETE CASCADE,
  tool         text NOT NULL,
  input        jsonb,
  result       jsonb NOT NULL,
  succeeded    boolean NOT NULL,
  milliseconds integer NOT NULL,
  model        text NOT NULL,
  created_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ai_tool_calls_by_message ON ai_tool_calls (message_id);
