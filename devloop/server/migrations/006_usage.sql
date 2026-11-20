-- Usage limits and the usage ledger (F2.12).
--
-- usage_events: one row per model call (an agent turn) or per idea, with the
-- model, the tokens and the real cost in dollars. The phase 4 wallet charges
-- from these rows (cost plus margin), so they are never updated or deleted.
CREATE TABLE usage_events (
  id bigserial PRIMARY KEY,
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  session_id uuid REFERENCES agent_sessions (id) ON DELETE SET NULL,
  kind text NOT NULL CHECK (kind IN ('agent_turn', 'idea')),
  model text NOT NULL,
  input_tokens int NOT NULL DEFAULT 0,
  output_tokens int NOT NULL DEFAULT 0,
  cache_write_tokens int NOT NULL DEFAULT 0,
  cache_read_tokens int NOT NULL DEFAULT 0,
  cost_usd float8 NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX usage_events_account ON usage_events (account_id, created_at);

-- The creator's own caps, in dollars of real cost. Missing row = defaults.
CREATE TABLE account_limits (
  account_id uuid PRIMARY KEY REFERENCES accounts (id) ON DELETE CASCADE,
  session_usd float8 NOT NULL,
  daily_usd float8 NOT NULL,
  monthly_usd float8 NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- A session waiting for a free slot in the model queue.
ALTER TABLE agent_sessions DROP CONSTRAINT agent_sessions_status_check;
ALTER TABLE agent_sessions ADD CONSTRAINT agent_sessions_status_check
  CHECK (status IN ('queued', 'running', 'waiting_tool', 'waiting_approval', 'paused', 'done', 'failed', 'stopped'));
