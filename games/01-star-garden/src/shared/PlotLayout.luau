--!strict
-- Where plots and garden tiles sit. Pure numbers (no CFrame) so Lune can
-- test that nothing overlaps; the server turns them into parts.
--
-- Plots sit in two rows facing a plaza along the X axis. A plot's local
-- space has X along the row and Z pointing away from the plaza; `yaw` is
-- the rotation (degrees) that maps local to world.

local PlotLayout = {}

-- World center (x, z) and yaw of plot `index` (1-based).
function PlotLayout.plot(map: any, index: number): (number, number, number)
	local column = (index - 1) % map.plotsPerRow
	local row = math.floor((index - 1) / map.plotsPerRow) -- 0 = north, 1 = south
	local x = (column - (map.plotsPerRow - 1) / 2) * map.plotSpacing
	if row == 0 then
		-- North row: local +Z points to world -Z (away from the plaza).
		return x, -map.rowOffset, 180
	end
	return x, map.rowOffset, 0
end

-- Local (x, z) of garden tile `index` inside its plot.
function PlotLayout.tile(map: any, index: number): (number, number)
	local garden = map.garden
	local column = (index - 1) % garden.columns
	local row = math.floor((index - 1) / garden.columns)
	return garden.originX + column * garden.tileSpacing, garden.originZ + row * garden.tileSpacing
end

-- Local point to world point for a plot at (cx, cz) with `yaw`.
function PlotLayout.toWorld(
	cx: number,
	cz: number,
	yaw: number,
	x: number,
	z: number
): (number, number)
	local radians = math.rad(yaw)
	local cos, sin = math.cos(radians), math.sin(radians)
	-- Same convention as CFrame.Angles(0, yaw, 0): rotating local X/Z.
	return cx + x * cos + z * sin, cz - x * sin + z * cos
end

return PlotLayout
