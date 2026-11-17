--!nocheck
-- Port of packages/client/src/render/projectiles.ts: mirrors `world.projectiles` into Scene3
-- models, interpolating between sim ticks.
--
--   local projectiles = ProjectileRenderer.new(folder)
--   projectiles:snapshot(world)            -- right before each sim step
--   projectiles:sync(world, alpha, time)   -- every frame
--   projectiles:destroy()
--   ProjectileRenderer.createMiniBroccoli(scale) -> Scene3 group (also used by the zones)
--
-- Models are pooled per kind (and team / radius where the look depends on it): a projectile
-- that disappears parks its model far away for the next one of the same look.
local G = require(script.Parent.Scene3)
local Util = require(script.Parent.Util)

local ProjectileRenderer = {}
ProjectileRenderer.__index = ProjectileRenderer

local SCALE = Util.SCALE
local PALETTE = G.PALETTE
local HEIGHT = 0.8
local IDENTITY = CFrame.new()

---------------------------------------------------------------- models

local function createCarrotShot()
	local group = G.group("carrot-shot")
	local shard = G.part(G.cone(0.09, 0.9, 6), PALETTE.carrot500)
	shard.rotation.x = math.pi / 2 -- Cone tip along +Z.
	group:add(shard)
	local trail = G.part(G.cylinder(0.05, 0.01, 1.8, 6), 0xffd180, { neon = true, transparency = 0.55, castShadow = false })
	trail.rotation.x = math.pi / 2
	trail.position.z = -1.2
	group:add(trail)
	return group
end

local function createCarrotSlice()
	local group = G.group("carrot-slice")
	group:add(G.part(G.cylinder(0.34, 0.34, 0.1, 14), PALETTE.carrot500))
	group:add(G.part(G.cylinder(0.16, 0.16, 0.12, 10), 0xffc46b))
	group.rotation.x = 0.35
	return group
end

-- A little broccoli: stalk plus a lumpy floret head. Shared by projectiles and the forest zone.
function ProjectileRenderer.createMiniBroccoli(scale)
	local group = G.group("mini-broccoli")
	local stalk = G.part(G.cylinder(0.1, 0.14, 0.35, 6), 0x9bc53d)
	stalk.position.y = 0.17
	group:add(stalk)
	for _, b in {
		{ 0, 0.48, 0, 0.26, 0x3f8f2f },
		{ 0.17, 0.4, 0.05, 0.18, 0x2e6b22 },
		{ -0.15, 0.42, -0.06, 0.19, 0x3f8f2f },
		{ 0.02, 0.4, -0.18, 0.17, 0x2e6b22 },
	} do
		local blob = G.part(G.icosahedron(b[4]), b[5])
		blob.position:set(b[1], b[2], b[3])
		group:add(blob)
	end
	group.scale:setScalar(scale)
	return group
end

local function createPopcorn()
	local g = G.group("popcorn")
	for _, b in { { 0, 0, 0, 0.16 }, { 0.1, 0.06, 0.02, 0.11 }, { -0.08, 0.07, -0.05, 0.1 } } do
		local blob = G.part(G.icosahedron(b[4]), if b[4] > 0.12 then PALETTE.cream else 0xf3d98b)
		blob.position:set(b[1], b[2], b[3])
		g:add(blob)
	end
	return g
end

local function createZap()
	local g = G.group("et-zap")
	local bolt = G.part(G.capsule(0.1, 0.5), PALETTE.alienMint, { neon = true, castShadow = false })
	bolt.rotation.x = math.pi / 2
	g:add(bolt)
	local glow = G.part(G.capsule(0.2, 0.7), 0x4dd0e1, { neon = true, transparency = 0.65, castShadow = false })
	glow.rotation.x = math.pi / 2
	g:add(glow)
	return g
end

-- The ET Clonador's bolt: a mint core in a violet halo.
local function createCloneBolt()
	local g = G.group("clone-bolt")
	local core = G.part(G.octahedron(0.16), 0x7cfccf, { neon = true, castShadow = false })
	core.scale.z = 1.8
	g:add(core)
	local halo = G.part(G.octahedron(0.28), 0xb388ff, { neon = true, transparency = 0.6, castShadow = false })
	halo.scale.z = 1.6
	g:add(halo)
	return g
end

-- A slice of toast, spinning as it flies.
local function createToast()
	local g = G.group("toast")
	g:add(G.part(G.box(0.36, 0.36, 0.09), 0xd9a05b))
	g:add(G.part(G.box(0.26, 0.26, 0.1), 0xf3d98b))
	g.rotation:set(0.5, 0, 0.4)
	return g
