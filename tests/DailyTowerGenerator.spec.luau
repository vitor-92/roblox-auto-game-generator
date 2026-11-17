local Rng = require("../shared/client/Rng")
local SegmentCatalog = require("../games/02-daily-tower/src/shared/SegmentCatalog")
local TowerGenerator = require("../games/02-daily-tower/src/shared/TowerGenerator")

local DAY = 20407 -- 2025-11-15

local function generate(day: number)
	return TowerGenerator.generate(day, SegmentCatalog, Rng)
end

local function typeById(id: string)
	for _, segmentType in SegmentCatalog.types do
		if segmentType.id == id then
			return segmentType
		end
	end
	return nil
end

return function(test: (name: string, body: () -> ()) -> ())
	test("same day gives the same tower", function()
		local a, b = generate(DAY), generate(DAY)
		assert(a.theme.name == b.theme.name, "theme differs")
		for index, segment in a.segments do
			local other = b.segments[index]
			assert(segment.type == other.type and segment.seed == other.seed, "segment differs")
		end
	end)

	test("different days give different towers", function()
		local a, b = generate(DAY), generate(DAY + 1)
		local same = 0
		for index, segment in a.segments do
			if segment.type == b.segments[index].type then
				same += 1
			end
		end
		assert(same < #a.segments, "consecutive days produced identical layouts")
	end)

	test("a year of towers follows every rule", function()
		local themesSeen = {}
		for day = DAY, DAY + 364 do
			local tower = generate(day)
			themesSeen[tower.theme.name] = true
			assert(#tower.segments == TowerGenerator.SEGMENTS, "wrong segment count")
			local previous = nil
			for index, segment in tower.segments do
				assert(segment.index == index, "index mismatch")
				assert(segment.type ~= previous, `repeat on day {day} at {index}`)
				local expected = math.ceil(index / 5)
				assert(segment.difficulty == expected, "difficulty out of tier")
				local segmentType = typeById(segment.type)
				assert(segmentType, `unknown type {segment.type}`)
				assert(
					segment.difficulty >= segmentType.minDifficulty
						and segment.difficulty <= segmentType.maxDifficulty,
					`{segment.type} used outside its difficulty range`
				)
				previous = segment.type
			end
		end
		local count = 0
		for _ in themesSeen do
			count += 1
		end
		assert(count == #SegmentCatalog.themes, "some themes never chosen in a year")
	end)

	test("checkpoints every five segments, before the top", function()
		local tower = generate(DAY)
		local expected = { 5, 10, 15, 20 }
		assert(#tower.checkpoints == #expected, "checkpoint count wrong")
		for index, value in expected do
			assert(tower.checkpoints[index] == value, "checkpoint position wrong")
		end
	end)

	test("endless segments are deterministic, valid and never repeat back to back", function()
		local previous = nil
		for index = 1, 300 do
			local segment =
				TowerGenerator.endlessSegment("abc", index, previous, SegmentCatalog, Rng)
			local again = TowerGenerator.endlessSegment("abc", index, previous, SegmentCatalog, Rng)
			assert(segment.type == again.type and segment.seed == again.seed, "not deterministic")
			assert(segment.type ~= previous, `repeat at {index}`)
			local expected = math.min(5, 1 + (index - 1) // 5)
			assert(segment.difficulty == expected, `difficulty {segment.difficulty} at {index}`)
			local segmentType = typeById(segment.type)
			assert(
				segment.difficulty >= segmentType.minDifficulty
					and segment.difficulty <= segmentType.maxDifficulty,
				`{segment.type} outside its range`
			)
			previous = segment.type
		end
	end)

	test("dayOf uses UTC days", function()
		assert(TowerGenerator.dayOf(DAY * 86400 + 86399) == DAY, "day boundary wrong")
	end)
end
