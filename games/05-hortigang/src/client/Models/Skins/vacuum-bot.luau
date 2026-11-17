--!nocheck
-- Skins of the Robô Aspirador (blocky toy style, docs/ART-STYLE.md). Colors and part names come from
-- Models/vacuum-bot.luau.
-- 'torso' holds the canister (VACUUM_DRUM: an octagon of two crossed boxes, 1.24 x 0.7 and
-- 0.9 x 1.04, from y 0.24 to 1.16; the front is +Z, the screen face on it at y 0.76), the bumper
-- band around its foot (VACUUM_BAND) and the purple lid with the motor block and carry handle on
-- top. The hose leaves the right of the back and arcs over the right shoulder to the nozzle in
-- front. 'bag' is the glass dust bin on the back (VACUUM_BIN; it puffs up when he gulps), full of
-- leaves ('bag-patches'); 'bag-tail' is the handle on its lid, which wags ('bag-knot' is the
-- handle itself, so a skin can swap it for something else that wags).
--
-- The disco skin (vacuum-disco) replaced the cat skin on 2026-11-17: no animals in the game.

local Models = script.Parent.Parent
local vac = require(Models["vacuum-bot"])
local C = vac.VACUUM_COLORS
local DRUM = vac.VACUUM_DRUM
local BAND = vac.VACUUM_BAND
local BIN = vac.VACUUM_BIN

local WHITE = 0xfdfdfd

-- Faxina Disco.
local DISCO_PURPLE = 0x6a1b9a
local DISCO_VIOLET = 0x8e24aa
local DISCO_GOLD = 0xffc107
local DISCO_PINK = 0xff4fd8
local DISCO_CYAN = 0x4fe3ff
local MIRROR = 0xd8dde3

-- Caça-Assombração.
local SOOT = 0x2a2d31
local HAZARD = 0xffd600
local HAZARD_BLACK = 0x1a1a1a -- PALETTE.outline
local ECTO = 0x7dff8f
local ECTO_DEEP = 0x35d45a

