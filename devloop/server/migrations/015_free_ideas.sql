-- The free plan's ideas (F4.3, gap 3): 2 per account in total, and 2 per
-- computer across every free account on it. The app sends a hash of the
-- machine's own id at sign-in; the id itself never leaves the computer.
ALTER TABLE devices ADD COLUMN machine_hash text;
ALTER TABLE ideas ADD COLUMN machine_hash text;
ALTER TABLE ideas ADD COLUMN free boolean NOT NULL DEFAULT false;
CREATE INDEX ideas_free_machine ON ideas (machine_hash) WHERE free;
