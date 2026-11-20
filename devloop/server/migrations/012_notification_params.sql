-- The values of a notice (game, numbers, version), so the app writes its
-- text in the creator's language (F3.6b). Title and body stay as an English
-- fallback.
ALTER TABLE notifications ADD COLUMN params jsonb NOT NULL DEFAULT '{}'::jsonb;
