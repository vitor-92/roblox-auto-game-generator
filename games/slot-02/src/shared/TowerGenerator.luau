--!strict
-- Turns a UTC day into that day's tower: which segment goes where, how hard
-- each one is, its layout seed and the visual theme. Pure and deterministic,
-- so every server (and the client) builds the same tower for the same day.
--
-- Dependencies are passed in instead of required, so Lune tests can run it
-- without the Roblox data model:
--   TowerGenerator.generate(day, SegmentCatalog, Rng)

local TowerGenerator = {}

TowerGenerator.SEGMENTS = 25
TowerGenerator.CHECKPOINT_EVERY = 5
TowerGenerator.SEED_PREFIX = "dailytower:"

export type Segment = {
	index: number,
	type: string,
	difficulty: number,
	seed: number, -- layout seed for the segment builder
}

export type Tower = {
	day: number,
	theme: any, -- SegmentCatalog.Theme
	segments: { Segment },
	checkpoints: { number }, -- segment indexes that end with a checkpoint
}

-- Difficulty 1 for segments 1-5, 2 for 6-10, up to 5 for 21-25.
function TowerGenerator.difficultyFor(index: number): number
	local tiers = TowerGenerator.SEGMENTS / TowerGenerator.CHECKPOINT_EVERY
	return math.clamp(math.ceil(index / TowerGenerator.CHECKPOINT_EVERY), 1, tiers)
end

function TowerGenerator.dayOf(time: number): number
	return time // 86400
end

function TowerGenerator.generate(day: number, catalog: any, Rng: any): Tower
	local rng = Rng.fromString(TowerGenerator.SEED_PREFIX .. day)
	local themeRng = rng:fork()
	local layoutRng = rng:fork()

	local segments: { Segment } = {}
	local previous: string? = nil
	for index = 1, TowerGenerator.SEGMENTS do
		local difficulty = TowerGenerator.difficultyFor(index)
		local options = {}
		for _, segmentType in catalog.types do
			if
				segmentType.id ~= previous
				and difficulty >= segmentType.minDifficulty
				and difficulty <= segmentType.maxDifficulty
			then
				table.insert(options, segmentType)
			end
		end
		assert(#options > 0, `No segment type fits difficulty {difficulty}`)

		local chosen = rng:weighted(options, function(segmentType)
			return segmentType.weight
		end)
		table.insert(segments, {
			index = index,
			type = chosen.id,
			difficulty = difficulty,
			seed = layoutRng:nextInt(1, 2147483646),
		})
		previous = chosen.id
	end

	local checkpoints = {}
	for index = TowerGenerator.CHECKPOINT_EVERY, TowerGenerator.SEGMENTS - 1, TowerGenerator.CHECKPOINT_EVERY do
		table.insert(checkpoints, index)
	end

	return {
		day = day,
		theme = themeRng:pick(catalog.themes),
		segments = segments,
		checkpoints = checkpoints,
	}
end

return TowerGenerator
