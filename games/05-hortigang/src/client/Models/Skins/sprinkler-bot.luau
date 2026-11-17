--!nocheck
-- Port of packages/client/src/models/skins/sprinkler-bot.ts
--
-- Skins of the Robô Irrigador. Colors and part names come from Models/sprinkler-bot.luau.
-- 'torso' holds the pump housing (SPRINKLER_BODY: x ±0.4, y 0.5 to 1.12, the face at z 0.36) and
-- the 'tank' behind it (SPRINKLER_TANK; the 'tank' group's origin is the middle of its bottom, the
-- filler cap at (0.1, 1.06, -0.06) in it). The eyes are at (-0.19, 0.9) and (0.21, 0.93) on the
-- 'face', the tap nose at y 0.73 and the grin at y 0.58. The sprinkler 'head' sits on the riser
-- (SPRINKLER_HEAD_AT); 'head-spin' in it turns all the time, its nozzle aimed out along +X.
--
-- Approximations: icosahedra are spheres; the cones (duck tail, parasol canopy) are Scene3's
-- stacked tapered cylinders; the rainbow's half tori use few segments (5 Parts per band).

local sprinkler = require(script.Parent.Parent["sprinkler-bot"])
local C = sprinkler.SPRINKLER_COLORS
local T = sprinkler.SPRINKLER_TANK

-- Regador de Jardim.
local GARDEN = 0x6aa84f
local GARDEN_DARK = 0x3f7a35
local ENAMEL = 0xf2ead3

-- Dia de Piscina.
local DUCK = 0xffd84d
local DUCK_DARK = 0xf2b51d
local BEAK = 0xff8a1f -- PALETTE.carrot500
local SHADES = 0x1d2b33
local SHADES_FRAME = 0xff6fa8
local GLINT = 0xfdfdfd
local PARASOL = 0xff8fc0
local PARASOL_STRIPE = 0xfff3d6 -- PALETTE.cream
local STICK = 0xd9b26a

-- Arco-Íris.
-- 0xff8a1f = PALETTE.carrot500, 0x4caf50 = PALETTE.leaf500.
local RAINBOW = { 0xff7a6b, 0xff8a1f, 0xffd84d, 0x4caf50, 0x6ec6ff, 0xa47cff }
local PEARL = 0xf3f0ff
local LILAC = 0xb39ddb
local CLOUD = 0xfafafa
local GOLD = 0xffb300 -- PALETTE.superGold
local CREAM = 0xfff3d6 -- PALETTE.cream

