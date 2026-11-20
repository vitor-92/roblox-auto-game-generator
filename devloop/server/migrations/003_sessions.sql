-- Agent sessions: every model message and every tool result is stored as it
-- happens, so a redeploy or crash resumes the cycle where it stopped
-- (decision 13.5: state in Postgres, never only in memory).
CREATE TABLE agent_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  device_id uuid REFERENCES devices (id) ON DELETE SET NULL,
  task text NOT NULL,
  status text NOT NULL CHECK (status IN ('running', 'waiting_tool', 'waiting_approval', 'paused', 'done', 'failed', 'stopped')),
  run jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX agent_sessions_account ON agent_sessions (account_id, created_at DESC);
CREATE INDEX agent_sessions_open ON agent_sessions (status) WHERE status IN ('running', 'waiting_tool', 'waiting_approval');

CREATE TABLE agent_messages (
  session_id uuid NOT NULL REFERENCES agent_sessions (id) ON DELETE CASCADE,
  seq int NOT NULL,
  role text NOT NULL CHECK (role IN ('user', 'assistant')),
  content jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (session_id, seq)
);

CREATE TABLE agent_tool_results (
  session_id uuid NOT NULL REFERENCES agent_sessions (id) ON DELETE CASCADE,
  call_id text NOT NULL,
  tool text NOT NULL,
  result jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (session_id, call_id)
);
