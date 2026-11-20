-- Refund adjustments already applied to credit (F5.11): Paddle can send the
-- same adjustment as created and as updated, both approved.
CREATE TABLE paddle_adjustments (
  adjustment_id text PRIMARY KEY,
  applied_at timestamptz NOT NULL DEFAULT now()
);