-- A fluffy cloud of a few balls, centered on its origin.
local function cloud(G, size)
	return G.part(
		G.merge(
			G.icosahedron(size),
			G.icosahedron(size * 0.75):translate(size * 0.85, -size * 0.2, 0),
			G.icosahedron(size * 0.7):translate(-size * 0.85, -size * 0.25, 0.05),
			G.icosahedron(size * 0.6):translate(size * 0.2, -size * 0.35, size * 0.5)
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
		hide = { "mouth" },
		recolor = {
			[C.hoop] = 0xf4f7f8,
			[C.gun] = SHADES_FRAME,
			[C.gunGrip] = DUCK,
		},
		extras = function(rig, G, P)
			local torso = rig.node("torso")
			-- The float, squeezed between the housing and the tank, and the duck's head on its front-left.
			local ring = G.group("float")
			ring.position:set(0, 0.52, 0.06)
			ring:add(
				G.part(
					G.torus(0.5, 0.11, 6, 16):rotateX(math.pi / 2):scale(1, 1, 0.85),
					DUCK,
					{ flat = true }
				)
			)
			local duck = G.group()
			duck.position:set(-0.33, 0.13, 0.34)
			duck.rotation.y = -0.5
			duck:add(G.part(G.icosahedron(0.13), DUCK, { flat = true }))
			local beak = G.part(G.box(0.13, 0.04, 0.1):translate(0, 0, 0.05), BEAK, { flat = true })
			beak.position:set(0, -0.02, 0.11)
			duck:add(beak)
			for _, side in { -1, 1 } do
				local e = P.eye(0.035, { pupilScale = 0.6 })
				e.position:set(side * 0.06, 0.05, 0.1)
				duck:add(e)
			end
			ring:add(duck)
			-- A little tail on the back of the ring.
			ring:add(
				G.part(
					G.cone(0.07, 0.14, 5):rotateZ(-1.0):translate(0.4, 0.1, -0.28),
					DUCK_DARK,
					{ flat = true }
				)
			)
			torso:add(ring)

			-- Sunglasses over the gauge eyes.
			local face = rig.node("face")
			local shades = G.group("sunglasses")
			-- Tilted like the gauges, around their own height (not the face's origin).
			shades.position:set(0, 0.915, 0.2)
			shades.rotation.x = -0.22
			for _, l in { { -0.19, 0.9, 0.19 }, { 0.21, 0.93, 0.16 } } do
				local x, y, r = l[1], l[2], l[3]
				local lens =
					G.part(G.cylinder(r, r, 0.03, 12):rotateX(math.pi / 2), SHADES, { flat = true })
				lens.position:set(x, y - 0.915, 0)
				local frame = G.part(G.torus(r, 0.025, 4, 14), SHADES_FRAME, { flat = true })
				frame.position:set(x, y - 0.915, 0.01)
				local glint = G.part(G.box(r * 0.8, 0.03, 0.01):rotateZ(-0.6), GLINT)
				glint.position:set(x - r * 0.25, y - 0.915 + r * 0.3, 0.02)
				shades:add(lens, frame, glint)
			end
			shades:add(G.part(G.box(0.08, 0.03, 0.03):translate(0.005, 0.015, 0.01), SHADES_FRAME))
			face:add(shades)

			-- A cocktail parasol stuck in the filler cap.
			local parasol = G.group()
			parasol.position:set(0.1, T.top - T.bottom + 0.14, -0.06)
			parasol.rotation:set(-0.3, 0, -0.35)
			parasol:add(G.part(G.cylinder(0.012, 0.012, 0.42, 4):translate(0, 0.21, 0), STICK))
			parasol:add(
				G.part(G.cone(0.22, 0.1, 8):translate(0, 0.44, 0), PARASOL, { flat = true })
			)
			local stripes = {}
			for _, k in { 0, 2, 4, 6 } do
				table.insert(
					stripes,
					G.box(0.03, 0.012, 0.21):translate(0, 0.43, 0.1):rotateY((k * math.pi) / 4)
				)
			end
			parasol:add(G.part(G.merge(table.unpack(stripes)), PARASOL_STRIPE))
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
		},
		extras = function(rig, G, _P)
			-- The arch, behind the nozzle, in the turning part of the head.
			local arch = G.group("rainbow")
			arch.position:set(0, 0.1, -0.13)
			for idx, color in RAINBOW do
				local i = idx - 1 -- TS index
				-- TS: 18 tubular segments over the half turn; Scene3 draws 5 Parts per band.
				arch:add(
					G.part(G.torus(0.62 - i * 0.048, 0.026, 4, 18, math.pi), color, { flat = true })
				)
			end
			for _, side in { -1, 1 } do
				local puff = cloud(G, 0.11)
				puff.position:set(side * 0.5, 0.02, 0)
				arch:add(puff)
			end
			rig.node("head-spin"):add(arch)
			-- Rainbow bands around the tank.
			local tank = rig.node("tank")
			for idx, color in RAINBOW do
				local i = idx - 1 -- TS index
				tank:add(
					G.part(
						G.cylinder(T.radius + 0.015, T.radius + 0.015, 0.058, 12)
							:translate(0, 0.62 - i * 0.058, 0),
						color,
						{ flat = true }
					)
				)
			end
		end,
	},
}
