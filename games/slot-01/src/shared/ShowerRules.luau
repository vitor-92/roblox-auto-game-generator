--!strict
-- Meteor shower timing and targeting. Pure; `rng` is a shared Rng.

local ShowerRules = {}

-- The shower around `now` for a server opened at `origin`: start and end
-- of the current shower if one is running, otherwise of the next one.
function ShowerRules.window(config: any, origin: number, now: number): (number, number, boolean)
	local shower = config.shower
	local first = origin + shower.firstDelay
	if now < first then
		return first, first + shower.duration, false
	end
	local index = math.floor((now - first) / shower.interval)
	local start = first + index * shower.interval
	if now < start + shower.duration then
		return start, start + shower.duration, true
	end
	local nextStart = start + shower.interval
	return nextStart, nextStart + shower.duration, false
end

-- Tiles hit by one plot's impacts. Most impacts go to planted tiles so
-- the shower matters; a share lands on any unlocked tile. May repeat.
function ShowerRules.targets(
	config: any,
	rng: any,
	planted: { number },
	tileCount: number,
	impacts: number
): { number }
	local result = {}
	for _ = 1, impacts do
		if #planted > 0 and rng:nextFloat() >= config.shower.emptyChance then
			table.insert(result, rng:pick(planted))
		else
			table.insert(result, rng:nextInt(1, tileCount))
		end
	end
	return result
end

return ShowerRules