end

local SCIENCE_PINK = 0xec407a

-- The ET Cientista's ray: a thin pink needle.
local function createScienceRay()
	local g = G.group("science-ray")
	local core = G.part(G.capsule(0.07, 0.7), 0xffffff, { neon = true, castShadow = false })
	core.rotation.x = math.pi / 2
	g:add(core)
	local glow = G.part(G.capsule(0.16, 0.8), SCIENCE_PINK, { neon = true, transparency = 0.45, castShadow = false })
	glow.rotation.x = math.pi / 2
	g:add(glow)
	return g
end

-- The shrink beam: a fat pink ball of rings, as wide as what it hits.
local function createShrinkBeam(projectile)
	local g = G.group("shrink-beam")
	local r = projectile.radius
	g:add(G.part(G.icosahedron(r * 0.75), SCIENCE_PINK, { neon = true, transparency = 0.45, castShadow = false }))
	for _, l in { { 1, 0.25 }, { 0.7, -0.1 }, { 0.45, -0.45 } } do
		local loop = G.part(G.torus(r * l[1], 0.05, 5, 12), 0xffffff, { neon = true, transparency = 0.1, castShadow = false })
		loop.position.z = l[2]
		g:add(loop)
	end
	return g
end

local function createTractorBeam()
	local g = G.group("tractor-beam")
	for i = 0, 2 do
		local ring = G.part(G.torus(0.25 + i * 0.08, 0.04, 6, 10), PALETTE.alienMint, { neon = true, transparency = 0.3, castShadow = false })
		ring.position.z = -i * 0.3
		g:add(ring)
	end
	return g
end

-- Pimenta's flame: a hot core in a bigger, softer flame.
local function createFlame()
	local g = G.group("pepper-flame")
	local core = G.part(G.cone(0.16, 0.5, 6), 0xffe082, { neon = true, castShadow = false })
	core.rotation.x = -math.pi / 2
	g:add(core)
	local outer = G.part(G.cone(0.3, 0.8, 6), 0xff5722, { neon = true, transparency = 0.4, castShadow = false })
	outer.rotation.x = -math.pi / 2
	outer.position.z = 0.05
	g:add(outer)
	return g
end

-- Pimenta's super: a bottle of hot sauce, flames on the label.
local function createSauceBottle()
	local g = G.group("pepper-bottle")
	g:add(G.part(G.cylinder(0.17, 0.2, 0.42, 8), 0xd32f2f))
	local neck = G.part(G.cylinder(0.07, 0.12, 0.2, 6), 0xd32f2f)
	neck.position.y = 0.3
	g:add(neck)
	local cap = G.part(G.cylinder(0.09, 0.09, 0.08, 6), 0x2e7d32)
	cap.position.y = 0.43
	g:add(cap)
	g:add(G.part(G.cylinder(0.18, 0.2, 0.18, 8), 0xffc928))
	g.rotation:set(0.6, 0, 0.4)
	return g
end

-- Alho's clove: a fat cream wedge with a purple streak.
local function createClove()
	local g = G.group("garlic-clove")
	local clove = G.part(G.sphere(0.2), 0xf5f0e1)
	clove.scale:set(0.8, 1.25, 0.65)
	g:add(clove)
	local tip = G.part(G.cone(0.07, 0.16, 5), 0xd7ccc8)
	tip.position.y = 0.27
	g:add(tip)
	local streak = G.part(G.box(0.03, 0.3, 0.14), 0xb39ddb)
	streak.position.x = 0.1
	g:add(streak)
	g.rotation:set(0.5, 0, 0.5)
	return g
end

local function createGeneric(projectile)
	local g = G.group("generic")
	g:add(G.part(G.sphere(0.22), Util.lerpHex(G.TEAM_COLORS[projectile.team] or 0xffffff, 0xffffff, 0.35)))
	return g
end

-- Scarecrow shot: a fat sunflower seed, striped.
local function createSeed()
	local g = G.group("scarecrow-seed")
	local seed = G.part(G.sphere(0.2), 0x3e2f22)
	seed.scale:set(0.7, 0.6, 1.3)
	g:add(seed)
	g:add(G.part(G.box(0.05, 0.13, 0.5), 0xf5f0e1))
	return g
end

local HAY = 0xe6c15a
local HAY_DARK = 0xb8902e
local TWINE = 0x8d6e63
local WATER = 0x4fc3f7
local SOIL = 0x6d4c41

