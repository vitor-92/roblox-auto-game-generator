local Rng = require("../shared/client/Rng")
local SegmentCatalog = require("../games/02-daily-tower/src/shared/SegmentCatalog")
local SegmentLayouts = require("../games/02-daily-tower/src/shared/SegmentLayouts")

local SEEDS = 200

local function plat(x, topY, z, sx, sz)
	return {
		kind = "platform",
		position = { x, topY - 0.5, z },
		size = { sx, 1, sz },
		walkable = true,
	}
end

return function(test: (name: string, body: () -> ()) -> ())
	test("every catalog type has a layout", function()
		for _, segmentType in SegmentCatalog.types do
			assert(SegmentLayouts.layouts[segmentType.id], `missing layout for {segmentType.id}`)
		end
	end)

	test("every type is completable at every allowed difficulty", function()
		for _, segmentType in SegmentCatalog.types do
			for difficulty = segmentType.minDifficulty, segmentType.maxDifficulty do
				for seed = 1, SEEDS do
					local layout = SegmentLayouts.build(segmentType.id, Rng.new(seed), difficulty)
					local problem = SegmentLayouts.validate(layout)
					assert(
						problem == nil,
						`{segmentType.id} difficulty {difficulty} seed {seed}: {problem}`
					)
				end
			end
		end
	end)

	test("layouts are deterministic for a seed", function()
		for _, segmentType in SegmentCatalog.types do
			local a = SegmentLayouts.build(segmentType.id, Rng.new(5), segmentType.maxDifficulty)
			local b = SegmentLayouts.build(segmentType.id, Rng.new(5), segmentType.maxDifficulty)
			assert(#a.parts == #b.parts, `{segmentType.id} part count differs`)
			for index, part in a.parts do
				local other = b.parts[index]
				for axis = 1, 3 do
					assert(part.position[axis] == other.position[axis], `{segmentType.id} differs`)
				end
			end
		end
	end)

	test("reachable accepts easy jumps and rejects impossible ones", function()
		local from = plat(0, 0, 0, 6, 6)
		assert(SegmentLayouts.reachable(from, plat(0, 0, 3 + 4 + 3, 6, 6)), "4 stud gap refused")
		assert(
			not SegmentLayouts.reachable(from, plat(0, 0, 3 + 10 + 3, 6, 6)),
			"10 stud gap accepted"
		)
		assert(
			not SegmentLayouts.reachable(from, plat(0, 6, 3 + 1 + 3, 6, 6)),
			"6 stud rise accepted"
		)
		assert(SegmentLayouts.reachable(from, plat(0, 4, 3 + 2 + 3, 6, 6)), "4 rise 2 gap refused")
	end)

	test("validate rejects a broken path", function()
		local layout = {
			parts = { plat(0, 0, 30, 8, 8) },
			path = { 1 },
			exit = { 0, 0, 30 },
		}
		assert(SegmentLayouts.validate(layout) ~= nil, "unreachable landing accepted")
	end)

	test("harder difficulties produce longer or tighter segments", function()
		local easy = SegmentLayouts.build("gaps", Rng.new(1), 1)
		local hard = SegmentLayouts.build("gaps", Rng.new(1), 5)
		assert(#hard.path > #easy.path, "hard gaps not longer")
		local easySize = easy.parts[easy.path[1]].size[1]
		local hardSize = hard.parts[hard.path[1]].size[1]
		assert(hardSize < easySize, "hard platforms not smaller")
	end)
end
