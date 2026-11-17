--!nocheck
-- Skins of the Pimenta Lança-Chamas (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/pepper-flamer.ts). Colors and node names come from
-- Models/pepper-flamer.luau.
-- "torso" has its origin at the hips: the chest spans y -0.02 to 0.42 (0.64 wide, front at z = 0.23,
-- the leather plate in front of it at z = 0.27), the belt sits at y 0.02, the shoulder pads at
-- x = ±0.34, y 0.42. "head" (origin at the bottom of the head, y 0.4 in torso space) is a bell pepper
-- 0.66 tall: side lobes 0.94 wide (x = ±0.47, z = ±0.31) and a front lobe 0.62 wide reaching
-- z = 0.44 with the face (centered at y 0.36, eyes 0.34 apart, grin at 0.17); the cheeks are at
-- (±0.4, 0.2, 0.33); the calyx and the stalk are on top (where hats sit: skins leave it alone).
-- "tank" is a 0.4 x 0.58 x 0.32 box centered at (0.02, 0.44, -0.42) in torso space. "weapon" is the
-- right arm, its origin at the shoulder (0.4, 0.3, 0.06); the gun's mouth is at (-0.1, -0.15, 0.92) in it.

-- Colors of the original model.
local RED = 0xe8261f
local RED_DARK = 0xb71c1c
local ARMOR = 0x5d3a2a
local LEAF = 0x5cbf3a
local LEAF_DARK = 0x3a8a2c
local TANK = 0xffc928
local TANK_DARK = 0xe8541e
local METAL = 0x9aa5b1
local METAL_DARK = 0x3a3f45
local GUN = 0xc62828
local CUFF = 0x8d5a3b
local BOOT = 0x3e2a22

local CARROT = 0xff8a1f -- PALETTE.carrot500
local CREAM = 0xfff3d6 -- PALETTE.cream
local GOLD = 0xffb300 -- PALETTE.superGold
local GOLD_DARK = 0xd98e00
local JADE = 0x2bb673
local STEEL = 0xcfd8dc
local WOOD = 0x8d5a3b
local RUBBER = 0x2b2b2b
local COAT = 0xffc928

local MUZZLE = { x = -0.1, y = -0.15, z = 0.92 }

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

