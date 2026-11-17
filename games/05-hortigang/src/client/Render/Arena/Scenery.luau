--!nocheck
-- Port of packages/client/src/game/arena/scenery.ts: outside the fence (team homes, farm,
-- river, trees and the far backdrop).
-- Static pieces are Scene3 trees mounted and placed once; animated pieces (banner cloths, the
-- cabbage flower, windmill blades, UFO) are separate small Scene3 roots re-placed by the
-- `animations` callbacks. Glowing doors are recolored in place (no re-placement).
local Render = script.Parent.Parent
local G = require(Render.Scene3)
local Util = require(Render.Util)
local Common = require(script.Parent.Common)

local Scenery = {}

local SCALE = Util.SCALE
local PALETTE = G.PALETTE
local random = Common.random

-- Mounts an animated Scene3 root and returns a function that places it under `baseCF` (studs).
local function dynamic(root, parent, baseCF)
	G.mount(root, parent)
	local function place()
		G.render(root, baseCF, SCALE)
	end
	place()
	return place
end

---------------------------------------------------------------- team homes

-- Banner pole; the cloth waves. `baseCF` is the banner's foot (studs).
function Scenery.banner(parent, baseCF, color, animations, phase)
	local g = G.group("banner")
	local pole = G.part(G.cylinder(0.06, 0.06, 3.6, 6), 0x8a8a8a)
	pole.position.y = 1.8
	g:add(pole)
	local knob = G.part(G.sphere(0.12), PALETTE.superGold)
	knob.position.y = 3.65
	g:add(knob)
	Util.mountStatic(g, parent, baseCF)

	local cloth = G.part(G.box(0.06, 1.5, 0.9):translate(0, 0, 0.45), color)
	cloth.position.y = 2.7
	local place = dynamic(cloth, parent, baseCF)
	table.insert(animations, function(t)
		cloth.rotation.y = math.sin(t * 2 + phase) * 0.35
		place()
	end)
end

function Scenery.waterTower(color)
	local g = G.group("water-tower")
	for _, p in { { -0.6, -0.6 }, { 0.6, -0.6 }, { -0.6, 0.6 }, { 0.6, 0.6 } } do
		local leg = G.part(G.cylinder(0.08, 0.1, 2.4, 6), 0x6d6d6d)
		leg.position:set(p[1], 1.2, p[2])
		g:add(leg)
	end
	local tank = G.part(G.cylinder(1, 1, 1.4, 12), color)
	tank.position.y = 3.1
	g:add(tank)
	local roof = G.part(G.cone(1.1, 0.6, 12), 0x9e9e9e)
	roof.position.y = 4.1
	g:add(roof)
	return g
end

-- Semicircular glowing door with its arch frame (the lower half of the disc sinks into the ground).
local function door(g, z, color, frameColor)
	local d = G.part(G.circle(1), color, { neon = true, castShadow = false })
	d.position:set(0, 0.25, z)
	d.scale:set(1, 1.4, 1)
	g:add(d)
	local frame = G.part(G.torus(1.05, 0.14, 6, 16, math.pi), frameColor)
	frame.position:set(0, 0.25, z)
	frame.scale:set(1, 1.4, 1)
	g:add(frame)
	return d
end

