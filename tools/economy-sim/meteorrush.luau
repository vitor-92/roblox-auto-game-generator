-- Prints Meteor Rush's simulated progression with the current Config.
-- Usage: lune run tools/economy-sim/meteorrush

local Config = require("../../games/slot-01/src/shared/Config")
local EconomySim = require("../../games/slot-01/src/shared/EconomySim")
local MeteorRules = require("../../games/slot-01/src/shared/MeteorRules")

local result = EconomySim.run(Config, MeteorRules)

print(string.format("First upgrade:      %.0f s", result.firstUpgradeSeconds))
print(
	string.format(
		"First rebirth:      %.1f min (pickaxe %d)",
		result.rebirthMinutes,
		Config.rebirth.minPickaxe
	)
)
print(string.format("Meteors mined:      %d", result.meteors))
for level = 2, #result.pickaxeMinutes do
	local minutes = result.pickaxeMinutes[level]
	if minutes then
		print(string.format("Pickaxe %2d at       %.1f min", level, minutes))
	end
end
for zone = 2, #Config.zones do
	local minutes = result.zoneMinutes[zone]
	print(
		if minutes
			then string.format("Zone %d unlocks at  %.1f min", zone, minutes)
			else `Zone {zone} not reached`
	)
end
