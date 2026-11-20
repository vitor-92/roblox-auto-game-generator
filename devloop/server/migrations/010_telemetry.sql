-- Telemetry (F3.1). A game's server sends daily aggregates (sums, maxes and
-- error counts) with a per-game token. No player identifiers (gap 7): only
-- counts. The token itself is never stored, only its SHA-256.
CREATE TABLE telemetry_projects (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  project_id text NOT NULL,
  name text NOT NULL,
  token_hash text NOT NULL UNIQUE,
  token_hint text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  revoked_at timestamptz,
  UNIQUE (account_id, project_id)
);

CREATE TABLE metric_days (
  telemetry_id uuid NOT NULL REFERENCES telemetry_projects (id) ON DELETE CASCADE,
  day date NOT NULL,
  sums jsonb NOT NULL DEFAULT '{}'::jsonb,
  maxes jsonb NOT NULL DEFAULT '{}'::jsonb,
  errors jsonb NOT NULL DEFAULT '{}'::jsonb,
  batches int NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (telemetry_id, day)
);
