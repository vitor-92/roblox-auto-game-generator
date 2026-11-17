local Rng = require("../shared/client/Rng")
local SegmentCatalog = require("../games/02-daily-tower/src/shared/SegmentCatalog")
local SegmentLayouts = require("../games/02-daily-tower/src/shared/SegmentLayouts")
local TowerGenerator = require("../games/02-daily-tower/src/shared/TowerGenerator")
local TowerPath = require("../games/02-daily-tower/src/shared/TowerPath")

-- Footprint of a segment in world XZ, as an axis-aligned box. Segments only
-- face +Z or +X, so local boxes map to world boxes by swapping axes.
local function footprint(layout, originX, originZ, yaw)
	local dirX, dirZ = TowerPath.direction(yaw)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, part in layout.parts do
		local motion = part.motion or { 0, 0, 0 }
		local halfX = part.size[1] / 2 + math.abs(motion[1])
		local halfZ = part.size[3] / 2 + math.abs(motion[3])
		local lx, lz = part.position[1], part.position[3]
		-- local +Z maps to (dirX, dirZ); local +X maps to (dirZ, -dirX)
		local wx = originX + lz * dirX + lx * dirZ
		local wz = originZ + lz * dirZ - lx * dirX
		local hx = if math.abs(dirX) > 0.5 then halfZ else halfX
		local hz = if math.abs(dirX) > 0.5 then halfX else halfZ
		minX, maxX = math.min(minX, wx - hx), math.max(maxX, wx + hx)
		minZ, maxZ = math.min(minZ, wz - hz), math.max(maxZ, wz + hz)
	end
	return { minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ }
end

return function(test: (name: string, body: () -> ()) -> ())
	test("path only ever travels +Z or +X", function()
		for index = 1, 25 do
			local dirX, dirZ = TowerPath.direction(TowerPath.yawFor(index))
			assert(dirX > -1e-9 and dirZ > -1e-9, `segment {index} travels backwards`)
			assert(math.abs(dirX) + math.abs(dirZ) > 0.99, "direction not axis aligned")
		end
	end)

	test("segment footprints never overlap except where they connect", function()
		for day = 20407, 20407 + 59 do
			local tower = TowerGenerator.generate(day, SegmentCatalog, Rng)
			local x, z = 0, 0
			local boxes = {}
			for _, segment in tower.segments do
				local yaw = TowerPath.yawFor(segment.index)
				local layout =
					SegmentLayouts.build(segment.type, Rng.new(segment.seed), segment.difficulty)
				table.insert(boxes, footprint(layout, x, z, yaw))
				local dirX, dirZ = TowerPath.direction(yaw)
				x += layout.exit[3] * dirX + layout.exit[1] * dirZ
				z += layout.exit[3] * dirZ - layout.exit[1] * dirX
			end
			for i = 1, #boxes do
				for j = i + 2, #boxes do -- neighbours share a landing
					local a, b = boxes[i], boxes[j]
					local overlap = a.minX < b.maxX - 0.01
						and b.minX < a.maxX - 0.01
						and a.minZ < b.maxZ - 0.01
						and b.minZ < a.maxZ - 0.01
					assert(not overlap, `day {day}: segments {i} and {j} overlap`)
				end
			end
		end
	end)
end