return {
	-- Jalapeño: another pepper of the same family. Dark green, a dry brown stalk, an orange tank,
	-- and the little cork scars jalapeños get. The cheeks stay red: it is just as hot.
	["pepper-jalapeno"] = {
		recolor = {
			[RED] = 0x2f9e3a,
			[RED_DARK] = 0x1f7a2a,
			[GUN] = 0x2e7d32,
			[LEAF] = 0xc9a66b,
			[LEAF_DARK] = 0xa1824a,
			[TANK] = CARROT,
			[TANK_DARK] = 0xd96a0a,
		},
		extras = function(rig, G, _P)
			local head = rig.node("head")
			for _, s in { { -1, 0.5, 0.12, 0.3 }, { -1, 0.42, -0.08, -0.2 }, { 1, 0.48, -0.1, 0.25 } } do
				local scar = box(G, 0.02, 0.13, 0.03, CREAM, s[1] * 0.475, s[2], s[3])
				scar.rotation.x = s[4]
				head:add(scar)
			end
		end,
	},

	-- Firefighter (the irony): yellow turnout coat with reflective stripes, rubber boots, the tank is a
	-- red fire extinguisher with its label, and a fire axe hangs from the hip.
	["pepper-firefighter"] = {
		recolor = { [RED_DARK] = COAT, [ARMOR] = 0xd99e00, [TANK] = RED, [TANK_DARK] = 0xa31515, [BOOT] = RUBBER, [CUFF] = STEEL },
		hide = { "tank-valve" },
		extras = function(rig, G, P)
			local torso = rig.node("torso")
			-- Reflective stripes around the coat, and its collar raised behind the head.
			torso:add(box(G, 0.66, 0.06, 0.48, STEEL, 0, 0.1), box(G, 0.66, 0.06, 0.48, STEEL, 0, 0.34))
			torso:add(box(G, 0.7, 0.14, 0.12, COAT, 0, 0.47, -0.2))
			for _, side in { -1, 1 } do
				local collar = box(G, 0.12, 0.16, 0.36, COAT, side * 0.33, 0.48, -0.04)
				collar.rotation.z = side * 0.3
				torso:add(collar)
			end

			-- Extinguisher: a cream label with a flame on it, and the squeeze handle with its gauge.
			local tank = rig.node("tank")
			local label = box(G, 0.42, 0.2, 0.34, CREAM, 0, -0.06)
			label:add(box(G, 0.1, 0.12, 0.02, CARROT, 0, 0, -0.175))
			tank:add(label)
			tank:add(box(G, 0.14, 0.1, 0.14, METAL_DARK, 0, 0.39), box(G, 0.08, 0.04, 0.28, METAL_DARK, 0, 0.46, -0.06))
			tank:add(box(G, 0.04, 0.1, 0.1, CREAM, -0.11, 0.39, 0))

			-- Fire axe on the left hip, blade out.
			local axe = G.group()
			axe.position:set(-0.38, 0.02, 0.06)
			axe.rotation.z = 0.2
			axe:add(P.blockLimb(G.v3(0, -0.24, 0), G.v3(0, 0.26, 0), 0.05, 0.05, WOOD))
			axe:add(box(G, 0.14, 0.13, 0.06, RED, -0.05, 0.17, 0), box(G, 0.12, 0.2, 0.03, STEEL, -0.17, 0.17, 0))
			torso:add(axe)
		end,
	},

	-- Chinese dragon: golden whiskers, antlers to the sides, a crest down the jade-pearl tank, a red
	-- tail with a golden tuft, and a golden dragon head for a nozzle, breathing the pilot flame.
	["pepper-dragon"] = {
		recolor = {
			[LEAF] = GOLD,
			[LEAF_DARK] = GOLD_DARK,
			[TANK] = JADE,
			[TANK_DARK] = GOLD,
			[METAL] = GOLD_DARK,
			[ARMOR] = 0x8e1010,
			[CUFF] = GOLD,
			[BOOT] = GOLD_DARK,
		},
		hide = { "bell" },
		extras = function(rig, G, P)
			local head = rig.node("head")
			-- Whiskers: golden strips out of the cheeks, drooping and curling up at the tips.
			for _, side in { -1, 1 } do
				local a = G.v3(side * 0.18, 0.15, 0.45)
				local b = G.v3(side * 0.52, 0.06, 0.5)
				local c = G.v3(side * 0.7, 0.2, 0.42)
				head:add(P.blockLimb(a, b, 0.04, 0.04, GOLD), P.blockLimb(b, c, 0.035, 0.035, GOLD))
			end
			-- Antlers to the sides, swept back (the top of the head stays free for hats).
			for _, side in { -1, 1 } do
				local base = G.v3(side * 0.44, 0.52, -0.08)
				local tip = G.v3(side * 0.74, 0.86, -0.3)
				local branch = base:clone():lerp(tip, 0.5)
				head:add(
					P.blockLimb(base, tip, 0.08, 0.08, CREAM),
					P.blockLimb(branch, branch:clone():add(G.v3(side * 0.04, 0.18, 0.1)), 0.06, 0.06, CREAM)
				)
			end

			-- Crest down the back of the tank.
			local tank = rig.node("tank")
			for _, y in { 0.2, 0, -0.2 } do
				local spike = box(G, 0.05, 0.16, 0.16, GOLD, 0, y, -0.18)
				spike.rotation.x = math.pi / 4
				tank:add(spike)
			end

			-- Tail: red blocks curling out behind, ending in a golden tuft.
			local torso = rig.node("torso")
			local t1, t2, t3 = G.v3(-0.05, 0.05, -0.2), G.v3(-0.15, -0.22, -0.62), G.v3(-0.36, -0.3, -0.92)
			torso:add(P.blockLimb(t1, t2, 0.2, 0.2, RED_DARK), P.blockLimb(t2, t3, 0.14, 0.14, RED_DARK))
			for _, spread in { -0.5, 0, 0.5 } do
				torso:add(P.blockLimb(t3, t3:clone():add(G.v3(-0.18 + spread * 0.1, 0.06 + spread * 0.12, -0.14 - spread * 0.1)), 0.09, 0.05, GOLD))
			end

			-- Dragon head for a nozzle: the pilot flame comes out between the jaws.
			local weapon = rig.node("weapon")
			local m = MUZZLE
			weapon:add(
				box(G, 0.3, 0.28, 0.26, GOLD, m.x, m.y + 0.04, m.z - 0.24),
				box(G, 0.22, 0.11, 0.28, GOLD, m.x, m.y + 0.1, m.z - 0.02),
				box(G, 0.2, 0.06, 0.24, GOLD_DARK, m.x, m.y - 0.1, m.z - 0.04),
				box(G, 0.06, 0.06, 0.04, JADE, m.x - 0.1, m.y + 0.14, m.z - 0.1),
				box(G, 0.06, 0.06, 0.04, JADE, m.x + 0.1, m.y + 0.14, m.z - 0.1)
			)
			for _, s in { -1, 1 } do
				local from = G.v3(m.x + s * 0.1, m.y + 0.16, m.z - 0.3)
				weapon:add(P.blockLimb(from, from:clone():add(G.v3(s * 0.08, 0.14, -0.18)), 0.05, 0.05, CREAM))
			end
		end,
	},
}