-- A round hay bale lying on its side, as wide as the projectile: it rolls along the ground (the
-- renderer spins `userData.roller` by the distance traveled). The Enfardadeira's bale and giant roll.
-- The TS twine bands are tori around the barrel; here a thin cylinder a hair wider than it (one Part).
local function createHayRoll(projectile, length)
	local r = projectile.radius
	local g = G.group(projectile.kind)
	local roller = G.group()
	g:add(roller)
	-- Cylinder axis along X: perpendicular to the direction it rolls (+Z).
	local body = G.part(G.cylinder(1, 1, 1, 12), HAY)
	body.scale:set(r, length * r, r)
	body.rotation.z = math.pi / 2
	roller:add(body)
	for _, side in { -1, 1 } do
		local face = G.part(G.circle(0.82), HAY_DARK)
		face.scale:setScalar(r)
		face.position.x = (side * length * r) / 2 + side * 0.01
		face.rotation.y = (side * math.pi) / 2
		roller:add(face)
		local core = G.part(G.circle(0.4), 0xf3d98b)
		core.scale:setScalar(r)
		core.position.x = (side * length * r) / 2 + side * 0.02
		core.rotation.y = (side * math.pi) / 2
		roller:add(core)
		local band = G.part(G.cylinder(1.03, 1.03, 0.07, 12), TWINE)
		band.scale:set(r, 1, r)
		band.position.x = side * length * r * 0.25
		band.rotation.z = math.pi / 2
		roller:add(band)
	end
	-- Straw poking out all around.
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2 + 0.3
		local straw = G.part(G.box(0.03, 0.03, 0.3), if i % 2 == 1 then HAY else 0xf3d98b)
		straw.scale.z = 0.8 + r
		straw.position:set(((i % 3) - 1) * length * r * 0.3, math.cos(a) * r, math.sin(a) * r)
		straw.rotation.x = -a
		straw.rotation.y = 0.5 * ((i % 2) * 2 - 1)
		roller:add(straw)
	end
	g.userData.roller = roller
	return g
end

-- The Irrigador's jet: a fat drop of water with a splashy glow.
local function createWaterJet()
	local g = G.group("water-jet")
	local core = G.part(G.capsule(0.11, 0.38), 0xe1f5fe, { neon = true, castShadow = false })
	core.rotation.x = math.pi / 2
	g:add(core)
	local glow = G.part(G.capsule(0.2, 0.5), WATER, { neon = true, transparency = 0.45, castShadow = false })
	glow.rotation.x = math.pi / 2
	g:add(glow)
	return g
end

-- The Irrigador's super in the air: a garden sprinkler (spike, body and a spray arm).
local function createSprinklerHead()
	local g = G.group("sprinkler-head")
	local body = G.part(G.cylinder(0.16, 0.2, 0.22, 8), 0xffc928)
	local spike = G.part(G.cone(0.07, 0.3, 5), PALETTE.robotSteel)
	spike.position.y = -0.25
	spike.rotation.x = math.pi
	local arm = G.part(G.box(0.55, 0.06, 0.06), PALETTE.robotSteel)
	arm.position.y = 0.15
	local nozzle = G.part(G.sphere(0.06), WATER)
	nozzle.position:set(0.28, 0.15, 0)
	g:add(body, spike, arm, nozzle)
	return g
end

