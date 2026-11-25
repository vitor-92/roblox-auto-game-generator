-- Two games at once on one computer: an app that routes each tool call to the
-- game the call names says so when it starts a session. Only those sessions
-- get the game in their calls (older apps refuse unknown fields) and only they
-- may run next to another game's session on the same computer.
ALTER TABLE agent_sessions ADD COLUMN parallel boolean NOT NULL DEFAULT false;
