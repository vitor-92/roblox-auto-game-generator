-- Attempts to copy the private instructions out (DESKTOP.md, gap 1). Only
-- the kind, where it happened and how many words matched; never the text.
CREATE TABLE guard_events (
  id bigserial PRIMARY KEY,
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  session_id uuid REFERENCES agent_sessions (id) ON DELETE SET NULL,
  kind text NOT NULL,
  place text NOT NULL,
  copied_words int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX guard_events_account ON guard_events (account_id, created_at DESC);
