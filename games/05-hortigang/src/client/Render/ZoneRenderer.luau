--!nocheck
-- Port of packages/client/src/render/zones.ts: mirrors `world.zones` (broccoli forest, burning
-- hot sauce, cloud of tears, healing rain): pop in, pulse, shrink away at the end.
--
--   local zones = ZoneRenderer.new(folder)
--   zones:sync(world, time)   -- every frame
--   zones:destroy()
--
-- Disk and edge are flat CylinderHandleAdornments; the props are a Scene3 tree per zone.
-- Views are pooled per kind and re-laid out for the next zone.
local G = require(script.Parent.Scene3)
local Util = require(script.Parent.Util)
local ProjectileRenderer = require(script.Parent.ProjectileRenderer)

local ZoneRenderer = {}
ZoneRenderer.__index = ZoneRenderer

local SCALE = Util.SCALE
local IDENTITY = CFrame.new()
local POP_SECONDS = 0.25
local FADE_SECONDS = 0.6

-- Deterministic pseudo-random in [0, 1) from integers, so a zone looks the same every frame.
local function hash(a, b)
	local x = math.sin(a * 127.1 + b * 311.7) * 43758.5453
	return x - math.floor(x)
end

local FLAME_COLORS = { 0xff5722, 0xff9800, 0xffc928 }
local TEAR_COLORS = { 0xe1f5fe, 0xb3e5fc, 0xf3e5f5 }

local KINDS = {}

-- A crowd of mini broccolis: an outer ring plus a few inside.
KINDS["broccoli-forest"] = {
	fill = 0x2e6b22,
	flicker = false,
	build = function(root)
		local sprouts = {}
		for i = 1, 18 do
			local s = ProjectileRenderer.createMiniBroccoli(1)
			root:add(s)
			sprouts[i] = s
		end
		return sprouts
	end,
	layout = function(zone, sprouts)
		local outer = 12
		for idx, sprout in sprouts do
			local i = idx - 1
			local inside = i >= outer
			local angle = if inside then hash(zone.id, i) * math.pi * 2 else i / outer * math.pi * 2 + hash(zone.id, i) * 0.3
			local r = if inside then zone.radius * (0.2 + hash(i, zone.id) * 0.5) else zone.radius * (0.78 + hash(i, i) * 0.12)
			sprout.position:set(math.cos(angle) * r, 0, math.sin(angle) * r)
			sprout.rotation:set((hash(i, 3) - 0.5) * 0.4, hash(i, 7) * math.pi * 2, (hash(i, 5) - 0.5) * 0.4)
			sprout.userData.baseScale = 0.9 + hash(zone.id + 1, i) * 0.7
			sprout.userData.delay = hash(zone.id, i + 50) * 0.15
		end
	end,
}

