-- One map per game and account (cost reduction, 2026-11-21): a line per
-- file written by the small model, so the agent does not open the project
-- to find its way. Files are keyed by path with their size, to know which
-- changed since the last session.
CREATE TABLE project_maps (
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  project_id text NOT NULL,
  files jsonb NOT NULL DEFAULT '{}',
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (account_id, project_id)
);
