-- Scheduled mode (F2.13): a nightly cycle and a weekly analysis per game.
-- The project is named by an id the app derives from its local path; the
-- path itself never reaches the server.
CREATE TABLE schedules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  device_id uuid NOT NULL REFERENCES devices (id) ON DELETE CASCADE,
  project_id text NOT NULL,
  project_name text NOT NULL,
  kind text NOT NULL CHECK (kind IN ('cycle', 'analysis')),
  weekday int CHECK (weekday BETWEEN 0 AND 6),
  hour int NOT NULL CHECK (hour BETWEEN 0 AND 23),
  minute int NOT NULL CHECK (minute BETWEEN 0 AND 59),
  timezone text NOT NULL,
  enabled boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (account_id, project_id, kind)
);

-- Each time a schedule came due: started (with its session), missed (the
-- computer was off or the app closed) or refused (a limit, busy...).
CREATE TABLE schedule_runs (
  id bigserial PRIMARY KEY,
  schedule_id uuid NOT NULL REFERENCES schedules (id) ON DELETE CASCADE,
  status text NOT NULL CHECK (status IN ('started', 'missed', 'refused')),
  code text,
  session_id uuid REFERENCES agent_sessions (id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX schedule_runs_schedule ON schedule_runs (schedule_id, created_at DESC);
