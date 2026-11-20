-- Autonomous mode (F2.14): cycles in a row on one game, chosen by the agent,
-- within the creator's limits. Each run keeps its cycles (session, commit,
-- checks) so the app can show a daily summary with undo per cycle.
CREATE TABLE autonomy_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  device_id uuid REFERENCES devices (id) ON DELETE SET NULL,
  project_id text NOT NULL,
  project_name text NOT NULL,
  max_cycles int NOT NULL CHECK (max_cycles BETWEEN 1 AND 10),
  status text NOT NULL CHECK (status IN ('running', 'done', 'stopped')),
  stop_reason text,
  baseline_failures int,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX autonomy_runs_account ON autonomy_runs (account_id, created_at DESC);

CREATE TABLE autonomy_cycles (
  run_id uuid NOT NULL REFERENCES autonomy_runs (id) ON DELETE CASCADE,
  seq int NOT NULL,
  session_id uuid REFERENCES agent_sessions (id) ON DELETE SET NULL,
  outcome text,
  failures_after int,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (run_id, seq)
);
