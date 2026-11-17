--!nocheck
-- Skins of the Alho Curandeiro (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/garlic-healer.ts). Colors and node names come from
-- Models/garlic-healer.luau.
-- "torso" has its origin at the hips: the tunic spans y -0.03 to 0.39 (0.64 wide, 0.46 deep, front
-- at z = 0.23), the belt sits at y 0.03, the satchel strap crosses the chest from the right shoulder
-- to the left hip, the scarf is at y 0.4. "head" (origin at the bottom of the bulb, y 0.38 in torso
-- space) is the bulb: 1.0 wide (1.1 between y 0.16 and 0.56), 0.88 deep (front at z = 0.44), y 0.06 to 0.66, then
-- narrower steps up to 0.92 and the straw tip above (where hats sit: skins leave it alone).
-- "face" is on the front of the bulb at y 0.36 (its own origin): the closed eyes at (±0.19, 0.05),
-- the brows at 0.17, the cheeks at (±0.31, -0.06), the smile from -0.07 down to -0.2.
-- "bag" is the satchel (0.3 x 0.26 x 0.16, hanging from its top edge); "staff" stands in the left
-- hand, its charm 0.84 up.

-- Colors of the original model.
local BULB = 0xfaf3e0
local GROOVE = 0xe6d3a3
local NECK = 0xd9c48f
local TUFT = 0xb0935a
local PEEL = 0xb39ddb
local PEEL_DARK = 0x9a82cc
local TUNIC = 0xf7f1e3
local ARM = 0xf2ead6
local LEG = 0xe8dfc8
local GLOVE = 0xece3cc
local CUFF = 0x8bc34a
local BOOT = 0x6cbf3f
local SOLE = 0x3e7d2a
local EYE = 0x2b1d14
local BROW = 0x8a6a4a
local CHEEK = 0xf4a6a0
local MOUTH = 0x4a1f1a
local SCARF = 0x2f6fd6
local SCARF_DARK = 0x2458b8
local BAG = 0xece4cf
local BAG_FLAP = 0xd8ccae
local STRAP = 0x6b4a2b
local PATCH = 0xfffaf0
local STAFF = 0x8d5a3b

local GOLD = 0xffb300 -- PALETTE.superGold
local STEEL = 0xcfd8dc
local WOOD = 0x8d5a3b
local LEATHER = 0x5d4037
local LEATHER_DARK = 0x3e2723
local SLATE = 0x455a64
local CLOVE = 0xf5f0e1
local CROSS = 0x4caf50 -- PALETTE.leaf500

local FRONT = 0.44 -- z of the bulb's front

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