-- Burning ground (the Pimenta's hot sauce): a crowd of flames.
KINDS["pepper-fire"] = {
	fill = 0xbf360c,
	flicker = true,
	build = function(root)
		local flames = {}
		for i = 1, 16 do
			local flame = G.part(G.cone(0.22, 0.75, 5):translate(0, 0.375, 0), FLAME_COLORS[(i - 1) % 3 + 1], { neon = true, castShadow = false })
			root:add(flame)
			flames[i] = flame
		end
		return flames
	end,
	layout = function(zone, flames)
		for idx, flame in flames do
			local i = idx - 1
			local angle = hash(zone.id, i) * math.pi * 2
			local r = zone.radius * math.sqrt(0.05 + hash(i, zone.id) * 0.8)
			flame.position:set(math.cos(angle) * r, 0.03 + Util.FLAT_LIFT / SCALE, math.sin(angle) * r)
			flame.rotation:set(0, 0, 0)
			flame.userData.baseScale = 0.7 + hash(zone.id + 1, i) * 0.8
			flame.userData.delay = hash(zone.id, i + 50) * 0.2
			flame.userData.phase = hash(i, 11) * math.pi * 2
		end
	end,
}

-- Cloud of tears (the Cebola Ninja's super): bubbling puffs and falling drops.
KINDS["onion-tears"] = {
	fill = 0xce93d8,
	flicker = true,
	build = function(root)
		local puffs = {}
		for i = 1, 18 do
			local isDrop = (i - 1) % 3 == 2
			local mesh
			if isDrop then
				mesh = G.part(G.cone(0.1, 0.3, 5), 0x4fc3f7, { transparency = 0.05, castShadow = false })
			else
				mesh = G.part(G.icosahedron(0.3), TEAR_COLORS[(i - 1) % 3 + 1], { transparency = 0.3, castShadow = false })
			end
			mesh.userData.isDrop = isDrop
			root:add(mesh)
			puffs[i] = mesh
		end
		return puffs
	end,
	layout = function(zone, puffs)
		for idx, mesh in puffs do
			local i = idx - 1
			local angle = hash(zone.id, i) * math.pi * 2
			local r = zone.radius * math.sqrt(0.04 + hash(i, zone.id) * 0.8)
			local y = if mesh.userData.isDrop then 0.9 + hash(i, 4) * 0.5 else 0.3 + hash(i, 9) * 0.4
			mesh.position:set(math.cos(angle) * r, y, math.sin(angle) * r)
			mesh.rotation:set(0, 0, 0)
			mesh.userData.baseScale = 0.7 + hash(zone.id + 1, i) * 0.9
			mesh.userData.delay = hash(zone.id, i + 50) * 0.2
			mesh.userData.phase = hash(i, 11) * math.pi * 2
		end
	end,
}

-- Chuva Boa (the Robô Irrigador's super): muddy ground with the owner's team edge, a garden
-- sprinkler spinning in the middle and rain falling all over. The TS draws 18 cone drops in one
-- InstancedMesh; here 12 thin cylinders (one Part each, moved every frame).
local RAIN_DROPS = 12
local RAIN_HEIGHT = 2.6
local PUDDLES = 6
KINDS["sprinkler-rain"] = {
	fill = 0x5d4037,
	flicker = false,
	build = function(root)
		local props = {}
		-- Mud puddles.
		for i = 1, PUDDLES do
			local puddle = G.part(G.circle(1), 0x8d6e63, { transparency = 0.4, castShadow = false })
			puddle.rotation.x = -math.pi / 2
			root:add(puddle)
			props[i] = puddle
		end
		-- The sprinkler: a spike in the ground, a yellow body and a spinning arm with two nozzles.
		local sprinkler = G.group()
		local post = G.part(G.cylinder(0.06, 0.08, 0.5, 6), G.PALETTE.robotSteel)
		post.position.y = 0.25
		local body = G.part(G.cylinder(0.2, 0.24, 0.26, 8), 0xffc928)
		body.position.y = 0.6
		local arm = G.group()
		arm.position.y = 0.78
		arm:add(G.part(G.box(1.1, 0.07, 0.07), G.PALETTE.robotSteel))
		for _, side in { -1, 1 } do
			local nozzle = G.part(G.sphere(0.08), 0x4fc3f7)
			nozzle.position.x = side * 0.55
			arm:add(nozzle)
		end
		sprinkler:add(post, body, arm)
		sprinkler.userData.baseScale = 1
		sprinkler.userData.delay = 0
		root:add(sprinkler)
		table.insert(props, sprinkler)
		-- Rain: each drop falls on its own loop.
		local drops = {}
		for i = 1, RAIN_DROPS do
			local drop = G.part(G.cylinder(0.045, 0.045, 0.26, 4), 0x81d4fa, { transparency = 0.15, castShadow = false })
			root:add(drop)
			drops[i] = drop
		end
		return props, { arm = arm, drops = drops, spots = {} }
	end,
	layout = function(zone, props, extra)
		for i = 0, PUDDLES - 1 do
			local puddle = props[i + 1]
			local angle = hash(zone.id, i) * math.pi * 2
			local r = zone.radius * math.sqrt(0.1 + hash(i, zone.id) * 0.65)
			puddle.position:set(math.cos(angle) * r, 0.035 + Util.FLAT_LIFT / SCALE, math.sin(angle) * r)
			puddle.userData.baseScale = 0.35 + hash(zone.id + 2, i) * 0.4
			puddle.userData.delay = hash(zone.id, i + 30) * 0.2
		end
		for i = 0, RAIN_DROPS - 1 do
			local angle = hash(zone.id, i + 70) * math.pi * 2
			local r = zone.radius * math.sqrt(hash(i + 70, zone.id))
			extra.spots[i + 1] = { x = math.cos(angle) * r, z = math.sin(angle) * r, phase = hash(i, 71), speed = 0.9 + hash(i, 72) * 0.5 }
		end
	end,
	animate = function(extra, time)
		extra.arm.rotation.y = time * 5
		for i, drop in extra.drops do
			local spot = extra.spots[i]
			local fall = (time * spot.speed + spot.phase) % 1
			drop.position:set(spot.x, RAIN_HEIGHT * (1 - fall), spot.z)
		end
	end,
}

function ZoneRenderer.new(parent)
	local folder = Instance.new("Folder")
	folder.Name = "Zones"
	folder.Parent = parent
	return setmetatable({
		folder = folder,
		anchor = Util.anchor(folder, "ZoneAnchor"),
		views = {},
		pools = {},
	}, ZoneRenderer)
end

function ZoneRenderer:acquire(zone)
	local spec = KINDS[zone.kind] or KINDS["broccoli-forest"]
	local pool = self.pools[zone.kind]
	local view = pool and table.remove(pool)
	if not view then
		local root = G.group(zone.kind)
		local sprouts, extra = spec.build(root)
		G.mount(root, self.folder)
		view = {
			kind = zone.kind,
			root = root,
			sprouts = sprouts,
			extra = extra,
			animate = spec.animate,
			fill = Util.flat(self.anchor, spec.fill, 0.65),
			edge = Util.flat(self.anchor, 0xffffff, 0.15),
			flicker = spec.flicker,
		}
	end
	spec.layout(zone, view.sprouts, view.extra)
	view.settled = false
	view.root.visible = true
	view.root.position:set(zone.pos.x, 0, zone.pos.y)
	-- Readable danger area: solid team-colored edge, translucent fill (design/README.md).
	view.fill.Visible = true
	view.edge.Visible = true
	view.edge.Color3 = Util.color(G.TEAM_COLORS[zone.team] or 0xffffff)
	Util.placeFlat(view.fill, zone.pos.x, 0.025, zone.pos.y, zone.radius)
	Util.placeFlat(view.edge, zone.pos.x, 0.03, zone.pos.y, zone.radius, zone.radius * 0.94)
	return view
end

function ZoneRenderer:release(view)
	view.root.visible = false
	G.render(view.root, IDENTITY, SCALE)
	view.fill.Visible = false
	view.edge.Visible = false
	self.pools[view.kind] = self.pools[view.kind] or {}
	table.insert(self.pools[view.kind], view)
end

function ZoneRenderer:sync(world, time)
	local alive = {}
	for _, zone in world.zones do
		alive[zone.id] = true
		local view = self.views[zone.id]
		if not view then
			view = self:acquire(zone)
			self.views[zone.id] = view
		end
		local tickRate = Util.simConst("TICK_RATE", 30)
		local age = (zone.totalTicks - zone.ticksLeft) / tickRate
		local left = zone.ticksLeft / tickRate
		local fade = math.min(1, left / FADE_SECONDS)
		local still = not view.flicker and not view.animate and fade >= 1
		for _, sprout in view.sprouts do
			local base = sprout.userData.baseScale
			local pop = math.min(1, math.max(0, (age - sprout.userData.delay) / POP_SECONDS))
			if pop < 1 then
				still = false
			end
			-- Overshoot on pop-in for a springy feel.
			local springy = if pop < 1 then pop * (1 + math.sin(pop * math.pi) * 0.4) else 1
			sprout.scale:setScalar(base * springy * fade)
			if view.flicker then
				local phase = sprout.userData.phase
				sprout.scale.y *= 1 + math.sin(time * 13 + phase) * 0.3
				sprout.rotation.z = math.sin(time * 9 + phase) * 0.18
			end
		end
		-- Extra animation every frame (a spinning sprinkler, falling drops).
		if view.animate then
			view.animate(view.extra, time)
		end
		-- A grown forest stands still: place it once more, then leave it until it fades.
		if not (still and view.settled) then
			G.render(view.root, IDENTITY, SCALE)
		end
		view.settled = still
		view.edge.Transparency = 1 - (0.6 + math.sin(time * 6) * 0.25)
		view.fill.Transparency = 1 - 0.35 * fade
	end
	for id, view in self.views do
		if not alive[id] then
			self:release(view)
			self.views[id] = nil
		end
	end
end

function ZoneRenderer:destroy()
	self.folder:Destroy()
	table.clear(self.views)
	table.clear(self.pools)
end

return ZoneRenderer
