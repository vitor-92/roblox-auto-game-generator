--!nocheck
-- Port of packages/client/src/models/units.ts
--
-- Colheita (MOBA) units: Brotinho (minion), Espantalho (tower) and Horta Mãe (base).
-- Team colors are baked in so lanes read at a glance.
--
-- Callable table: `require(script)(G, P)` returns UNIT_MODELS, { [unitId] = function(team) -> model }
-- (sprout, scarecrow, mother-plant, plus the jungle creatures and the toast turret, like the TS
-- UNIT_MODELS); `.UNIT_DEBRIS` is the debris palette by unit id.
-- Approximation: the mound of the Horta Mãe is a hemisphere in TS; here a full flattened sphere
-- (its lower half under the ground).

local M = {}

local jungle = require(script.Parent.jungle)
local turret = require(script.Parent["toast-turret"])

local LEAF = 0x7cb342
local LEAF_DARK = 0x4f8a2b
local SEED = 0xc5e17a
local WOOD = 0x8d6e4a
local WOOD_DARK = 0x6d4c30
local STRAW = 0xe6c15a
local STRAW_DARK = 0xc9a23e
local BURLAP = 0xd7b98a
local SOIL = 0x6b4a2e

M.UNIT_DEBRIS = {
	sprout = { SEED, LEAF, LEAF_DARK },
	scarecrow = { STRAW, BURLAP, WOOD },
	["mother-plant"] = { LEAF, SOIL, 0xfff3a0 },
	worm = jungle.JUNGLE_DEBRIS.worm,
	crow = jungle.JUNGLE_DEBRIS.crow,
	["slug-queen"] = jungle.JUNGLE_DEBRIS["slug-queen"],
	["toast-turret"] = turret.TOAST_TURRET_DEBRIS,
}

-- new THREE.Color(a).lerp(new THREE.Color(b), t).getHex(), in Three's linear working space.
local function toLinear(c)
	c /= 255
	return if c < 0.04045 then c * 0.0773993808 else (c * 0.9478672986 + 0.0521327014) ^ 2.4
end
local function toSrgb(c)
	return if c < 0.0031308 then c * 12.92 else 1.055 * c ^ 0.41666 - 0.055
end
local function lerpHex(a, b, t)
	local out = 0
	for _, shift in { 16, 8, 0 } do
		local ca = toLinear(bit32.band(bit32.rshift(a, shift), 255))
		local cb = toLinear(bit32.band(bit32.rshift(b, shift), 255))
		local v = math.floor(math.clamp(toSrgb(ca + (cb - ca) * t) * 255, 0, 255) + 0.5)
		out = out * 256 + v
	end
	return out
end

