-- A revised idea points to the one it improved and keeps a short note of
-- what changed in the game, so the creator sees the before and the after.
ALTER TABLE ideas ADD COLUMN revision_of uuid REFERENCES ideas (id) ON DELETE SET NULL;
ALTER TABLE ideas ADD COLUMN changes text;
