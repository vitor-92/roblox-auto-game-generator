-- Runs every spec with Lune: `lune run tests/run`
-- Add new spec modules to SPECS.

local process = require("@lune/process")

local SPECS = {
	PlayerDataCore = require("./PlayerDataCore.spec"),
	MonetizationCatalog = require("./MonetizationCatalog.spec"),
	FlagsCore = require("./FlagsCore.spec"),
	MetricsCore = require("./MetricsCore.spec"),
	UIKitLayout = require("./UIKitLayout.spec"),
	DailyRewardCore = require("./DailyRewardCore.spec"),
	LeaderboardCore = require("./LeaderboardCore.spec"),
	Rng = require("./Rng.spec"),
	DailyTowerGenerator = require("./DailyTowerGenerator.spec"),
	DailyTowerLayouts = require("./DailyTowerLayouts.spec"),
	DailyTowerPath = require("./DailyTowerPath.spec"),
	DailyTowerRace = require("./DailyTowerRace.spec"),
	DailyTowerRewards = require("./DailyTowerRewards.spec"),
	DailyTowerMotion = require("./DailyTowerMotion.spec"),
	DailyTowerCosmetics = require("./DailyTowerCosmetics.spec"),
	StarGarden = require("./StarGarden.spec"),
	StarGardenEconomy = require("./StarGardenEconomy.spec"),
	StarGardenBuild = require("./StarGardenBuild.spec"),
	StarGardenCraft = require("./StarGardenCraft.spec"),
	BaitBuddy = require("./BaitBuddy.spec"),
	Text = require("./Text.spec"),
}

local passed, failed = 0, 0

for suite, spec in SPECS do
	spec(function(name: string, body: () -> ())
		local ok, err = pcall(body)
		if ok then
			passed += 1
		else
			failed += 1
			print(`FAIL {suite}: {name}\n  {err}`)
		end
	end)
end

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