-- The Semeadeira's seed mine: a striped seed while it flies; once planted, a mound of soil with a
-- sprout (and a ring in the thrower's team color, so everyone can read whose it is). The sprout
-- grows and its bulb throbs once the mine is armed. The TS ring is a RingGeometry around the
-- mound; here a team-colored disc just under it (one Part instead of a ring of them).
local function createSeedMine(projectile)
	local g = G.group("seed-mine")
	local seed = G.group()
	local shell = G.part(G.sphere(0.17), 0x8d6e63)
	shell.scale:set(0.8, 0.7, 1.25)
	local stripe = G.part(G.box(0.05, 0.2, 0.36), PALETTE.carrot500)
	stripe.position.y = 0.05
	seed:add(shell, stripe)
	g:add(seed)

	local planted = G.group()
	local ring = G.part(G.circle(0.56), G.TEAM_COLORS[projectile.team] or 0xffffff, { transparency = 0.15, castShadow = false })
	ring.rotation.x = -math.pi / 2
	ring.position.y = 0.015
	planted:add(ring)
	local mound = G.part(G.circle(0.42), SOIL, { transparency = 0.1, castShadow = false })
	mound.rotation.x = -math.pi / 2
	mound.position.y = 0.03
	planted:add(mound)
	local sprout = G.group()
	local stem = G.part(G.cylinder(0.035, 0.05, 0.4, 5), PALETTE.leaf500)
	stem.position.y = 0.2
	sprout:add(stem)
	for _, side in { -1, 1 } do
		local leaf = G.part(G.sphere(0.13), 0x7cb342)
		leaf.scale:set(1.3, 0.35, 0.7)
		leaf.position:set(side * 0.13, 0.33, 0)
		leaf.rotation.z = side * 0.5
		sprout:add(leaf)
	end
	local bulb = G.part(G.icosahedron(0.15), PALETTE.carrot500)
	bulb.position.y = 0.45
	sprout:add(bulb)
	planted:add(sprout)
	planted.visible = false
	g:add(planted)
	g.userData.mine = { seed = seed, planted = planted, sprout = sprout, bulb = bulb }
	return g
end

-- A planted mine: small sprout while it arms, full-grown with a throbbing bulb once it can go off.
local function poseMine(parts, armed, time, phase)
	parts.seed.visible = false
	parts.planted.visible = true
	local target = if armed then 1 else 0.35
	local grown = parts.sprout.scale.x + (target - parts.sprout.scale.x) * 0.2
	parts.sprout.scale:setScalar(grown)
	parts.sprout.rotation.z = math.sin(time * 3 + phase) * 0.12
	parts.bulb.scale:setScalar(if armed then 1 + math.sin(time * 8 + phase) * 0.18 else 0.7)
end

-- projectiles.ts imports mineArmed from the sim; the same rule here if the sim cannot be loaded.
local function mineArmed(p)
	local S = Util.sim()
	if S and S.mineArmed then
		return S.mineArmed(p)
	end
	local tickRate = Util.simConst("TICK_RATE", 30)
	return p.parked == true and p.mine ~= nil and p.mineTicks >= math.floor(p.mine.armSeconds * tickRate + 0.5)
end

local function lowerChildren(g)
	for _, c in g.children do
		c.position.y -= 0.3
	end
	return g
end

local BUILDERS = {
	["carrot-shot"] = createCarrotShot,
	["carrot-slice"] = createCarrotSlice,
	["broccoli-floret"] = function()
		return lowerChildren(ProjectileRenderer.createMiniBroccoli(0.9))
	end,
	["broccoli-seed"] = function()
		return lowerChildren(ProjectileRenderer.createMiniBroccoli(1.5))
	end,
	popcorn = createPopcorn,
	["et-zap"] = createZap,
	["tractor-beam"] = createTractorBeam,
	["scarecrow-seed"] = createSeed,
	["pepper-flame"] = createFlame,
	["pepper-bottle"] = createSauceBottle,
	["garlic-clove"] = createClove,
	["clone-bolt"] = createCloneBolt,
	["science-ray"] = createScienceRay,
	toast = createToast,
	["shrink-beam"] = createShrinkBeam,
	["hay-bale"] = function(p)
		return createHayRoll(p, 1.3)
	end,
	["hay-roll"] = function(p)
		return createHayRoll(p, 1.5)
	end,
	["water-jet"] = createWaterJet,
	["sprinkler-head"] = createSprinklerHead,
	["seed-mine"] = createSeedMine,
	generic = createGeneric,
}

-- Models that look the same can share a pool.
local function lookKey(p)
	if p.kind == "generic" or p.kind == "seed-mine" then
		return p.kind .. ":" .. tostring(p.team)
	elseif p.kind == "shrink-beam" or p.kind == "hay-bale" or p.kind == "hay-roll" then
		return string.format("%s:%.3f", p.kind, p.radius)
	end
	return p.kind
end

---------------------------------------------------------------- renderer

function ProjectileRenderer.new(parent)
	local folder = Instance.new("Folder")
	folder.Name = "Projectiles"
	folder.Parent = parent
	return setmetatable({
		folder = folder,
		anchor = Util.anchor(folder, "ShadowAnchor"),
		views = {},
		pools = {},
		shadowPool = {},
	}, ProjectileRenderer)
end

function ProjectileRenderer:acquire(p)
	local key = lookKey(p)
	local pool = self.pools[key]
	local object = pool and table.remove(pool)
	if object then
		object.visible = true
		local r = object.userData.rotation
		object.rotation:set(r.x, r.y, r.z)
		local mine = object.userData.mine
		if mine then
			-- Back to a seed in the air.
			mine.seed.visible = true
			mine.planted.visible = false
			mine.sprout.scale:setScalar(1)
		end
	else
		object = (BUILDERS[p.kind] or createGeneric)(p)
		object.userData.rotation = object.rotation:clone()
		object.userData.key = key
		G.mount(object, self.folder)
	end
	return object
end

function ProjectileRenderer:release(view)
	local object = view.object
	object.visible = false
	G.render(object, IDENTITY, SCALE)
	local key = object.userData.key
	self.pools[key] = self.pools[key] or {}
	table.insert(self.pools[key], object)
	if view.shadow then
		view.shadow.Visible = false
		table.insert(self.shadowPool, view.shadow)
	end
end

-- Call right before each sim step so positions can be interpolated.
function ProjectileRenderer:snapshot(world)
	for _, p in world.projectiles do
		local view = self.views[p.id]
		if view then
			-- From where it is drawn now (smooth under network jitter).
			view.prevX = view.shownX or p.pos.x
			view.prevY = view.shownY or p.pos.y
			view.prevTraveled = view.shownTraveled or p.traveled
		end
	end
end

function ProjectileRenderer:sync(world, alpha, time)
	local alive = {}
	for _, p in world.projectiles do
		alive[p.id] = true
		local view = self.views[p.id]
		if not view then
			local shadow
			if p.lob then
				shadow = table.remove(self.shadowPool) or Util.flat(self.anchor, 0x000000, 0.7)
				shadow.Visible = true
			end
			-- New projectiles interpolate from their spawn point (traveled 0).
			local s = math.sqrt(p.vel.x * p.vel.x + p.vel.y * p.vel.y)
			if s == 0 then
				s = 1
			end
			view = {
				object = self:acquire(p),
				shadow = shadow,
				prevX = p.pos.x - (p.vel.x / s) * p.traveled,
				prevY = p.pos.y - (p.vel.y / s) * p.traveled,
				prevTraveled = 0,
			}
			self.views[p.id] = view
		end
		-- Predicted shots (negative ids, online) are moved every frame: draw them where they are.
		local a = if p.id < 0 then 1 else alpha
		local x = view.prevX + (p.pos.x - view.prevX) * a
		local z = view.prevY + (p.pos.y - view.prevY) * a
		view.shownX, view.shownY = x, z
		view.shownTraveled = view.prevTraveled + (p.traveled - view.prevTraveled) * a
		local object = view.object
		local mine = object.userData.mine
		local roller = object.userData.roller
		if p.parked and mine then
			-- A mine on the ground: no more arc, no more shadow.
			object.position:set(x, 0, z)
			object.rotation:set(0, p.id * 1.7, 0)
			if view.shadow then
				view.shadow.Visible = false
			end
			poseMine(mine, mineArmed(p), time, p.id)
		elseif roller then
			-- Rolls along the ground: sits on it and turns by the distance covered.
			object.position:set(x, p.radius, z)
			object.rotation.y = math.atan2(p.vel.x, p.vel.y)
			roller.rotation.x = view.shownTraveled / p.radius
		elseif p.lob then
			-- Parabolic arc: peak height grows with throw distance.
			local traveled = view.prevTraveled + (p.traveled - view.prevTraveled) * a
			local k = if p.range > 0 then math.min(1, traveled / p.range) else 1
			local peak = 1.2 + p.range * 0.35
			object.position:set(x, HEIGHT + math.sin(k * math.pi) * peak - k * (HEIGHT - 0.2), z)
			object.rotation:set(time * 9, time * 5, 0)
			if view.shadow then
				Util.placeFlat(view.shadow, x, 0.03, z, 0.35 * (0.6 + 0.4 * (1 - math.sin(k * math.pi))))
			end
		else
			object.position:set(x, HEIGHT, z)
			object.rotation.y = if p.kind == "carrot-slice" then time * 18 else math.atan2(p.vel.x, p.vel.y)
			if p.kind == "popcorn" then
				object.rotation.x = time * 12 + p.id
			end
		end
		G.render(object, IDENTITY, SCALE)
	end
	for id, view in self.views do
		if not alive[id] then
			self:release(view)
			self.views[id] = nil
		end
	end
end

function ProjectileRenderer:destroy()
	self.folder:Destroy()
	table.clear(self.views)
	table.clear(self.pools)
	table.clear(self.shadowPool)
end

return ProjectileRenderer