-- A green cross (the healer's sign), its arms `size` long.
local function crossSign(G, size)
	local g = G.group()
	g:add(box(G, size, size * 0.34, 0.03, CROSS), box(G, size * 0.34, size, 0.03, CROSS))
	return g
end

return {
	-- Black garlic (aged until it turns black and sweet): dark shiny cloves, golden straw paper skin.
	["garlic-black"] = {
		recolor = {
			[BULB] = 0x35271f,
			[GROOVE] = 0x1e1511,
			[ARM] = 0x2c2019,
			[LEG] = 0x2a1e18,
			[GLOVE] = 0x4d392d,
			[NECK] = 0xd9a84e,
			[TUFT] = 0xa87b2e,
			[PEEL] = 0xe3bb5c,
			[PEEL_DARK] = 0xc79a3e,
			[BROW] = 0xe3bb5c,
			[EYE] = 0xfff3d6,
			[CHEEK] = 0xc76f6a,
			[MOUTH] = 0x8a2f2a,
		},
		extras = function(rig, G, _P)
			-- The shine of a sticky black clove, on the forehead's side.
			local shine = box(G, 0.16, 0.06, 0.02, 0x7a6152, -0.3, 0.6, FRONT + 0.01)
			shine.rotation.z = 0.25
			rig.node("head"):add(shine, box(G, 0.02, 0.06, 0.14, 0x7a6152, -0.555, 0.5, 0.15))
		end,
	},

	-- Vampire hunter: long dark coat with a cape and a tall collar, a bandolier of garlic cloves with
	-- the green cross for a pendant, a wooden stake in the satchel. The peeling paper is the coat's torn lining.
	["garlic-vampire"] = {
		recolor = {
			[TUNIC] = 0x2d2a38,
			[ARM] = 0x2d2a38,
			[LEG] = 0x1f1d27,
			[BOOT] = 0x15141a,
			[SOLE] = 0x0d0c10,
			[GLOVE] = 0x6d4c41,
			[CUFF] = 0x4e342e,
			[BAG] = LEATHER,
			[BAG_FLAP] = LEATHER_DARK,
			[STRAP] = 0x4e342e,
			[SCARF] = 0x6a2c4a,
			[SCARF_DARK] = 0x4a1f35,
			[STAFF] = 0x3e2723,
			[PEEL] = 0x3a3648,
			[PEEL_DARK] = 0x6a2c4a,
		},
		hide = { "bag-cross", "bag-patch" },
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			local COAT = 0x2d2a38
			local LINING = 0x6a2c4a
			-- Cape down the back to the knees, plum inside.
			local cape = box(G, 0.74, 0.66, 0.04, COAT, 0, 0.02, -0.27)
			cape.rotation.x = 0.12
			cape:add(box(G, 0.7, 0.62, 0.02, LINING, 0, 0, 0.025))
			torso:add(cape)
			-- Tall collar standing up behind the head and at its sides, open at the front.
			local back = box(G, 0.92, 0.4, 0.05, COAT, 0, 0.62, -0.5)
			back.rotation.x = -0.3
			back:add(box(G, 0.88, 0.36, 0.02, LINING, 0, 0, 0.03))
			torso:add(back)
			for _, side in { -1, 1 } do
				local wing = box(G, 0.05, 0.34, 0.3, COAT, side * 0.6, 0.6, -0.3)
				wing.rotation.z = -side * 0.3
				torso:add(wing)
			end

			-- Bandolier: garlic cloves strung along the strap, across the front.
			for _, t in { 0.2, 0.45, 0.8 } do
				local bead = box(G, 0.09, 0.12, 0.07, CLOVE, 0.24 - 0.48 * t, 0.4 - 0.34 * t, 0.28)
				bead.rotation.z = 0.6
				torso:add(bead)
			end
			-- The green cross hangs from it as a pendant.
			local pendant = crossSign(G, 0.16)
			pendant.position:set(0.02, 0.16, 0.29)
			pendant.rotation.z = 0.1
			torso:add(pendant)

			-- Wooden stake stuck in the satchel, point up.
			local stake = G.group()
			stake.position:set(0.07, 0.05, -0.02)
			stake.rotation.z = -0.3
			local point = box(G, 0.05, 0.05, 0.05, WOOD, 0, 0.2, 0)
			point.rotation:set(math.pi / 4, 0, math.pi / 4)
			stake:add(box(G, 0.06, 0.34, 0.06, WOOD), point)
			rig.node("bag"):add(stake)
		end,
	},

	-- Doctor Garlic: teal scrubs under an open white coat, stethoscope around the neck, a head mirror
	-- on the forehead, square golden glasses, and the satchel is a leather doctor's case.
	["garlic-doctor"] = {
		recolor = {
			[TUNIC] = 0x4db6ac,
			[SCARF] = 0x4db6ac,
			[SCARF_DARK] = 0x26877d,
			[ARM] = 0xf7f9fa,
			[LEG] = 0xdfe5e8,
			[BOOT] = SLATE,
			[SOLE] = 0x2f3c43,
			[GLOVE] = 0xa5d6a7,
			[CUFF] = 0xdfe5e8,
			[BAG] = LEATHER,
			[BAG_FLAP] = LEATHER_DARK,
			[STRAP] = LEATHER_DARK,
			[PATCH] = 0xffffff,
		},
		hide = { "peel", "bag-cloves", "strap" },
		extras = function(rig, G, P)
			local torso = rig.node("torso")
			local WHITE = 0xf7f9fa
			local WHITE_SHADE = 0xdfe5e8
			-- Lab coat, open at the front, down below the hips, with lapels and a pocket with pens.
			torso:add(box(G, 0.7, 0.6, 0.03, WHITE, 0, 0.09, -0.25))
			for _, side in { -1, 1 } do
				torso:add(box(G, 0.03, 0.6, 0.5, WHITE, side * 0.34, 0.09, 0))
				torso:add(box(G, 0.2, 0.6, 0.03, WHITE, side * 0.24, 0.09, 0.25))
				local lapel = box(G, 0.09, 0.22, 0.03, WHITE_SHADE, side * 0.15, 0.3, 0.27)
				lapel.rotation.z = side * 0.35
				torso:add(lapel)
			end
			torso:add(box(G, 0.12, 0.1, 0.02, WHITE_SHADE, 0.24, 0.22, 0.275))
			torso:add(box(G, 0.025, 0.1, 0.02, CROSS, 0.21, 0.28, 0.28), box(G, 0.025, 0.08, 0.02, 0x3d8bff, 0.26, 0.27, 0.28))

			-- Stethoscope: around the neck, both ends hanging in front over the coat.
			local l1, l2 = G.v3(-0.2, 0.42, 0.2), G.v3(-0.14, 0.12, 0.27)
			local r1, r2 = G.v3(0.2, 0.42, 0.2), G.v3(0.06, 0.18, 0.27)
			torso:add(
				box(G, 0.6, 0.04, 0.04, SLATE, 0, 0.44, -0.2),
				P.blockLimb(G.v3(-0.28, 0.44, -0.2), l1, 0.04, 0.04, SLATE),
				P.blockLimb(G.v3(0.28, 0.44, -0.2), r1, 0.04, 0.04, SLATE),
				P.blockLimb(l1, l2, 0.04, 0.04, SLATE),
				P.blockLimb(r1, r2, 0.04, 0.04, SLATE),
				P.blockLimb(l2, r2, 0.035, 0.035, SLATE),
				box(G, 0.1, 0.1, 0.04, STEEL, -0.04, 0.1, 0.29)
			)

			-- Head mirror: a band around the forehead and the shiny square in front (not on top).
			local head = rig.node("head")
			head:add(box(G, 1.03, 0.06, 0.91, SLATE, 0, 0.62))
			local mirror = box(G, 0.2, 0.2, 0.04, STEEL, 0.2, 0.67, FRONT + 0.04)
			mirror.rotation.x = -0.6
			mirror:add(box(G, 0.06, 0.06, 0.02, SLATE, 0, 0, 0.025))
			head:add(mirror)

			-- Square golden glasses around the closed eyes, and the bridge.
			local face = rig.node("face")
			for _, side in { -1, 1 } do
				local x = side * 0.19
				face:add(
					box(G, 0.24, 0.03, 0.03, GOLD, x, 0.12, 0.03),
					box(G, 0.24, 0.03, 0.03, GOLD, x, -0.02, 0.03),
					box(G, 0.03, 0.17, 0.03, GOLD, x - 0.12, 0.05, 0.03),
					box(G, 0.03, 0.17, 0.03, GOLD, x + 0.12, 0.05, 0.03)
				)
			end
			face:add(box(G, 0.14, 0.03, 0.03, GOLD, 0, 0.09, 0.03))

			-- Doctor's case: a handle and a golden clasp; the cross and its plate a little bigger.
			local bag = rig.node("bag")
			bag:add(box(G, 0.14, 0.03, 0.04, LEATHER_DARK, 0, 0.06, 0), box(G, 0.03, 0.06, 0.04, LEATHER_DARK, -0.06, 0.03, 0))
			bag:add(box(G, 0.03, 0.06, 0.04, LEATHER_DARK, 0.06, 0.03, 0), box(G, 0.06, 0.05, 0.03, GOLD, 0, -0.07, 0.1))
			rig.node("bag-patch").scale:multiplyScalar(1.2)
			rig.node("bag-cross").scale:multiplyScalar(1.2)
		end,
	},
}
