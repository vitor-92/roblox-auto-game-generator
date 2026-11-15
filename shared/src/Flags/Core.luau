--!strict
-- Pure A/B assignment. No Roblox APIs, so it runs under Lune.

export type Experiment = {
	variants: { [string]: number }, -- variant name -> weight; must include "control"
	winner: string?, -- once decided, everyone gets this variant
	active: boolean?, -- false sends everyone to "control"; defaults to true
}

local Core = {}

-- FNV-1a, 32 bits. Stable across servers, sessions and Lune, so a player
-- always lands in the same variant of the same experiment.
function Core.hash(text: string): number
	local hash = 2166136261
	for index = 1, #text do
		hash = bit32.bxor(hash, string.byte(text, index))
		-- hash * 16777619 split as (hash << 24) + hash * 403 to stay exact in doubles
		hash = (bit32.lshift(hash, 24) + hash * 403) % 4294967296
	end
	return hash
end

function Core.validate(name: string, experiment: Experiment)
	assert(experiment.variants.control ~= nil, `Experiment "{name}" needs a "control" variant`)
	local total = 0
	for variant, weight in experiment.variants do
		assert(
			typeof(weight) == "number" and weight >= 0,
			`Experiment "{name}" variant "{variant}" has an invalid weight`
		)
		total += weight
	end
	assert(total > 0, `Experiment "{name}" has no weight`)
	if experiment.winner then
		assert(
			experiment.variants[experiment.winner] ~= nil,
			`Experiment "{name}" winner "{experiment.winner}" is not a variant`
		)
	end
end

function Core.assign(name: string, experiment: Experiment, userId: number): string
	if experiment.winner then
		return experiment.winner
	end
	if experiment.active == false then
		return "control"
	end

	-- Sorted names keep assignment independent of table iteration order.
	local names = {}
	local total = 0
	for variant, weight in experiment.variants do
		table.insert(names, variant)
		total += weight
	end
	table.sort(names)

	local point = (Core.hash(name .. ":" .. userId) % 10000) / 10000 * total
	local cumulative = 0
	for _, variant in names do
		local weight = experiment.variants[variant]
		cumulative += weight
		if weight > 0 and point < cumulative then
			return variant
		end
	end
	return "control"
end

return Core
