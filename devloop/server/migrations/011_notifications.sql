-- Notices for the creator (F3.6), shown in the app's Notifications area:
-- an approval waiting, a version published, alerts about a game's numbers.
-- Nothing is sent outside PilotBlox (user's decision, 2026-11-20: no e-mail or
-- Discord for now). A dedupe key keeps an alert from repeating the same day.
CREATE TABLE notifications (
  id bigserial PRIMARY KEY,
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  kind text NOT NULL,
  title text NOT NULL,
  body text NOT NULL,
  dedupe_key text,
  read_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX notifications_dedupe ON notifications (account_id, dedupe_key) WHERE dedupe_key IS NOT NULL;
CREATE INDEX notifications_account ON notifications (account_id, created_at DESC);