local function build(G, P)
	local PALETTE = G.PALETTE
	local TEAM_COLORS = G.TEAM_COLORS

	-- Brotinho: a knee-high seedling with two leaves, angry eyes and a team bandana.
	local function createSprout(team)
		local root = G.group("sprout")
		local body = G.group()
		root:add(body)

		local bulb = G.part(G.sphere(0.38), SEED)
		bulb.scale:set(1, 1.1, 0.95)
		bulb.position.y = 0.52
		body:add(bulb)
		local band = G.part(G.torus(0.36, 0.06, 6, 16), TEAM_COLORS[team])
		band.rotation.x = math.pi / 2
		band.position.y = 0.68
		body:add(band)
		for _, side in { -1, 1 } do
			local e = P.eye(0.09, { pupilScale = 0.55 })
			e.position:set(side * 0.14, 0.58, 0.31)
			body:add(e)
			local b = P.brow(0.14, side * 0.35)
			b.position:set(side * 0.14, 0.7, 0.36)
			body:add(b)
		end
		local stem = G.part(G.cylinder(0.04, 0.05, 0.3, 5), LEAF_DARK)
		stem.position.y = 1.02
		body:add(stem)
		local leaves = {}
		for _, side in { -1, 1 } do
			local leaf = G.part(G.sphere(0.2), LEAF)
			leaf.scale:set(1, 0.3, 0.55)
			leaf.position:set(side * 0.2, 1.14, 0)
			leaf.rotation.z = side * 0.5
			body:add(leaf)
			table.insert(leaves, leaf)
		end
		local feet = {}
		for _, side in { -1, 1 } do
			local foot = G.part(G.sphere(0.1), LEAF_DARK)
			foot.scale:set(1, 0.6, 1.3)
			foot.position:set(side * 0.15, 0.06, 0.04)
			root:add(foot)
			table.insert(feet, foot)
		end

		local function animate(state)
			local t = state.time
			local step = if state.moving then math.sin(t * 14) else 0
			body.position.y = math.abs(step) * 0.08
			feet[1].position.z = 0.04 + step * 0.1
			feet[2].position.z = 0.04 - step * 0.1
			for idx, leaf in leaves do
				local i = idx - 1
				leaf.rotation.z = (if i ~= 0 then 1 else -1) * (0.5 + math.sin(t * 6 + i) * 0.15)
			end
			-- Bite: lean forward.
			body.rotation.x = if state.attackAge < 0.25 then math.sin((state.attackAge / 0.25) * math.pi) * 0.5 else 0
		end

		return { root = root, animate = animate }
	end

	-- Espantalho: a straw-hatted scarecrow on a post, arms out, shirt in team colors. Shoots seeds.
	local function createScarecrow(team)
		local root = G.group("scarecrow")
		local color = TEAM_COLORS[team]

		-- Stone ring at the base, like the towers in the map atlas.
		local ring = G.part(G.cylinder(0.95, 1.05, 0.35, 10), 0x9e9e9e)
		ring.position.y = 0.17
		root:add(ring)
		local soil = G.part(G.cylinder(0.75, 0.75, 0.38, 10), SOIL)
		soil.position.y = 0.2
		root:add(soil)
		local post = G.part(G.cylinder(0.1, 0.12, 2.6, 6), WOOD)
		post.position.y = 1.5
		root:add(post)

		local upper = G.group()
		upper.position.y = 2.2
		root:add(upper)
		local shirt = G.part(G.box(0.75, 0.75, 0.42), color, { flat = true })
		upper:add(shirt)
		local patch = G.part(G.box(0.2, 0.2, 0.02), PALETTE.cream)
		patch.position:set(0.16, -0.12, 0.22)
		patch.rotation.z = 0.3
		upper:add(patch)
		local arms = G.group()
		upper:add(arms)
		local bar = G.part(G.cylinder(0.07, 0.07, 1.9, 6), WOOD_DARK)
		bar.rotation.z = math.pi / 2
		bar.position.y = 0.15
		arms:add(bar)
		for _, side in { -1, 1 } do
			local sleeve = G.part(G.cylinder(0.16, 0.13, 0.55, 6), color)
			sleeve.rotation.z = math.pi / 2
			sleeve.position:set(side * 0.6, 0.15, 0)
			arms:add(sleeve)
			for i = 0, 2 do
				local straw = G.part(G.cone(0.05, 0.3, 4), STRAW)
				straw.rotation.z = side * (math.pi / 2 + (i - 1) * 0.35)
				straw.position:set(side * 0.98, 0.15 + (i - 1) * 0.05, 0)
				arms:add(straw)
			end
		end

		local head = G.group()
		head.position.y = 0.72
		upper:add(head)
		local sack = G.part(G.sphere(0.36), BURLAP)
		sack.scale:set(1, 1.05, 0.95)
		head:add(sack)
		-- Button eyes and a stitched grin.
		for _, side in { -1, 1 } do
			local button = G.part(G.cylinder(0.07, 0.07, 0.04, 8), PALETTE.outline)
			button.rotation.x = math.pi / 2
			button.position:set(side * 0.13, 0.06, 0.33)
			head:add(button)
		end
		for i = -2, 2 do
			local stitch = G.part(G.box(0.02, 0.09, 0.02), PALETTE.outline)
			stitch.position:set(i * 0.06, -0.14 + math.abs(i) * 0.02, 0.33)
			head:add(stitch)
		end
		local brim = G.part(G.cylinder(0.62, 0.62, 0.05, 14), STRAW_DARK)
		brim.position.y = 0.26
		head:add(brim)
		local crown = G.part(G.cylinder(0.28, 0.34, 0.32, 10), STRAW)
		crown.position.y = 0.44
		head:add(crown)
		local hatBand = G.part(G.cylinder(0.345, 0.345, 0.08, 10), color)
		hatBand.position.y = 0.32
		head:add(hatBand)

		-- A crow perched on the bar, for character.
		local crow = G.group()
		crow.position:set(-0.85, 0.3, 0)
		arms:add(crow)
		local crowBody = G.part(G.sphere(0.12), 0x263238)
		crowBody.scale:set(1, 0.9, 1.4)
		crow:add(crowBody)
		local beak = G.part(G.cone(0.04, 0.12, 4), PALETTE.superGold)
		beak.rotation.x = math.pi / 2
		beak.position:set(0, 0.03, 0.18)
		crow:add(beak)

		local function animate(state)
			local t = state.time
			-- Swings toward the target when it fires (the whole root turns to face it).
			local kick = if state.attackAge < 0.3 then math.sin((state.attackAge / 0.3) * math.pi) else 0
			upper.rotation.x = kick * 0.25
			arms.rotation.z = math.sin(t * 1.5) * 0.06
			head.rotation.z = math.sin(t * 0.9) * 0.08
			crow.position.y = 0.3 + math.abs(math.sin(t * 5)) * 0.04
		end

		return { root = root, animate = animate }
	end

	-- Horta Mãe: a giant flower bud in team colors on a mound of soil, glowing at the heart.
	local function createMotherPlant(team)
		local root = G.group("mother-plant")
		local color = TEAM_COLORS[team]
		local light = lerpHex(color, 0xffffff, 0.45)

		local mound = G.part(G.sphere(2.1), SOIL)
		mound.scale.y = 0.35
		root:add(mound)
		-- Little fence of leaves around the mound.
		for i = 0, 9 do
			local a = (i / 10) * math.pi * 2
			local leaf = G.part(G.sphere(0.55), if i % 2 == 1 then LEAF else LEAF_DARK)
			leaf.scale:set(1, 0.35, 0.55)
			leaf.position:set(math.cos(a) * 1.9, 0.25, math.sin(a) * 1.9)
			leaf.rotation:set(0, -a, 0.45)
			root:add(leaf)
		end

		local flower = G.group()
		flower.position.y = 0.6
		root:add(flower)
		for ring = 0, 1 do
			local count = if ring == 1 then 6 else 8
			for i = 0, count - 1 do
				local a = (i / count) * math.pi * 2 + ring * 0.4
				local r = if ring == 1 then 0.7 else 0.9
				local petal = G.part(G.sphere(r):translate(0, r, 0), if ring == 1 then light else color)
				petal.scale:set(0.55, 1, 0.3)
				local d = if ring == 1 then 0.35 else 0.6
				petal.position:set(math.cos(a) * d, 0, math.sin(a) * d)
				-- rotation.set(0, -a + PI/2, 0) then rotateX(tilt): a local rotation after the Euler.
				petal.quaternion = CFrame.Angles(0, -a + math.pi / 2, 0) * CFrame.Angles(if ring == 1 then 0.35 else 0.75, 0, 0)
				flower:add(petal)
			end
		end
		-- Unlit (MeshBasicMaterial) heart -> neon.
		local heart = G.part(G.sphere(0.45), 0xfff3a0, { neon = true })
		heart.position.y = 0.75
		flower:add(heart)
		-- Sprout emblem growing out of the heart (the team banner icon in the atlas).
		local sprout = G.part(G.cylinder(0.05, 0.06, 0.6, 5), LEAF_DARK)
		sprout.position.y = 1.2
		flower:add(sprout)
		for _, side in { -1, 1 } do
			local leaf = G.part(G.sphere(0.25), LEAF)
			leaf.scale:set(1, 0.3, 0.55)
			leaf.position:set(side * 0.22, 1.45, 0)
			leaf.rotation.z = side * 0.5
			flower:add(leaf)
		end

		local function animate(state)
			local t = state.time
			local breathe = 1 + math.sin(t * 1.6) * 0.03
			flower.scale:set(breathe, 1 + math.sin(t * 1.6 + 1) * 0.04, breathe)
			flower.rotation.y = t * 0.15
			local pulse = if state.attackAge < 0.3 then 1 - state.attackAge / 0.3 else 0
			heart.scale:setScalar(1 + pulse * 0.4)
		end

		return { root = root, animate = animate }
	end

	local jungleModels = jungle(G, P)
	-- Thin wrapper so units share one entry point with heroes.
	return {
		sprout = createSprout,
		scarecrow = createScarecrow,
		["mother-plant"] = createMotherPlant,
		worm = function(_team)
			return jungleModels.worm()
		end,
		crow = function(_team)
			return jungleModels.crow()
		end,
		["slug-queen"] = function(_team)
			return jungleModels["slug-queen"]()
		end,
		["toast-turret"] = function(team)
			return turret(G, P, team)
		end,
	}
end

return setmetatable(M, {
	__call = function(_, G, P)
		return build(G, P)
	end,
})