-- Blue home: a giant cabbage with a glowing blue door and a flower on top. `cf` places it (studs).
function Scenery.cabbageHome(parent, cf, animations)
	local folder = Instance.new("Folder")
	folder.Name = "CabbageHome"
	folder.Parent = parent
	local g = G.group("cabbage-home")
	local body = G.part(G.icosahedron(3), 0x9ccc65)
	body.scale:set(1.1, 0.75, 1)
	body.position.y = 1.8
	g:add(body)
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2
		local leaf = G.part(G.sphere(1.7), if i % 2 == 1 then 0x7cb342 else 0x8bc34a)
		leaf.scale:set(1, 0.45, 0.7)
		leaf.position:set(math.cos(a) * 2.6, 0.9, math.sin(a) * 2.4)
		leaf.rotation:set(0, -a, 0.5)
		g:add(leaf)
	end
	local d = door(g, 2.95, 0x6ec6ff, 0x2f6fb5)
	local tower = Scenery.waterTower(0x90caf9)
	tower.position:set(6.5, 0, -0.5)
	g:add(tower)
	Util.mountStatic(g, folder, cf)
	table.insert(animations, function(t)
		d:setColor(Util.hsl(0.57, 0.9, 0.62 + math.sin(t * 2) * 0.08))
	end)

	-- Flower on the roof, slowly turning.
	local flower = G.group("flower")
	flower.position.y = 4.1
	for i = 0, 5 do
		local petal = G.part(G.cone(0.35, 1.1, 5):translate(0, 0.55, 0), if i % 2 == 1 then 0xffb74d else 0xffd54f)
		petal.rotation:set(math.cos(i / 6 * math.pi * 2) * 0.9, 0, math.sin(i / 6 * math.pi * 2) * 0.9)
		flower:add(petal)
	end
	local center = G.part(G.sphere(0.35), 0x9fe2ff, { neon = true })
	center.position.y = 0.3
	flower:add(center)
	local place = dynamic(flower, folder, cf)
	table.insert(animations, function(t)
		flower.rotation.y = t * 0.3
		place()
	end)

	for _, x in { -4.2, 4.2 } do
		Scenery.banner(folder, cf * CFrame.new(x * SCALE, 0, 1.5 * SCALE), PALETTE.teamBlue, animations, x)
	end
	return folder
end

-- Red home: a giant tomato with a glowing red door.
function Scenery.tomatoHome(parent, cf, animations)
	local folder = Instance.new("Folder")
	folder.Name = "TomatoHome"
	folder.Parent = parent
	local g = G.group("tomato-home")
	local body = G.part(G.sphere(3), 0xe53935)
	body.scale:set(1.15, 0.85, 1)
	body.position.y = 2.2
	g:add(body)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local leaf = G.part(G.cone(0.45, 2.2, 4):translate(0, 1.1, 0), PALETTE.leaf500)
		leaf.position.y = 4.6
		leaf.rotation:set(math.sin(a) * 1.2, 0, -math.cos(a) * 1.2)
		g:add(leaf)
	end
	local stem = G.part(G.cylinder(0.25, 0.3, 0.8, 6), 0x2e7d32)
	stem.position.y = 5
	g:add(stem)
	local d = door(g, 3.15, 0xff8a80, 0x8e1b1b)
	local tower = Scenery.waterTower(0xef9a9a)
	tower.position:set(-6.5, 0, -0.5)
	g:add(tower)
	Util.mountStatic(g, folder, cf)
	table.insert(animations, function(t)
		d:setColor(Util.hsl(0.01, 0.9, 0.7 + math.sin(t * 2 + 1) * 0.07))
	end)
	for _, x in { -4.4, 4.4 } do
		Scenery.banner(folder, cf * CFrame.new(x * SCALE, 0, 1.5 * SCALE), PALETTE.tomato500, animations, x + 1)
	end
	return folder
end

---------------------------------------------------------------- outside the fence

-- Tufts, flowers and rocks in a band around the fence, so the arena blends into the farm.
-- `lawnTop` is the height (studs) of the lawn around the arena.
function Scenery.outerDecor(parent, width, height, lawnTop)
	local folder = Instance.new("Folder")
	folder.Name = "OuterDecor"
	folder.Parent = parent
	local rand = random(77)
	local function spots(n, y)
		local out = {}
		while #out < n do
			local x = (rand() - 0.5) * (width + 24)
			local z = (rand() - 0.5) * (height + 24)
			local inside = math.abs(x) < width / 2 + 0.8 and math.abs(z) < height / 2 + 0.8
			local river = x < -width / 2 - 1.8 and x > -width / 2 - 7.2
			local home = math.abs(x) < 8 and math.abs(z) > height / 2 + 0.5 and math.abs(z) < height / 2 + 9
			if not inside and not river and not home then
				table.insert(out, { x = x, z = z, y = y, rotY = rand() * math.pi * 2, scale = 0.7 + rand() * 0.9 })
			end
		end
		return out
	end
	local function n(count)
		return math.floor(count * Common.DECOR_DENSITY + 0.5)
	end
	Common.instanced(folder, "Ball", { 0.3, 0.55, 0.3 }, 0x5f9b35, spots(n(260), 0), { oy = 0.15 })
	Common.instanced(folder, "Ball", { 0.2, 0.2, 0.2 }, 0xfff3d6, spots(n(70), 0.14))
	Common.instanced(folder, "Ball", { 0.2, 0.2, 0.2 }, 0xffb300, spots(n(60), 0.14))
	Common.instanced(folder, "Ball", { 0.2, 0.2, 0.2 }, 0xce93d8, spots(n(40), 0.14))
	local rocks = spots(n(45), 0.12)
	for _, p in rocks do
		local s = p.scale
		p.scale = { s, s * 0.6, s }
	end
	Common.instanced(folder, "Ball", { 0.8, 0.8, 0.8 }, Common.ROCK, rocks)
	-- Darker grass patches for variety (flat discs just above the lawn).
	for _, p in spots(n(60), 0) do
		local r = 1 + rand() * 2.5
		local cf = CFrame.new(p.x * SCALE, lawnTop + 0.02 - 0.05, p.z * SCALE) * CFrame.Angles(0, 0, math.pi / 2)
		Util.newPart(folder, "Cylinder", Vector3.new(0.1, r * 2 * SCALE, r * 2 * SCALE), cf, 0x6f9f45)
	end
	return folder
