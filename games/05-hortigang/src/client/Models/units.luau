--!nocheck
-- Colheita (MOBA) units: Brotinho (minion), Espantalho (tower) and Horta Mãe (base), in the blocky
-- toy style (docs/ART-STYLE.md; first ported from packages/client/src/models/units.ts).
-- Team colors are baked in so lanes read at a glance.
--
-- Callable table: `require(script)(G, P)` returns UNIT_MODELS, { [unitId] = function(team) -> model }
-- (sprout, scarecrow, mother-plant, plus the jungle creatures and the toast turret, like the TS
-- UNIT_MODELS); `.UNIT_DEBRIS` is the debris palette by unit id.

local M = {}

local jungle = require(script.Parent.jungle)
local turret = require(script.Parent["toast-turret"])

local LEAF = 0x5cbf3a
local LEAF_LIGHT = 0x93e04a
local LEAF_DARK = 0x3f8f2a
local SEED = 0xd4ec7e
local WOOD = 0xa8733f
local WOOD_DARK = 0x6d4c30
local STRAW = 0xf0cb5c
local STRAW_DARK = 0xc9a23e
local BURLAP = 0xdcbf8e
local SOIL = 0x6b4a2e
local STONE = 0xa7a9ad
local GLOW = 0xffe45c -- the Horta Mãe's glowing face
local PETAL = 0xffffff
local POLLEN = 0xffc928

