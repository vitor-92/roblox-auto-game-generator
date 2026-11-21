-- Where sign-ups come from (U4): the landing page's ref and utm tags.
--
-- The waiting list and a new account keep the origin they came with (an
-- account made by an e-mail already on the waiting list takes its origin).
-- Visits are counted per day and origin only: nothing about the visitor.
ALTER TABLE waitlist ADD COLUMN source text, ADD COLUMN utm jsonb;
ALTER TABLE accounts ADD COLUMN source text, ADD COLUMN utm jsonb;

CREATE TABLE site_visits (
  day date NOT NULL,
  source text NOT NULL,
  visits integer NOT NULL DEFAULT 0,
  PRIMARY KEY (day, source)
);