end

-- Low-poly trees: trunk, crown and a darker top. Placement = { x, z, scale }.
function Scenery.trees(parent, placements)
	for _, p in placements do
		local s = p.scale or 1
		local base = CFrame.new(p.x * SCALE, 0, p.z * SCALE)
		local function at(x, y, z)
			return base * CFrame.new(x * s * SCALE, y * s * SCALE, z * s * SCALE)
		end
		Util.newPart(parent, "Cylinder", Vector3.new(1.6 * s * SCALE, 0.6 * s * SCALE, 0.6 * s * SCALE), at(0, 0.8, 0) * CFrame.Angles(0, 0, math.pi / 2), Common.TRUNK, {
			castShadow = true,
		})
		local crown = 2.8 * s * SCALE
		Util.newPart(parent, "Ball", Vector3.new(crown, crown * 0.92, crown), at(0, 2.3, 0), Common.TREE, { castShadow = true })
		local top = 1.8 * s * SCALE
		Util.newPart(parent, "Ball", Vector3.new(top, top * 0.92, top), at(0.3, 3.3, 0.2), Common.TREE_DARK)
	end
end

-- East side: rows of carrots and cabbages, trees.
function Scenery.farmSide(parent, width, height)
	local folder = Instance.new("Folder")
	folder.Name = "FarmSide"
	folder.Parent = parent
	local rand = random(21)
	local x0 = width / 2 + 2
	local carrots, cabbages = {}, {}
	for row = 0, 4 do
		local x = x0 + row * 1.6
		local z = -height / 2 - 4
		while z < height / 2 + 4 do
			if row % 2 == 0 then
				table.insert(carrots, { x = x + (rand() - 0.5) * 0.2, z = z, rotY = rand() * 6, scale = 0.8 + rand() * 0.4 })
			else
				table.insert(cabbages, { x = x + (rand() - 0.5) * 0.2, z = z, y = 0.25, rotY = rand() * 6, scale = 0.7 + rand() * 0.5 })
			end
			z += 1.1
		end
	end
	-- Soil rows under the crops.
	for row = 0, 4 do
		Util.newPart(folder, "Block", Vector3.new(1.1 * SCALE, 0.12 * SCALE, (height + 8) * SCALE), CFrame.new((x0 + row * 1.6) * SCALE, 0.03 * SCALE, 0), 0x8d6e4a)
	end
	-- Carrot tops poking out of the soil, with their leaves.
	Common.instanced(folder, "Ball", { 0.3, 0.24, 0.3 }, PALETTE.carrot500, carrots, { oy = 0.12 })
	Common.instanced(folder, "Ball", { 0.26, 0.6, 0.26 }, PALETTE.leaf500, carrots, { oy = 0.45 })
	Common.instanced(folder, "Ball", { 0.66, 0.6, 0.66 }, Common.LETTUCE, cabbages)

	local treeSpots = {}
	for _ = 1, 22 do
		table.insert(treeSpots, { x = x0 + 9 + rand() * 10, z = (rand() - 0.5) * (height + 30), scale = 0.9 + rand() * 0.6 })
	end
	Scenery.trees(folder, treeSpots)
	return folder
end

