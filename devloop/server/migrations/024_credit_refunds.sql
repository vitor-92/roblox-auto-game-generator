-- Unused credit can be refunded (DESKTOP.md section 12, gap 15): the creator
-- asks in the app within 14 days of a top-up; the credit left of it leaves
-- the balance at once and Paddle refunds that amount. Credit already used is
-- not refundable, which the creator accepts on every top-up (consent_at).
ALTER TABLE wallet_topups ADD COLUMN consent_at timestamptz;
ALTER TABLE wallet_settings ADD COLUMN consent_at timestamptz;

CREATE TABLE credit_refunds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  topup_id uuid NOT NULL REFERENCES wallet_topups (id) ON DELETE CASCADE,
  amount_micros bigint NOT NULL CHECK (amount_micros > 0),
  -- Paddle's adjustment, once its API answered (or its webhook arrived first).
  adjustment_id text UNIQUE,
  -- requested: credit taken, refund sent or being sent; approved: Paddle refunded;
  -- rejected or failed: the credit went back to the balance.
  status text NOT NULL DEFAULT 'requested' CHECK (status IN ('requested', 'approved', 'rejected', 'failed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  decided_at timestamptz
);

-- Credit put back into its top-up after a refund that did not go through.
ALTER TABLE wallet_entries DROP CONSTRAINT wallet_entries_kind_check;
ALTER TABLE wallet_entries ADD CONSTRAINT wallet_entries_kind_check CHECK (kind IN ('topup', 'bonus', 'charge', 'expire', 'reversal', 'restored'));

-- One refund at a time per top-up (a rejected or failed one can be asked again).
CREATE UNIQUE INDEX credit_refunds_one_per_topup ON credit_refunds (topup_id) WHERE status IN ('requested', 'approved');
