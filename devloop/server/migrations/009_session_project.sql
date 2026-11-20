-- The game a session ran in (the app's project id, never its path), so the
-- app can show each game's own history.
ALTER TABLE agent_sessions ADD COLUMN project_id text;
CREATE INDEX agent_sessions_project ON agent_sessions (account_id, project_id, created_at DESC);
