--!nocheck
-- Skins of the Robô Irrigador (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/sprinkler-bot.ts). Colors and node names come from Models/sprinkler-bot.luau.
--
-- Geometry the extras use ('torso' space, model units): the pump housing is SPRINKLER_BODY
-- (x ±0.46, y 0.6 to 1.32, front at z 0.36, back at z -0.26). The 'face' group sits on the front
-- (z = 0.36): the eyes are centered at y 1.12, 0.42 apart (0.2 wide, in 0.28 x 0.26 bezels), the
-- tap nose at y 0.95, the open mouth at y 0.77. The 'tank' group's origin is the middle of the tank's
-- bottom (SPRINKLER_TANK: 0.7 x 0.86 x 0.42 box, its cap at (0.16, 0.91, -0.04)). The 'head' sits
-- on the riser at SPRINKLER_HEAD_AT; 'head-spin' in it turns all the time, its nozzle aimed out
-- along +X.

local sprinkler = require(script.Parent.Parent["sprinkler-bot"])
local C = sprinkler.SPRINKLER_COLORS
local T = sprinkler.SPRINKLER_TANK
local BODY = sprinkler.SPRINKLER_BODY
local TANK_H = T.top - T.bottom

-- Regador de Jardim.
local GARDEN = 0x6ab84f
local GARDEN_DARK = 0x3f8a35
local ENAMEL = 0xf2ead3

-- Dia de Piscina.
local DUCK = 0xffd84d
local DUCK_DARK = 0xf2b51d
local BEAK = 0xff8a1f
local SHADES = 0x1d2b33
local SHADES_FRAME = 0xff6fa8
local GLINT = 0xfdfdfd
local PARASOL = 0xff8fc0
local PARASOL_STRIPE = 0xfff3d6
local STICK = 0xd9b26a
local DOT = 0x1a1a1a

-- Arco-Íris.
local RAINBOW = { 0xff6b6b, 0xff9a2e, 0xffd84d, 0x5cc85a, 0x5cb8ff, 0xa47cff }
local PEARL = 0xf3f0ff
local LILAC = 0xb39ddb
local CLOUD = 0xfafafa
local GOLD = 0xffb300
local CREAM = 0xfff3d6

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

-- A blocky cloud of three cubes, centered on its origin.
local function cloud(G, size)
	return G.part(
		G.merge(
			G.box(size * 1.6, size, size),
			G.box(size, size, size):translate(-size * 0.5, size * 0.55, 0),
			G.box(size * 0.8, size * 0.8, size * 0.9):translate(size * 0.45, size * 0.45, 0.02)
		),
		CLOUD,
		{ flat = true }
	)
end

