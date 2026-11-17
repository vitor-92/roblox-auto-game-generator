--!nocheck
-- Port of packages/client/src/game/arena/ground.ts + painters.ts.
-- The web version paints a canvas texture (grass, dirt paths, clearings, emblems, chalk
-- lines); here every stroke and fill becomes thin flat Parts on the ground plane, one layer
-- per paint call (see Common.painter). Translucent canvas colors are pre-blended over what
-- they are painted on, so the floor stays opaque (no transparency sorting, no z-fighting).
-- Coordinates: canvas (x, y) = sim (x, y) = Three (x, z).
local Common = require(script.Parent.Common)
local Util = require(script.Parent.Parent.Util)

local Ground = {}

local GRASS = Common.GRASS
local blend = Util.blend
local quad = Common.quad

-- Canvas colors
local DIRT_EDGE = 0x9c7a45
local DIRT = 0xc8a165
local DIRT_LIGHT = 0xd4b078
local CLEARING = 0xcfa96c

----------------------------------------------------------------------------
-- Shared painters
----------------------------------------------------------------------------
-- The canvas path: moveTo(p0), then quadraticCurveTo(control = previous point, end = midpoint), lineTo(last).
local function samplePath(path)
	local pts = { { path[1][1], path[1][2] } }
	local current = pts[1]
	for i = 2, #path do
		local c = path[i - 1]
		local e = { (c[1] + path[i][1]) / 2, (c[2] + path[i][2]) / 2 }
		quad(pts, current, c, e, if i == 2 then 1 else 4)
		current = e
	end
	local last = path[#path]
	table.insert(pts, { last[1], last[2] })
	return pts
end

-- Curvy dirt paths: dark edge, dirt, light middle, and a few pebbles on the dirt.
function Ground.dirtPaths(P, rand, paths)
	local sampled = {}
	for i, path in paths do
		sampled[i] = samplePath(path)
	end
	for _, stroke in { { DIRT_EDGE, 3.2 }, { DIRT, 2.6 }, { DIRT_LIGHT, 1.2 } } do
		P:next()
		for _, pts in sampled do
			P:stroke(pts, stroke[2], stroke[1])
		end
	end
	-- Pebbles (500 canvas dots in the web version; a handful of real ones here).
	P:next()
	local count = math.min(40, 8 * #paths)
	for i = 0, count - 1 do
		local pts = sampled[i % #sampled + 1]
		local p = pts[1 + math.floor(rand() * #pts)]
		local a = rand() * math.pi * 2
		local d = rand() * 1.05
		local color = if rand() < 0.5 then blend(DIRT, 120, 95, 60, 0.6) else blend(DIRT, 230, 205, 160, 0.6)
		P:ellipse(p[1] + math.cos(a) * d, p[2] + math.sin(a) * d, (2 + rand() * 3) / 32, (1.5 + rand() * 2) / 32, rand() * 3, color)
	end
end

-- Dirt disc with a darker rim.
function Ground.clearing(P, x, z, r, fill)
	P:next()
	P:disc(x, z, r, DIRT_EDGE)
	P:next()
	P:disc(x, z, r - 0.3, fill or CLEARING)
end

-- Several clearings that do not overlap: all rims in one layer, all fills in the next.
function Ground.clearings(P, list)
	P:next()
	for _, c in list do
		P:disc(c[1], c[2], c[3], DIRT_EDGE)
	end
	P:next()
	for _, c in list do
		P:disc(c[1], c[2], c[3] - 0.3, c[4] or CLEARING)
	end
end

local function mirrorPaths(paths)
	local out = table.clone(paths)
	for _, p in paths do
		local m = {}
		for _, q in p do
			table.insert(m, { -q[1], -q[2] })
		end
		table.insert(out, m)
	end
	return out
end
Ground.mirrorPaths = mirrorPaths

local function ellipsePoints(x, z, rx, rz, rot, n)
	local pts = {}
	local c, s = math.cos(rot), math.sin(rot)
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local ex, ez = math.cos(a) * rx, math.sin(a) * rz
		table.insert(pts, { x + ex * c - ez * s, z + ex * s + ez * c })
	end
	return pts
end

----------------------------------------------------------------------------
-- One painter per map
----------------------------------------------------------------------------
local painters = {}

-- Horta Central: a figure-eight of dirt paths and a carrot stamped in the middle.
function painters.horta(P, rand)
	local function loop(sign, side)
		return { { 0, 16.8 * sign }, { 3.6 * side, 13.2 * sign }, { 4.3 * side, 8.6 * sign }, { 2.4 * side, 4.4 * sign }, { 0, 0 } }
	end
	Ground.dirtPaths(P, rand, { loop(1, 1), loop(1, -1), loop(-1, 1), loop(-1, -1) })
	Ground.clearing(P, 0, 0, 3.4)
	-- Carrot emblem.
	local carrot = { { -1.1, -0.9 } }
	quad(carrot, { -1.1, -0.9 }, { 0, -1.5 }, { 1.1, -0.9 }, 6)
	quad(carrot, { 1.1, -0.9 }, { 0.5, 1 }, { 0, 2.2 }, 8)
	quad(carrot, { 0, 2.2 }, { -0.5, 1 }, { -1.1, -0.9 }, 8)
	table.remove(carrot) -- closing point repeats the first
	local fill = 0xa97f45
	P:next()
	P:fillPoly(carrot, fill, 18)
	P:next()
	P:stroke(carrot, 0.12, 0x8a6535, true)
	local line = blend(fill, 138, 101, 53, 0.8)
	for _, t in { -0.2, 0.3, 0.8 } do
		P:band(-0.55 + t * 0.25, t, 0.15 - t * 0.1, t + 0.1, 0.08, line)
	end
	for _, leaf in { { -0.55, -0.5 }, { 0, 0 }, { 0.55, 0.5 } } do
		P:ellipse(leaf[1], -1.75, 0.24, 0.7, leaf[2], 0x93703f)
	end
end

-- Colina da Horta: paths up to a tilled royal plot with a crown stamped on it.
function painters.colina(P, rand)
	Ground.dirtPaths(
		P,
		rand,
		mirrorPaths({
			{ { 0, 16.5 }, { 0, 12.5 }, { -2.4, 9 }, { -0.8, 4.6 }, { 0, 0 } },
			{ { 0, 16.5 }, { 6.5, 13 }, { 7.6, 7 }, { 4.4, 1.5 }, { 0, 0 } },
		})
	)
	local plot = 0xd9b77c
	Ground.clearing(P, 0, 0, 3.7, plot)
	P:next()
	local furrow = blend(plot, 140, 105, 60, 0.45)
	for i = -3, 3 do
		local half = math.sqrt(math.max(0, 3.2 * 3.2 - i * i))
		P:band(-half, i, half, i, 0.12, furrow)
	end
	local crown = { { -1.5, 0.9 }, { -1.5, -0.6 }, { -0.75, 0.1 }, { 0, -1.1 }, { 0.75, 0.1 }, { 1.5, -0.6 }, { 1.5, 0.9 } }
	P:next()
	P:fillPoly(crown, blend(plot, 255, 179, 0, 0.55), 16)
	P:next()
	P:stroke(crown, 0.12, 0xa6782f, true)
end

-- Composteira: a dark compost field in the middle, paths to each team's bin.
function painters.composteira(P, rand)
	Ground.dirtPaths(
		P,
		rand,
		mirrorPaths({
			{ { 0, 16.5 }, { 0, 13.2 }, { 3, 10 }, { 2.2, 4.5 }, { 0, 0 } },
			{ { 0, 13.2 }, { -3, 10.8 }, { -8, 6 }, { -3.5, 2 }, { 0, 0 } },
		})
	)
	local soil = 0x6b4a2e
	Ground.clearings(P, { { 0, 13.2, 2.1 }, { 0, -13.2, 2.1 }, { 0, 0, 4.2, soil } })
	local colors = {
		blend(soil, 60, 40, 22, 0.7),
		blend(soil, 120, 85, 50, 0.6),
		blend(soil, 255, 138, 31, 0.6),
		blend(soil, 76, 175, 80, 0.55),
	}
	P:next()
	for i = 0, 47 do
		local a = rand() * math.pi * 2
		local d = math.sqrt(rand()) * 3.7
		P:ellipse(math.cos(a) * d, math.sin(a) * d, (2 + rand() * 4) / 32 * 1.6, (1.5 + rand() * 3) / 32 * 1.6, rand() * 3, colors[i % 4 + 1])
	end
	-- Little roots in the soil (they used to be worms; the game has no animals).
	P:next()
	local worm = blend(soil, 120, 82, 45, 0.55)
	for _ = 1, 6 do
		local x = (rand() - 0.5) * 5
		local y = (rand() - 0.5) * 5
		local pts = { { x, y } }
		Common.cubic(pts, { x, y }, { x + 0.4, y - 0.4 }, { x + 0.6, y + 0.4 }, { x + 1, y }, 4)
		P:stroke(pts, 0.07, worm)
	end
end

-- Batatal: dirt figure-eight, potato rows in the soil and a potato stamped in the middle.
function painters.batatal(P, rand)
	Ground.dirtPaths(
		P,
		rand,
		mirrorPaths({
			{ { 0, 16.5 }, { 5, 13 }, { 7, 7 }, { 3.5, 3 }, { 0, 0 } },
			{ { 0, 16.5 }, { -5, 13 }, { -7.5, 8 }, { -3.5, 3 }, { 0, 0 } },
		})
	)
	Ground.clearing(P, 0, 0, 3, DIRT_LIGHT)
	P:next()
	P:ellipse(0, 0, 1.6, 1.1, 0.3, 0xc8954a)
	P:next()
	P:stroke(ellipsePoints(0, 0, 1.6, 1.1, 0.3, 20), 0.12, 0x8a6535, true)
	for _, eye in { { -0.6, -0.2 }, { 0.3, 0.3 }, { 0.8, -0.3 }, { -0.1, -0.6 } } do
		P:disc(eye[1], eye[2], 0.09, 0x8a6535)
	end
	-- Tilled potato rows in the corners.
	P:next()
	local row = blend(GRASS, 120, 85, 50, 0.35)
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for i = 0, 2 do
				local z = sy * (2 + i * 1.1)
				P:band(sx * 9, z, sx * 12.5, z, 0.35, row)
			end
		end
	end
end

-- Saladeira: a round field plowed in rings, the giant lettuce in the middle.
function painters.saladeira(P, rand)
	P:next()
	local r = 13
	while r >= 1 do
		local color = if r % 2.6 < 1.3 then blend(GRASS, 140, 105, 60, 0.32) else blend(GRASS, 110, 80, 45, 0.25)
		P:arc(0, 0, r, 0.55, color, 0, math.pi * 2, math.clamp(math.ceil(r * 1.8), 10, 24), r * 1.25)
		r -= 1.3
	end
	Ground.clearing(P, 0, 0, 2.6, DIRT)
	local spokes = {}
	for i = 0, 5 do
		local a = (30 + i * 60) * math.pi / 180
		table.insert(spokes, { { math.cos(a) * 9.5, math.sin(a) * 12.5 }, { math.cos(a) * 5.5, math.sin(a) * 7 } })
	end
	Ground.dirtPaths(P, rand, spokes)
end

-- Colheita: two dirt lanes from base to base, a jungle in the middle, a stream crossing it.
function painters.colheita(P, rand)
	Ground.dirtPaths(
		P,
		rand,
		mirrorPaths({
			{ { -3.5, 22 }, { -9.5, 16 }, { -9.5, 6 }, { -9.5, 0 } },
			{ { 3.5, 22 }, { 9.5, 16 }, { 9.5, 6 }, { 9.5, 0 } },
		})
	)
	local jungle = blend(GRASS, 40, 90, 30, 0.18)
	P:next()
	P:ellipse(0, 0, 5.5, 15, 0, jungle)
	-- A little stream across the middle.
	local stream = { { -15, 0.6 } }
	Common.cubic(stream, { -15, 0.6 }, { -6, -1.4 }, { 6, 1.8 }, { 15, -0.6 }, 16)
	local water = blend(GRASS, 79, 179, 232, 0.75)
	P:next()
	P:stroke(stream, 0.9, water)
	P:next()
	P:stroke(stream, 0.15, blend(water, 255, 255, 255, 0.35))
	-- Stone circles under each scarecrow and soil beds at each base.
	local list = {}
	for _, sign in { 1, -1 } do
		for _, x in { -9.5, 9.5 } do
			table.insert(list, { x * sign, 13 * sign, 1.6, 0xb9a27c })
		end
		table.insert(list, { 0, 23.3 * sign, 2.9, 0x7a5634 })
	end
	Ground.clearings(P, list)
end

-- Campinho: a mown football pitch with chalk lines.
function painters.campinho(P, _rand, width, height, goalHalfWidth)
	local stripes = 12
	P:next()
	local light = blend(GRASS, 255, 255, 255, 0.07)
	for i = 0, stripes - 1, 2 do
		local z0 = -height / 2 + height / stripes * i
		P:rect(-width / 2, z0, width / 2, z0 + height / stripes, light)
	end
	local chalk = blend(GRASS, 255, 255, 250, 0.85)
	local lw = 0.14
	local m = 0.6
	P:next()
	P:strokeRect(-width / 2 + m, -height / 2 + m, width - 2 * m, height - 2 * m, lw, chalk)
	P:band(-width / 2 + m, 0, width / 2 - m, 0, lw, chalk)
	P:arc(0, 0, 3, lw, chalk)
	for _, sign in { 1, -1 } do
		local line = (height / 2 - m) * sign
		for _, box in { { goalHalfWidth + 3, 5 }, { goalHalfWidth + 1, 2 } } do
			local halfW, depth = box[1], box[2]
			P:strokeRect(-halfW, if sign > 0 then line - depth else line, halfW * 2, depth, lw, chalk)
		end
		P:arc(0, line - 5 * sign, 2, lw, chalk, if sign > 0 then math.pi else 0, if sign > 0 then math.pi * 2 else math.pi, 10)
	end
	P:next()
	P:disc(0, 0, 0.2, blend(GRASS, 255, 255, 250, 0.9))
	-- Worn grass in front of each goal.
	for _, sign in { 1, -1 } do
		local line = (height / 2 - m) * sign
		P:ellipse(0, line - 1.2 * sign, goalHalfWidth, 1.2, 0, blend(GRASS, 160, 120, 70, 0.25))
	end
end

Ground.painters = painters

----------------------------------------------------------------------------
-- The painted ground
----------------------------------------------------------------------------
-- Builds the arena floor under `parent`. Returns the Painter (its :top() is the height in
-- studs of the highest paint layer, for things that must lie above the floor).
function Ground.paintedGround(parent, world, layout, goalHalfWidth)
	local width, height = world.arena.width, world.arena.height
	local folder = Instance.new("Folder")
	folder.Name = "Ground"
	folder.Parent = parent
	local P = Common.painter(folder)
	local rand = Common.random(7)

	-- Grass with soft mowing stripes (the stripes are the floor itself).
	local stripes = 9
	for i = 0, stripes - 1 do
		local color = if i % 2 == 1 then blend(GRASS, 255, 255, 255, 0.045) else blend(GRASS, 0, 0, 0, 0.035)
		local z0 = -height / 2 + height / stripes * i
		local part = P:rect(-width / 2, z0, width / 2, z0 + height / stripes, color)
		-- Thicker floor so nothing below shows through.
		part.Size = Vector3.new(part.Size.X, 1, part.Size.Z)
		local c = part.CFrame.Position
		part.CFrame = CFrame.new(c.X, -0.5, c.Z)
	end
	-- Grass patches (260 soft blobs in the web version).
	for pass = 0, 1 do
		P:next()
		for _ = 1, 26 do
			local x = (rand() - 0.5) * width
			local z = (rand() - 0.5) * height
			local rx = (20 + rand() * 60) / 32
			local rz = (12 + rand() * 40) / 32
			local color = if pass == 0 then blend(GRASS, 60, 110, 30, 0.1) else blend(GRASS, 200, 235, 140, 0.1)
			-- Keep them inside the floor.
			rx = math.min(rx, width / 2 - math.abs(x))
			rz = math.min(rz, height / 2 - math.abs(z))
			if rx > 0.2 and rz > 0.2 then
				P:ellipse(x, z, rx, rz, rand() * 3, color)
			end
		end
	end

	local paint = painters[layout] or painters.horta
	if layout == "campinho" then
		paint(P, rand, width, height, goalHalfWidth or 4)
	else
		paint(P, rand)
	end
	return P
end

return Ground