-- West side: a stream with a wooden bridge, lily pads, rocks and trees.
function Scenery.riverSide(parent, width, height, animations)
	local folder = Instance.new("Folder")
	folder.Name = "RiverSide"
	folder.Parent = parent
	local rand = random(33)
	local x = -width / 2 - 4.5
	local water = Util.newPart(folder, "Block", Vector3.new(4 * SCALE, 0.1, (height + 40) * SCALE), CFrame.new(x * SCALE, 0.02 * SCALE - 0.05, 0), Common.WATER, {
		transparency = 0.08,
		name = "Water",
	})
	table.insert(animations, function(t)
		water.Color = Util.color(Util.hsl(0.56, 0.72, 0.6 + math.sin(t * 1.5) * 0.03))
	end)
	for _, bx in { x - 2.2, x + 2.2 } do
		Util.newPart(folder, "Block", Vector3.new(0.5 * SCALE, 0.25 * SCALE, (height + 40) * SCALE), CFrame.new(bx * SCALE, 0.05 * SCALE, 0), 0x7a6a4a)
	end
	local rocks = {}
	for _ = 1, 40 do
		local side = if rand() < 0.5 then -1 else 1
		local s = 0.6 + rand() * 0.9
		table.insert(rocks, { x = x + side * (2.3 + rand() * 0.8), z = (rand() - 0.5) * (height + 30), y = 0.2, scale = { s, s * 0.75, s }, rotY = rand() * 6 })
	end
	Common.instanced(folder, "Ball", { 1, 1, 1 }, Common.ROCK_DARK, Common.thin(rocks, 0.6), { castShadow = true })
	local pads = {}
	for _ = 1, 18 do
		table.insert(pads, { x = x + (rand() - 0.5) * 2.6, z = (rand() - 0.5) * (height + 20), y = 0.05, rotY = rand() * 6, scale = 0.7 + rand() * 0.5 })
	end
	Common.instanced(folder, "Cylinder", { 0.8, 0.04, 0.8 }, 0x4caf50, pads)

	-- Wooden bridge.
	local bridge = CFrame.new(x * SCALE, 0.3 * SCALE, 4 * SCALE)
	for i = -3, 3 do
		Util.newPart(folder, "Block", Vector3.new(5.4 * SCALE, 0.15 * SCALE, 0.5 * SCALE), bridge * CFrame.new(0, 0, i * 0.52 * SCALE), if i % 2 ~= 0 then Common.CRATE else Common.CRATE_DARK, {
			castShadow = true,
		})
	end
	for _, side in { -1, 1 } do
		Util.newPart(folder, "Block", Vector3.new(5.4 * SCALE, 0.12 * SCALE, 0.12 * SCALE), bridge * CFrame.new(0, 0.6 * SCALE, side * 1.8 * SCALE), Common.FENCE_DARK, {
			castShadow = true,
		})
	end

	local treeSpots = {}
	for _ = 1, 22 do
		table.insert(treeSpots, { x = x - 5 - rand() * 12, z = (rand() - 0.5) * (height + 30), scale = 0.9 + rand() * 0.6 })
	end
	Scenery.trees(folder, treeSpots)
	return folder
end

-- A triangular prism roof: two WedgeParts meeting at the ridge (ExtrudeGeometry stand-in).
-- `cf` is the roof's base center (studs); the ridge runs along the local Z axis.
local function gableRoof(parent, cf, halfSpan, rise, length, color)
	for _, side in { 1, -1 } do
		local w = Instance.new("WedgePart")
		w.Anchored = true
		w.CanCollide = false
		w.CanQuery = false
		w.CanTouch = false
		w.TopSurface = Enum.SurfaceType.Smooth
		w.BottomSurface = Enum.SurfaceType.Smooth
		w.Material = Enum.Material.SmoothPlastic
		w.Color = Util.color(color)
		-- Wedge: full face at local +Z (the ridge), sloping down toward -Z (the eave).
		w.Size = Vector3.new(length, rise, halfSpan)
		local back = Vector3.new(-side, 0, 0)
		local up = Vector3.yAxis
		local right = up:Cross(back)
		w.CFrame = cf * CFrame.fromMatrix(Vector3.new(side * halfSpan / 2, rise / 2, 0), right, up, back)
		w.Parent = parent
	end
end

