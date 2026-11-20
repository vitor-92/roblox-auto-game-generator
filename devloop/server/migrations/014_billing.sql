-- Subscriptions through Paddle (F4.1). Paddle is the merchant of record; we
-- keep the state its webhooks tell us. Each webhook is stored by its id so a
-- repeat is ignored, and an event older than the last one applied to a
-- subscription does not undo a newer state.
CREATE TABLE paddle_events (
  event_id text PRIMARY KEY,
  event_type text NOT NULL,
  occurred_at timestamptz NOT NULL,
  processed_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE subscriptions (
  account_id uuid PRIMARY KEY REFERENCES accounts (id) ON DELETE CASCADE,
  paddle_subscription_id text NOT NULL UNIQUE,
  paddle_customer_id text,
  plan text NOT NULL CHECK (plan IN ('creator', 'pro', 'studio')),
  status text NOT NULL CHECK (status IN ('active', 'trialing', 'past_due', 'paused', 'canceled')),
  past_due_since timestamptz,
  current_period_end timestamptz,
  last_event_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);
