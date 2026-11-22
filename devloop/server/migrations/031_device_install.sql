-- Signing in again reuses a device only on the same install of the app (an
-- id the app keeps in its own data folder, per OS user): cloned machines and
-- other users of one PC share the machine id but not this one. The session
-- number goes up on each reuse, so the older session's access tokens stop.
ALTER TABLE devices ADD COLUMN install_hash text;
ALTER TABLE devices ADD COLUMN session_epoch int NOT NULL DEFAULT 0;