-- Far end behind the red home: barn, silo, windmill and a UFO watching the fight.
function Scenery.backdrop(parent, width, height, animations)
	local folder = Instance.new("Folder")
	folder.Name = "Backdrop"
	folder.Parent = parent
	local z = -height / 2 - 17

	-- Barn.
	local barnCF = CFrame.new((-width / 2 - 7) * SCALE, 0, z * SCALE) * CFrame.Angles(0, 0.35, 0)
	local barn = G.group("barn")
	local walls = G.part(G.box(5, 3.2, 4), 0xc62828)
	walls.position.y = 1.6
	barn:add(walls)
	local barnDoor = G.part(G.box(1.8, 2.2, 0.1), 0xfff3d6)
	barnDoor.position:set(0, 1.1, 2.03)
	barn:add(barnDoor)
	Util.mountStatic(barn, folder, barnCF)
	-- Roof: triangle (-2.8, 0) (0, 2) (2.8, 0) extruded 4.4 along z, ridge along z.
	gableRoof(folder, barnCF * CFrame.new(0, 3.2 * SCALE, 0), 2.8 * SCALE, 2 * SCALE, 4.4 * SCALE, 0x5d4037)

	-- Silo.
	local silo = G.group("silo")
	local siloBody = G.part(G.cylinder(1.3, 1.3, 6, 14), 0xb0bec5)
	siloBody.position.y = 3
	silo:add(siloBody)
	local siloTop = G.part(G.sphere(1.3), 0x90a4ae)
	siloTop.position.y = 6
	silo:add(siloTop)
	Util.mountStatic(silo, folder, CFrame.new((-width / 2 - 0.5) * SCALE, 0, (z - 3) * SCALE))

	-- Windmill.
	local millCF = CFrame.new((width / 2 + 5) * SCALE, 0, (z + 1) * SCALE)
	local mill = G.group("windmill")
	local towerBody = G.part(G.cylinder(0.8, 1.3, 6, 8), 0xd7ccc8)
	towerBody.position.y = 3
	mill:add(towerBody)
	local cap = G.part(G.cone(1.1, 1.2, 8), 0x8d6e63)
	cap.position.y = 6.6
	mill:add(cap)
	Util.mountStatic(mill, folder, millCF)
	local blades = G.group("blades")
	blades.position:set(0, 5.6, 1)
	for i = 0, 3 do
		local blade = G.part(G.box(0.5, 3.2, 0.08):translate(0, 1.7, 0), 0xfff3d6)
		blade.rotation.z = i / 4 * math.pi * 2
		blades:add(blade)
	end
	local placeBlades = dynamic(blades, folder, millCF)
	table.insert(animations, function(t)
		blades.rotation.z = t * 0.8
		placeBlades()
	end)

	-- UFO hovering over the far field, beam down.
	local ufo = G.group("ufo")
	ufo.position:set(width / 2 - 4, 7, z - 6)
	local disk = G.part(G.cylinder(2.6, 1.6, 0.6, 18), 0x90a4ae)
	ufo:add(disk)
	local dome = G.part(G.sphere(1.2), 0xb2ebf2, { transparency = 0.3 })
	dome.position.y = 0.3
	dome.scale:set(1, 0.75, 1)
	ufo:add(dome)
	local beam = G.part(G.cylinder(1.2, 3, 7, 18), PALETTE.alienMint, { neon = true, transparency = 0.75, castShadow = false })
	beam.position.y = -3.8
	ufo:add(beam)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		local light = G.part(G.sphere(0.15), 0x4dd0e1, { neon = true, castShadow = false })
		light.position:set(math.cos(a) * 2.5, 0, math.sin(a) * 2.5)
		ufo:add(light)
	end
	local placeUfo = dynamic(ufo, folder, CFrame.new())
	table.insert(animations, function(t)
		ufo.position.y = 7 + math.sin(t * 1.2) * 0.4
		ufo.rotation.y = t * 0.6
		beam:setTransparency(1 - (0.18 + math.abs(math.sin(t * 2)) * 0.15))
		placeUfo()
	end)

	local treeSpots = {}
	local rand = random(55)
	for _ = 1, 26 do
		table.insert(treeSpots, { x = (rand() - 0.5) * (width + 40), z = z - 4 - rand() * 12, scale = 1 + rand() * 0.8 })
	end
	for _ = 1, 16 do
		table.insert(treeSpots, { x = (rand() - 0.5) * (width + 40), z = height / 2 + 10 + rand() * 10, scale = 1 + rand() * 0.8 })
	end
	Scenery.trees(folder, treeSpots)
	return folder
end

return Scenery
