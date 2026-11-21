-- Game page images made with the image model (U5): one usage row per image,
-- charged from the credits like the agent and the ideas.
ALTER TABLE usage_events DROP CONSTRAINT usage_events_kind_check;
ALTER TABLE usage_events ADD CONSTRAINT usage_events_kind_check CHECK (kind IN ('agent_turn', 'idea', 'image'));
