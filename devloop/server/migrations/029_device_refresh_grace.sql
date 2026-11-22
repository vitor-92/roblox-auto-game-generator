-- The refresh token rotates on every use. If the answer with the new one is
-- lost (a dropped connection, the app closed mid-way), the app still holds
-- the previous one: it is accepted for a few minutes after the rotation, so
-- the creator is not signed out by a network hiccup.
ALTER TABLE devices ADD COLUMN prev_refresh_hash text;
ALTER TABLE devices ADD COLUMN refreshed_at timestamptz;
