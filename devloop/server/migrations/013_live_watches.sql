-- Post-publish watch (F3.7, gap 6): after a live publish, the new version's
-- errors and session length are compared with the version before it for a
-- few hours; if it is clearly worse, the app is asked to put the previous
-- build back live (with the creator's approval on screen).
CREATE TABLE live_watches (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  device_id uuid REFERENCES devices (id) ON DELETE SET NULL,
  project_id text NOT NULL,
  version int NOT NULL,
  previous_version int,
  status text NOT NULL CHECK (status IN ('watching', 'ok', 'worse', 'rolled_back', 'rollback_failed')),
  reason text,
  started_at timestamptz NOT NULL DEFAULT now(),
  until_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX live_watches_open ON live_watches (status) WHERE status = 'watching';
