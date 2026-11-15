local Config = require("../games/slot-01/src/shared/Config")
local EconomySim = require("../games/slot-01/src/shared/EconomySim")
local MeteorRules = require("../games/slot-01/src/shared/MeteorRules")

-- Guards the plan's balance targets (games/slot-01/PLAN.md) against
-- config changes. If one fails, rerun `lune run tools/economy-sim/meteorrush`.
return function(test: (name: string, body: () -> ()) -> ())
	local result = EconomySim.run(Config, MeteorRules)

	test("first upgrade within a minute", function()
		assert(result.firstUpgradeSeconds <= 60, `first upgrade at {result.firstUpgradeSeconds} s`)
	end)

	test("first rebirth between 45 and 60 minutes", function()
		local minutes = result.rebirthMinutes
		assert(minutes >= 45 and minutes <= 60, `first rebirth at {minutes} min`)
	end)

	test("zones open in order and spread over the run", function()
		local previous = 0
		for zone = 2, 4 do
			local minutes = result.zoneMinutes[zone]
			assert(minutes, `zone {zone} never opens before rebirth`)
			assert(minutes > previous, `zone {zone} opens out of order`)
			previous = minutes
		end
		assert(result.zoneMinutes[2] <= 10, "zone 2 opens too late")
	end)
end
