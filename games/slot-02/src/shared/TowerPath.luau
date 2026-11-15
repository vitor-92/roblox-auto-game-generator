--!strict
-- Where each segment of the tower goes. Pure, so it is tested in Lune.
--
-- Segments are chained: each starts on the previous segment's exit. After
-- every segment the path turns 90 degrees, alternating right and left, so
-- the course climbs in a staircase across the map and never doubles back
-- over itself.

local TowerPath = {}

-- Yaw, in degrees, applied when entering segment `index` (1-based).
-- Segment 1 faces +Z; then +X, +Z, +X... CFrame.Angles(0, rad(90), 0) turns
-- local +Z into world +X.
function TowerPath.yawFor(index: number): number
	return if index % 2 == 0 then 90 else 0
end

-- Unit direction of travel (x, z) for a yaw in degrees, matching Roblox
-- CFrame.Angles(0, yaw, 0) applied to local +Z.
function TowerPath.direction(yaw: number): (number, number)
	local radians = math.rad(yaw)
	return math.sin(radians), math.cos(radians)
end

return TowerPath
