-- The website (F4.7).
--
-- A browser signed in to the account area is a "web" device: it does not
-- count toward the 3 computers (it cannot run the agent's tools) and an
-- account keeps at most a few web sessions, the oldest signed out first.
ALTER TABLE devices ADD COLUMN kind text NOT NULL DEFAULT 'app' CHECK (kind IN ('app', 'web'));

-- The waiting list (V2): e-mail and language, nothing else.
CREATE TABLE waitlist (
  email text PRIMARY KEY,
  language text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
