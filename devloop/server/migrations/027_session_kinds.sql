-- What each agent session is for (a work cycle, a first build, the launch
-- files, an analysis, a fix): the kind picks the instructions on the server,
-- so the app sends only the kind and the creator's words.
ALTER TABLE agent_sessions ADD COLUMN kind text NOT NULL DEFAULT 'cycle';