return {
	-- A garden watering can: green enamel tank, cream body, a yellow spray gun.
	["sprinkler-garden"] = {
		recolor = {
			[C.tank] = GARDEN,
			[C.tankCap] = GARDEN_DARK,
			[C.hoop] = GARDEN_DARK,
			[C.housing] = ENAMEL,
			[C.housingDark] = GARDEN_DARK,
			[C.gun] = 0xffc928,
			[C.patch] = 0xd9cfb4,
		},
	},

	-- Pool day: a rubber-duck float around the waist, heart-pink sunglasses, a pink water pistol and
	-- a cocktail parasol stuck in the tank.
	["sprinkler-pool"] = {
		recolor = {
			[C.hoop] = 0xf4f7f8,
			[C.gun] = SHADES_FRAME,
			[C.gunGrip] = DUCK,
		},
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			-- The float: a square ring of fat yellow blocks around the foot of the housing.
			local cz = BODY.front - BODY.depth / 2
			local ring = G.group("float")
			ring.position:set(0, BODY.bottom + 0.08, cz)
			local rw, rd, t = BODY.width + 0.3, BODY.depth + 0.3, 0.18
			ring:add(G.part(
				G.merge(
					G.box(rw, t, t):translate(0, 0, rd / 2 - t / 2),
					G.box(rw, t, t):translate(0, 0, -rd / 2 + t / 2),
					G.box(t, t, rd - 2 * t):translate(rw / 2 - t / 2, 0, 0),
					G.box(t, t, rd - 2 * t):translate(-rw / 2 + t / 2, 0, 0)
				),
				DUCK,
				{ flat = true }
			))
			-- The duck's head on the front-left corner, and its tail at the back.
			local duck = G.group()
			duck.position:set(-rw / 2 + 0.1, 0.16, rd / 2 - 0.06)
			duck.rotation.y = -0.4
			duck:add(box(G, 0.2, 0.2, 0.2, DUCK))
			duck:add(box(G, 0.14, 0.05, 0.1, BEAK, 0, -0.03, 0.13))
			duck:add(G.part(
				G.merge(G.box(0.04, 0.05, 0.02):translate(-0.05, 0.04, 0.1), G.box(0.04, 0.05, 0.02):translate(0.05, 0.04, 0.1)),
				DOT,
				{ flat = true }
			))
			ring:add(duck)
			local tail = box(G, 0.12, 0.14, 0.1, DUCK_DARK, rw / 2 - 0.1, 0.12, -rd / 2 + 0.05)
			tail.rotation.x = -0.4
			ring:add(tail)
			torso:add(ring)

			-- Sunglasses over the eyes, with pink frames.
			local face = rig.node("face")
			local shades = G.group("sunglasses")
			shades.position:set(0, BODY.faceY, 0.08)
			for _, side in { -1, 1 } do
				shades:add(box(G, 0.3, 0.26, 0.03, SHADES_FRAME, side * 0.21, 0, 0))
				shades:add(box(G, 0.25, 0.2, 0.03, SHADES, side * 0.21, -0.01, 0.015))
				local glint = box(G, 0.12, 0.03, 0.02, GLINT, side * 0.21 - 0.04, 0.04, 0.03)
				glint.rotation.z = 0.5
				shades:add(glint)
			end
			shades:add(box(G, 0.14, 0.05, 0.03, SHADES_FRAME, 0, 0.05, 0))
			face:add(shades)

			-- A cocktail parasol stuck in the filler cap.
			local parasol = G.group()
			parasol.position:set(0.16, TANK_H + 0.1, -0.04)
			parasol.rotation:set(-0.3, 0, -0.35)
			parasol:add(box(G, 0.03, 0.46, 0.03, STICK, 0, 0.23, 0))
			parasol:add(G.part(G.cylinder(0.26, 0.26, 0.05, 10):translate(0, 0.46, 0), PARASOL))
			parasol:add(G.part(
				G.merge(G.box(0.53, 0.06, 0.06):translate(0, 0.47, 0), G.box(0.06, 0.06, 0.53):translate(0, 0.47, 0)),
				PARASOL_STRIPE,
				{ flat = true }
			))
			rig.node("tank"):add(parasol)
		end,
	},

	-- Rainbow: a rainbow arching over the sprinkler head from cloud to cloud (it turns with the head),
	-- rainbow bands around a pearl tank, gold fittings and lilac trim.
	["sprinkler-rainbow"] = {
		recolor = {
			[C.tank] = PEARL,
			[C.tankCap] = RAINBOW[6],
			[C.hoop] = GOLD,
			[C.housing] = PEARL,
			[C.housingDark] = LILAC,
			[C.brass] = 0xffc928,
			[C.brassDark] = 0xe0a100,
			[C.fitting] = GOLD,
			[C.pipe] = 0xf4f7f8,
			[C.gun] = RAINBOW[6],
			[C.gunGrip] = PEARL,
			[C.hose] = 0xff8fc0,
			[C.hoseStripe] = CREAM,
			[C.patch] = LILAC,
			[C.drop] = 0xc9f3ff,
			[C.gauge] = LILAC,
		},
		extras = function(rig, G, _P)
			-- The arch, behind the nozzle, in the turning part of the head: each band is three
			-- blocks (two legs and a top) stepping round the half circle.
			local arch = G.group("rainbow")
			arch.position:set(0, 0.12, -0.16)
			for idx, color in RAINBOW do
				local r = 0.62 - (idx - 1) * 0.07
				local geos = {}
				for k = 0, 2 do
					local a0, a1 = k * math.pi / 3, (k + 1) * math.pi / 3
					local x0, y0, x1, y1 = math.cos(a0) * r, math.sin(a0) * r, math.cos(a1) * r, math.sin(a1) * r
					local len = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) + 0.06
					table.insert(geos, G.box(len, 0.07, 0.06):rotateZ(math.atan2(y1 - y0, x1 - x0)):translate((x0 + x1) / 2, (y0 + y1) / 2, 0))
				end
				arch:add(G.part(G.merge(table.unpack(geos)), color, { flat = true }))
			end
			for _, side in { -1, 1 } do
				local puff = cloud(G, 0.14)
				puff.position:set(side * 0.47, 0.0, 0.02)
				arch:add(puff)
			end
			rig.node("head-spin"):add(arch)
			-- Rainbow bands around the tank.
			local tank = rig.node("tank")
			for idx, color in RAINBOW do
				tank:add(box(G, T.width + 0.02, 0.07, T.depth + 0.02, color, 0, 0.68 - (idx - 1) * 0.07, 0))
			end
		end,
	},
}
