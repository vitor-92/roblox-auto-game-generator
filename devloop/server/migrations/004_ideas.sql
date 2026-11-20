-- Game ideas generated and scored for a creator. Only the concept, the
-- total, the verdict and one sentence per criterion are kept; the criteria
-- definitions live in server/knowledge and never in this table.
CREATE TABLE ideas (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  idea jsonb NOT NULL,
  criteria jsonb NOT NULL,
  total int NOT NULL,
  verdict text NOT NULL,
  cost_usd float8 NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX ideas_account ON ideas (account_id, created_at DESC);
