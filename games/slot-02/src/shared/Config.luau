--!strict
-- Daily Tower configuration shared by server and client.

return {
	gameKey = "dailytower",
	dataStore = "dailytower_v1",

	-- Saved player profile. New fields are added to existing players on load.
	template = {
		coins = 0,
		towersCompleted = 0,
		bestTime = {} :: { [string]: number }, -- day number (string) -> best ms
	},
}
