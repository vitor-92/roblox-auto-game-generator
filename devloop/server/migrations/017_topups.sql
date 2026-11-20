-- Credit top-ups (F4.5). A top-up starts pending when the creator asks for it
-- (a Paddle checkout) or when the automatic top-up fires (a one-time charge on
-- the subscription), and becomes credit only when Paddle's
-- `transaction.completed` webhook arrives. The amount credited is the one we
-- stored, never one read from the webhook.
CREATE TABLE wallet_topups (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('manual', 'auto')),
  amount_micros bigint NOT NULL CHECK (amount_micros > 0),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'paid', 'failed', 'reversed')),
  paddle_txn_id text UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now(),
  paid_at timestamptz
);

CREATE INDEX wallet_topups_account ON wallet_topups (account_id, created_at);
-- At most one automatic top-up waiting at a time per account (two charges at once cannot both fire one).
CREATE UNIQUE INDEX wallet_topups_one_auto ON wallet_topups (account_id) WHERE kind = 'auto' AND status = 'pending';

-- The creator's automatic top-up: off by default.
CREATE TABLE wallet_settings (
  account_id uuid PRIMARY KEY REFERENCES accounts (id) ON DELETE CASCADE,
  auto_enabled boolean NOT NULL DEFAULT false,
  auto_threshold_micros bigint NOT NULL,
  auto_amount_micros bigint NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- A chargeback blocks the account: no agent, no ideas, no top-ups, until support looks.
ALTER TABLE accounts ADD COLUMN billing_blocked_at timestamptz;
ALTER TABLE accounts ADD COLUMN billing_block_reason text;

-- Credit taken back after a refund or a chargeback.
ALTER TABLE wallet_entries DROP CONSTRAINT wallet_entries_kind_check;
ALTER TABLE wallet_entries ADD CONSTRAINT wallet_entries_kind_check CHECK (kind IN ('topup', 'bonus', 'charge', 'expire', 'reversal'));
