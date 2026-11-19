-- Toy test: the whole run happens on the client. The server only stops the
-- default character from spawning, so nothing fights the scripted runner.

local Players = game:GetService("Players")

Players.CharacterAutoLoads = false
