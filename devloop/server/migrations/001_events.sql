-- Server events: deploys, security signals (prompt extraction attempts,
-- refused requests) and other things worth auditing. No file contents and
-- no player data go here.
CREATE TABLE server_events (
  id bigserial PRIMARY KEY,
  at timestamptz NOT NULL DEFAULT now(),
  kind text NOT NULL,
  detail jsonb NOT NULL DEFAULT '{}'::jsonb
);

CREATE INDEX server_events_kind_at ON server_events (kind, at DESC);
