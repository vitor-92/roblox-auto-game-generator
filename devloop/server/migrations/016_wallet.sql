-- AI credit wallet (F4.4). Amounts are integer micro-dollars (1 = US$ 0.000001)
-- so sums never drift. Credit comes in lots (a top-up or a bonus), each valid
-- 12 months; charges use the lots that expire first. `wallets` holds the
-- current balance, changed only inside a transaction that locks its row, and
-- can never go below zero. `wallet_entries` is the ledger: one row per credit,
-- charge or expiry, never updated or deleted.
CREATE TABLE wallets (
  account_id uuid PRIMARY KEY REFERENCES accounts (id) ON DELETE CASCADE,
  balance_micros bigint NOT NULL DEFAULT 0 CHECK (balance_micros >= 0),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE wallet_lots (
  id bigserial PRIMARY KEY,
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  source text NOT NULL CHECK (source IN ('topup', 'bonus')),
  amount_micros bigint NOT NULL CHECK (amount_micros > 0),
  remaining_micros bigint NOT NULL CHECK (remaining_micros >= 0 AND remaining_micros <= amount_micros),
  -- What created it (a Paddle transaction, "welcome:<account>"): a repeat is ignored.
  ref text NOT NULL UNIQUE,
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX wallet_lots_open ON wallet_lots (account_id, expires_at) WHERE remaining_micros > 0;

CREATE TABLE wallet_entries (
  id bigserial PRIMARY KEY,
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('topup', 'bonus', 'charge', 'expire')),
  -- Signed: credit positive, charge and expiry negative.
  amount_micros bigint NOT NULL,
  balance_after_micros bigint NOT NULL CHECK (balance_after_micros >= 0),
  -- Charges: the real cost of the tokens, and what the balance could not cover.
  cost_micros bigint,
  unpaid_micros bigint NOT NULL DEFAULT 0,
  session_id uuid REFERENCES agent_sessions (id) ON DELETE SET NULL,
  usage_kind text,
  lot_id bigint REFERENCES wallet_lots (id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX wallet_entries_account ON wallet_entries (account_id, created_at);
CREATE INDEX wallet_entries_session ON wallet_entries (session_id) WHERE session_id IS NOT NULL;
