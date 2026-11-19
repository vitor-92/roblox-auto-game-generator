-- Toy test: the whole fishing happens on the client. The server only stops the
-- default character from spawning, so nothing fights the scripted camera.

local Players = game:GetService("Players")

Players.CharacterAutoLoads = false
