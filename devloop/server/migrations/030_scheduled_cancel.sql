-- A cancellation scheduled for the end of the paid period (Paddle's
-- scheduled_change): the plan stays until then, but it cannot be upgraded.
ALTER TABLE subscriptions ADD COLUMN cancel_scheduled boolean NOT NULL DEFAULT false;