local function box(G, w, h, d, color, x, y, z, options)
	local m = G.part(G.box(w, h, d), color, options or { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

-- The mirror ball, hung on the bin's handle (in the 'bag-tail' group, so it wags): a short gold
-- stand, a mirror ball covered in tiles, a few of them lit (neon) in party colors.
local function discoBall(G)
	local RADIUS = 0.22
	local ball = G.group("disco-ball")
	ball:add(box(G, 0.12, 0.12, 0.12, DISCO_GOLD, 0, 0.06, 0))
	local y = 0.12 + RADIUS
	ball:add(G.part(G.sphere(RADIUS), MIRROR, { flat = true }))
	ball.children[#ball.children].position.y = y

	-- Tiles: 2 rings of 6, each a thin box flat on the sphere; one in three is lit.
	local plain, lit = {}, {}
	local colors = { DISCO_PINK, DISCO_CYAN, DISCO_GOLD, DISCO_PINK }
	local index = 0
	for ring, lat in { -0.35, 0.35 } do
		for i = 0, 5 do
			local lon = (i + (ring - 1) * 0.5) * math.pi / 3
			local normal = Vector3.new(math.cos(lat) * math.sin(lon), math.sin(lat), math.cos(lat) * math.cos(lon))
			local right = Vector3.new(0, 1, 0):Cross(normal).Unit
			local up = normal:Cross(right).Unit
			local cf = CFrame.fromMatrix(normal * (RADIUS + 0.004), right, up, normal)
			local tile = G.box(0.11, 0.11, 0.016)
			for _, p in tile.pieces do
				p.cf = cf * p.cf
			end
			index += 1
			if index % 3 == 0 then
				table.insert(lit, { tile, colors[index // 3] })
			else
				table.insert(plain, tile)
			end
		end
	end
	local tiles = G.part(G.merge(table.unpack(plain)), 0xf5f7fa, { name = "mirror-tiles" })
	tiles.position.y = y
	ball:add(tiles)
	for _, entry in lit do
		local light = G.part(entry[1], entry[2], { neon = true })
		light.position.y = y
		ball:add(light)
	end
	return ball
end

-- Black slanted stripes over the bumper band (danger tape), in the 'torso' group: on the front of
-- the canister and on both sides.
local function hazardStripes(G)
	local geos = {}
	local h = BAND.top - BAND.bottom
	local y = (BAND.top + BAND.bottom) / 2
	local function stripe(x, z, turn)
		table.insert(geos, G.box(0.06, h * 1.3, 0.012):rotateZ(0.6):rotateY(turn):translate(x, y, z))
	end
	local front = DRUM.depth / 2 + BAND.lift + 0.006
	for i = -2, 3 do
		stripe(-0.4 + (i + 2) * 0.16, front, 0)
	end
	local side = DRUM.width / 2 + BAND.lift + 0.006
	for _, s in { -1, 1 } do
		for i = 0, 3 do
			stripe(s * side, -0.24 + i * 0.16, s * math.pi / 2)
		end
	end
	return G.merge(table.unpack(geos))
end

-- A little ghost caught in the bin (in the 'bag' group), on a glowing floor, leaning back to
-- look up and out of the back of the glass, mouth open.
local function ghostInBin(G)
	local c, size = BIN.center, BIN.size
	local g = G.group("ghost-trap")
	g.position:set(c[1], c[2] - size[2] / 2 + 0.02, c[3])
	g:add(box(G, size[1] - 0.06, 0.03, size[3] - 0.06, ECTO_DEEP, 0, 0.015, 0, { neon = true }))
	local spirit = { transparency = 0.1, castShadow = false }
	local ghost = G.group("ghost")
	ghost.position.y = 0.04
	ghost.rotation.x = -0.2
	ghost.scale:setScalar(1.15)
	g:add(ghost)
	ghost:add(
		box(G, 0.3, 0.3, 0.26, 0xffffff, 0, 0.3, 0, spirit),
		box(G, 0.24, 0.12, 0.2, 0xffffff, 0, 0.5, 0, spirit),
		box(G, 0.34, 0.12, 0.3, 0xffffff, 0, 0.12, 0, spirit)
	)
	for _, x in { -0.11, 0, 0.11 } do
		ghost:add(box(G, 0.08, 0.08, 0.3, 0xffffff, x, 0.03, 0, spirit))
	end
	-- Face on the back (-Z), toward the outside of the bin.
	for _, x in { -0.065, 0.065 } do
		ghost:add(box(G, 0.05, 0.08, 0.02, SOOT, x, 0.36, -0.135))
	end
	ghost:add(box(G, 0.07, 0.07, 0.02, SOOT, 0, 0.25, -0.135))
	-- Its little arms, up against the glass.
	for _, side in { -1, 1 } do
		local arm = box(G, 0.07, 0.16, 0.07, 0xffffff, side * 0.2, 0.36, -0.04, spirit)
		arm.rotation.z = side * -0.5
		ghost:add(arm)
	end
	return g
end

return {
	-- Spring cleaning: bubblegum pink enamel with white trim, a pale pink screen and a lilac bin.
	["vacuum-pink"] = {
		recolor = {
			[C.drum] = 0xf48fb1,
			[C.lid] = 0xfce4ec,
			[C.cap] = WHITE,
			[C.vent] = 0xec407a,
			[C.stripe] = WHITE,
			[C.plate] = 0xfce4ec,
			[C.housing] = 0xad1457,
			[C.eye] = 0xffe0f0,
			[C.ink] = 0x880e4f,
			[C.visor] = 0xec407a,
			[C.tire] = 0xad1457,
			[C.hub] = WHITE,
			[C.hose] = 0xec407a,
			[C.hoseRib] = 0xfce4ec,
			[C.cuff] = WHITE,
			[C.tape] = 0xfff176,
			[C.nozzle] = 0xfce4ec,
			[C.lip] = 0xec407a,
			[C.mouth] = 0x880e4f,
			[C.bag] = 0xe1bee7,
			[C.clamp] = WHITE,
			[C.knot] = 0xba68c8,
			[C.twine] = WHITE,
			[C.patchA] = 0xf8bbd0,
			[C.patchB] = 0xfff176,
			[C.vortexFill] = 0xf8bbd0,
			[C.vortexRim] = 0xff80ab,
			[C.vortexSpeck] = 0xfce4ec,
		},
	},

	-- Disco night cleanup: purple enamel with gold trim, a neon pink hose and a mirror ball spinning
	-- party lights on top of the dust bin. The whirlwind of the turbo goes pink and gold.
	["vacuum-disco"] = {
		recolor = {
			[C.drum] = DISCO_PURPLE,
			[C.lid] = DISCO_VIOLET,
			[C.cap] = DISCO_GOLD,
			[C.vent] = DISCO_PINK,
			[C.stripe] = DISCO_GOLD,
			[C.housing] = DISCO_GOLD,
			[C.eye] = DISCO_CYAN,
			[C.hub] = DISCO_GOLD,
			[C.hose] = DISCO_PINK,
			[C.hoseRib] = DISCO_GOLD,
			[C.cuff] = DISCO_GOLD,
			[C.knot] = DISCO_GOLD,
			[C.bag] = 0xb39ddb,
			[C.patchA] = DISCO_PINK,
			[C.patchB] = DISCO_CYAN,
			[C.vortexFill] = 0xff80e5,
			[C.vortexRim] = DISCO_GOLD,
			[C.vortexSpeck] = 0xfff8e1,
		},
		hide = { "bag-knot" },
		extras = function(rig, G, _P)
			rig.node("bag-tail"):add(discoBall(G))
		end,
	},

	-- Ghost hunting gear: black canister taped in yellow-and-black, a ghost-green screen and hose
	-- ribs, and a little ghost caught in the dust bin instead of leaves. The whirlwind of the turbo
	-- is ghost-green too.
	["vacuum-ghost"] = {
		recolor = {
			[C.drum] = SOOT,
			[C.lid] = 0x3b4046,
			[C.cap] = 0x202326,
			[C.vent] = ECTO_DEEP,
			[C.stripe] = HAZARD,
			[C.plate] = 0x4a5057,
			[C.housing] = 0x555c63,
			[C.eye] = ECTO,
			[C.ink] = 0x0f2415,
			[C.visor] = 0x202326,
			[C.tire] = 0x1c1e20,
			[C.hub] = HAZARD,
			[C.hose] = 0x1c1e20,
			[C.hoseRib] = ECTO,
			[C.cuff] = ECTO_DEEP,
			[C.tape] = HAZARD,
			[C.nozzle] = 0x3b4046,
			[C.lip] = HAZARD,
			[C.mouth] = 0x0f2415,
			[C.bristle] = 0xc8ffd0,
			[C.bag] = 0xd9ffe4,
			[C.clamp] = 0x555c63,
			[C.knot] = 0x464b51,
			[C.twine] = HAZARD,
			[C.vortexFill] = 0x5dff8a,
			[C.vortexArm] = 0xd6ffe0,
			[C.vortexRim] = 0x39ff7a,
			[C.vortexSpeck] = 0xeafff0,
		},
		hide = { "bag-patches" },
		extras = function(rig, G, _P)
			rig.node("torso"):add(G.part(hazardStripes(G), HAZARD_BLACK, { flat = true, name = "hazard-stripes" }))
			rig.node("bag"):add(ghostInBin(G))
			-- Clearer glass, so the ghost shows.
			rig.node("sack").transparency = 0.75
		end,
	},
}
