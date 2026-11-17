--!nocheck
-- Sim plane (x, y) <-> Roblox world. The web renderer maps sim y to Three z with
-- 1 unit = 1 Three unit; here every sim/model unit is SCALE studs (better shadow and
-- lighting resolution in Roblox). Height (Three y) is up.
local Coords = {}

Coords.SCALE = 3

-- Sim point (x, y) at height h (model units) -> world Vector3 in studs.
function Coords.toWorld(x, y, h)
	local s = Coords.SCALE
	return Vector3.new(x * s, (h or 0) * s, y * s)
end

-- World Vector3 -> sim x, y.
function Coords.toSim(v)
	local s = Coords.SCALE
	return v.X / s, v.Z / s
end

-- CFrame for a model standing at sim (x, y) facing the sim angle `facing`
-- (atan2(y, x) on the sim plane). Model front is +Z, like Three.
function Coords.modelCFrame(x, y, facing, h)
	local yaw = math.atan2(math.cos(facing), math.sin(facing))
	return CFrame.new(Coords.toWorld(x, y, h)) * CFrame.Angles(0, yaw, 0)
end

return Coords