M.UNIT_DEBRIS = {
	sprout = { SEED, LEAF, LEAF_DARK },
	scarecrow = { STRAW, BURLAP, WOOD },
	["mother-plant"] = { LEAF, WOOD, GLOW },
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

	-- A little flower: two crossed white boxes and a yellow middle, facing up.
	local function blossom(size)
		local g = G.group()
		g:add(G.part(G.merge(G.box(size, size * 0.2, size * 0.4), G.box(size * 0.4, size * 0.2, size)), PETAL, { flat = true }))
		local middle = G.part(G.box(size * 0.4, size * 0.24, size * 0.4), POLLEN, { flat = true })
		middle.position.y = 0.02
		g:add(middle)
		return g
	end

	-- Brotinho: a knee-high seed block with two leaves on a stem, an angry face and a team bandana.
	local function createSprout(team)
		local root = G.group("sprout")
		local body = G.group()
		body.rotation.x = -0.22
		root:add(body)

		local bulb = G.part(G.box(0.6, 0.64, 0.48), SEED, { flat = true })
		bulb.position.y = 0.44
		body:add(bulb)
		local band = G.part(G.box(0.64, 0.1, 0.52), TEAM_COLORS[team], { flat = true })
		band.position.y = 0.7
		body:add(band)
		for _, side in { -1, 1 } do
			local tail = G.part(G.box(0.08, 0.16, 0.04), TEAM_COLORS[team], { flat = true })
			tail.position:set(side * 0.06, 0.62, -0.28)
			tail.rotation.z = side * 0.4
			body:add(tail)
		end
		local face = P.faceKit({ width = 0.28, eye = 0.13, mood = "angry", mouth = "open", mouthY = -0.13 })
		face.position:set(0, 0.5, 0.24)
		body:add(face)
		local stem = G.part(G.box(0.08, 0.28, 0.08), LEAF_DARK, { flat = true })
		stem.position:set(0, 0.88, -0.12)
		body:add(stem)
		local leaves = {}
		for _, side in { 1, -1 } do
			local leaf = P.blockLeaf(0.18, 0.34, LEAF, 0.06)
			leaf.position:set(side * 0.02, 1.0, -0.12)
			leaf.rotation.z = -side * 0.7
			body:add(leaf)
			table.insert(leaves, leaf)
		end
		local feet = {}
		for _, side in { -1, 1 } do
			local foot = G.part(G.box(0.18, 0.12, 0.26), LEAF_DARK, { flat = true })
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
				leaf.rotation.z = (if i ~= 0 then 1 else -1) * (0.7 + math.sin(t * 6 + i) * 0.15)
			end
			-- Chin up so the face shows from the game camera; bite: lean forward.
			body.rotation.x = -0.22 + (if state.attackAge < 0.25 then math.sin((state.attackAge / 0.25) * math.pi) * 0.6 else 0)
		end

		return { root = root, animate = animate }
	end

	-- Espantalho: a straw-hatted scarecrow on a post, arms out, shirt in team colors. Shoots seeds.
	local function createScarecrow(team)
		local root = G.group("scarecrow")
		local color = TEAM_COLORS[team]

		-- Stone slab at the base with a bed of soil on it.
		local slab = G.part(G.box(1.8, 0.26, 1.8), STONE, { flat = true })
		slab.position.y = 0.13
		root:add(slab)
		local soil = G.part(G.box(1.4, 0.34, 1.4), SOIL, { flat = true })
		soil.position.y = 0.17
		root:add(soil)
		local post = G.part(G.box(0.2, 2.6, 0.2), WOOD, { flat = true })
		post.position.y = 1.5
		root:add(post)

		local upper = G.group()
		upper.position.y = 2.2
		root:add(upper)
		local shirt = G.part(G.box(0.8, 0.76, 0.46), color, { flat = true })
		upper:add(shirt)
		local patch = G.part(G.box(0.2, 0.2, 0.03), PALETTE.cream, { flat = true })
		patch.position:set(0.18, -0.12, 0.23)
		patch.rotation.z = 0.3
		upper:add(patch)
		local rope = G.part(G.box(0.84, 0.07, 0.5), STRAW_DARK, { flat = true })
		rope.position.y = -0.3
		upper:add(rope)
		-- Straw poking out under the shirt.
		for i, x in { -0.24, 0, 0.22 } do
			local straw = G.part(G.box(0.12, 0.2, 0.12), STRAW, { flat = true })
			straw.position:set(x, -0.44, 0.04)
			straw.rotation.z = (i - 2) * 0.3
			upper:add(straw)
		end
		local arms = G.group()
		upper:add(arms)
		local bar = G.part(G.box(1.9, 0.12, 0.12), WOOD_DARK, { flat = true })
		bar.position.y = 0.15
		arms:add(bar)
		for _, side in { -1, 1 } do
			local sleeve = G.part(G.box(0.52, 0.3, 0.32), color, { flat = true })
			sleeve.position:set(side * 0.62, 0.15, 0)
			arms:add(sleeve)
			for i = 0, 2 do
				local straw = G.part(G.box(0.28, 0.06, 0.06), STRAW, { flat = true })
				straw.rotation.z = side * (i - 1) * 0.4
				straw.position:set(side * 1.0, 0.15 + (i - 1) * 0.05, 0)
				arms:add(straw)
			end
		end

		local head = G.group()
		head.position.y = 0.72
		upper:add(head)
		local sack = G.part(G.box(0.62, 0.6, 0.56), BURLAP, { flat = true })
		head:add(sack)
		local tie = G.part(G.box(0.42, 0.08, 0.4), STRAW_DARK, { flat = true })
		tie.position.y = -0.3
		head:add(tie)
		-- Button eyes under stitched angry brows, and a stitched grin.
		for _, side in { -1, 1 } do
			local button = G.part(G.box(0.13, 0.13, 0.04), PALETTE.outline, { flat = true })
			button.position:set(side * 0.14, 0.04, 0.29)
			button.rotation.z = math.pi / 4
			head:add(button)
			local brow = G.part(G.box(0.18, 0.04, 0.03), PALETTE.outline, { flat = true })
			brow.position:set(side * 0.14, 0.17, 0.29)
			brow.rotation.z = side * 0.35
			head:add(brow)
		end
		for i = -2, 2 do
			local stitch = G.part(G.box(0.03, 0.1, 0.03), PALETTE.outline, { flat = true })
			stitch.position:set(i * 0.065, -0.14 + math.abs(i) * 0.025, 0.29)
			head:add(stitch)
		end
		local brim = G.part(G.box(1.1, 0.06, 1.0), STRAW_DARK, { flat = true })
		brim.position:set(0, 0.32, -0.04)
		head:add(brim)
		local crown = G.part(G.box(0.56, 0.3, 0.52), STRAW, { flat = true })
		crown.position:set(0, 0.5, -0.06)
		head:add(crown)
		local hatBand = G.part(G.box(0.58, 0.08, 0.54), color, { flat = true })
		hatBand.position:set(0, 0.4, -0.06)
		head:add(hatBand)

		-- A lantern hanging from the bar, for character (no animals in the game).
		local lantern = G.group()
		lantern.position:set(-0.85, 0.32, 0)
		arms:add(lantern)
		local hook = G.part(G.box(0.03, 0.12, 0.03), 0x37474f, { flat = true })
		hook.position:set(0, 0.06, 0)
		lantern:add(hook)
		local cage = G.part(G.box(0.16, 0.2, 0.16), 0x37474f, { flat = true })
		cage.position:set(0, -0.1, 0)
		lantern:add(cage)
		local glow = G.part(G.box(0.12, 0.14, 0.12), PALETTE.superGold, { neon = true })
		glow.position:set(0, -0.1, 0)
		lantern:add(glow)

		local function animate(state)
			local t = state.time
			-- Swings toward the target when it fires (the whole root turns to face it).
			local kick = if state.attackAge < 0.3 then math.sin((state.attackAge / 0.3) * math.pi) else 0
			upper.rotation.x = kick * 0.25
			arms.rotation.z = math.sin(t * 1.5) * 0.06
			head.rotation.z = math.sin(t * 0.9) * 0.08
			lantern.rotation.z = math.sin(t * 2.2) * 0.25
		end

		return { root = root, animate = animate }
	end

	-- Horta Mãe: a giant angry bulb in team colors in a wooden planter, glowing face, a crown of
	-- leaves with a flower on top, leaves spilling over the rim and dark vines curling out behind.
	local function createMotherPlant(team)
		local root = G.group("mother-plant")
		local color = TEAM_COLORS[team]
		local light = lerpHex(color, 0xffffff, 0.45)
		local vine = lerpHex(color, 0x1a1a1a, 0.45)

		-- Wooden planter: four walls, corner posts and the team badge on the front.
		local WALL_H = 0.8
		for _, w in { { 0, 1.68, 3.6, 0.24 }, { 0, -1.68, 3.6, 0.24 }, { 1.68, 0, 0.24, 3.2 }, { -1.68, 0, 0.24, 3.2 } } do
			local wall = G.part(G.box(w[3], WALL_H, w[4]), WOOD, { flat = true })
			wall.position:set(w[1], WALL_H / 2, w[2])
			root:add(wall)
		end
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				local corner = G.part(G.box(0.36, WALL_H + 0.12, 0.36), WOOD_DARK, { flat = true })
				corner.position:set(x * 1.7, (WALL_H + 0.12) / 2, z * 1.7)
				root:add(corner)
			end
		end
		local badge = P.shieldBadge(0.6, color, PALETTE.cream, LEAF_LIGHT)
		badge.position:set(0, 0.42, 1.81)
		root:add(badge)
		local soil = G.part(G.box(3.2, 0.1, 3.2), SOIL, { flat = true })
		soil.position.y = WALL_H - 0.04
		root:add(soil)

		-- Leaves spilling over the rim, leaning out.
		for i = 0, 7 do
			local a = (i + 0.5) / 8 * math.pi * 2
			local yaw = G.group()
			yaw.position:set(math.cos(a) * 1.35, WALL_H - 0.05, math.sin(a) * 1.35)
			yaw.rotation.y = math.pi / 2 - a
			local leaf = P.blockLeaf(0.56, 0.9, if i % 2 == 1 then LEAF else LEAF_DARK, 0.1)
			leaf.rotation.x = 0.75
			yaw:add(leaf)
			root:add(yaw)
		end
		-- Flowers among them.
		for _, f in { { -1.15, 1.25 }, { 1.3, 0.9 }, { 1.0, -1.3 } } do
			local flower = blossom(0.3)
			flower.position:set(f[1], WALL_H + 0.12, f[2])
			root:add(flower)
		end

		-- Dark vines curling up and out at the back and the sides (never in front of the face).
		for _, a in { -0.35, math.pi + 0.35, -1.15, -1.99 } do
			local c, s = math.cos(a), math.sin(a)
			local points = {
				G.v3(c * 1.0, WALL_H - 0.05, s * 1.0),
				G.v3(c * 1.45, 1.75, s * 1.45),
				G.v3(c * 2.0, 2.15, s * 2.0),
				G.v3(c * 2.35, 1.75, s * 2.35),
			}
			for k = 1, 3 do
				root:add(P.blockLimb(points[k], points[k + 1], 0.26 - k * 0.04, 0.26 - k * 0.04, vine))
			end
			local tipLeaf = P.blockLeaf(0.24, 0.36, LEAF_LIGHT, 0.06)
			tipLeaf.position:copy(points[3])
			tipLeaf.rotation.z = -c * 0.8
			root:add(tipLeaf)
		end

		-- The bulb: a big block in team colors with a paler top and chin, and the glowing angry face.
		local flower = G.group()
		flower.position.y = WALL_H
		root:add(flower)
		local bulb = G.part(G.box(1.5, 1.16, 1.36), color, { flat = true })
		bulb.position.y = 0.72
		local top = G.part(G.box(1.24, 0.14, 1.1), light, { flat = true })
		top.position.y = 1.36
		local chin = G.part(G.box(1.2, 0.16, 1.1), color, { flat = true })
		chin.position.y = 0.08
		flower:add(bulb, top, chin)
		-- Darker grooves between the lobes, on the front and the sides.
		local groove = lerpHex(color, 0x1a1a1a, 0.22)
		for _, g in { { -0.42, 0.69, 0 }, { 0.42, 0.69, 0 }, { 0.76, 0, math.pi / 2 }, { -0.76, 0, math.pi / 2 } } do
			local line = G.part(G.box(0.08, 1.0, 0.03), groove, { flat = true })
			line.position:set(g[1], 0.72, g[2])
			line.rotation.y = g[3]
			flower:add(line)
		end
		-- Unlit (MeshBasicMaterial) heart in TS -> neon: here the eyes and the mouth glow.
		local heart = G.group()
		heart.position:set(0, 0.74, 0.69)
		flower:add(heart)
		for _, side in { -1, 1 } do
			local eye = G.part(G.box(0.34, 0.18, 0.04), GLOW, { neon = true })
			eye.position:set(side * 0.33, 0.14, 0)
			eye.rotation.z = side * 0.32
			heart:add(eye)
		end
		local mouth = G.part(G.box(0.6, 0.2, 0.04), GLOW, { neon = true })
		mouth.position.y = -0.24
		heart:add(mouth)
		for _, x in { -0.16, 0.16 } do
			local fang = G.part(G.box(0.1, 0.1, 0.03), vine, { flat = true })
			fang.position:set(x, 0.06, 0.02)
			fang.rotation.z = math.pi / 4
			mouth:add(fang)
		end

		-- Crown of leaves on top with a flower on a stem: it turns slowly.
		local crown = G.group()
		crown.position.y = 1.42
		flower:add(crown)
		for i = 0, 5 do
			local a = (i / 6) * math.pi * 2 + 0.3
			local yaw = G.group()
			yaw.rotation.y = a
			local leaf = P.blockLeaf(0.34, 0.6, if i % 2 == 0 then LEAF_LIGHT else LEAF, 0.07)
			leaf.position.z = 0.22
			leaf.rotation.x = 1.0
			yaw:add(leaf)
			crown:add(yaw)
		end
		local stem = G.part(G.box(0.1, 0.5, 0.1), LEAF_DARK, { flat = true })
		stem.position.y = 0.25
		crown:add(stem)
		local bloom = blossom(0.36)
		bloom.position.y = 0.52
		crown:add(bloom)

		local function animate(state)
			local t = state.time
			local breathe = 1 + math.sin(t * 1.6) * 0.03
			flower.scale:set(breathe, 1 + math.sin(t * 1.6 + 1) * 0.04, breathe)
			crown.rotation.y = t * 0.15
			local pulse = if state.attackAge < 0.3 then 1 - state.attackAge / 0.3 else 0
			heart.scale:setScalar(1 + pulse * 0.25)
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
