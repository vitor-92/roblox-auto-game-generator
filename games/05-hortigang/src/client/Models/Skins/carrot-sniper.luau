--!nocheck
-- Skins of the Cenoura Sniper (blocky toy style, docs/ART-STYLE.md). Colors and node names come from
-- Models/carrot-sniper.luau. The face parts hang on "head": a 0.8 x 0.72 box (front at z = 0.36)
-- whose bottom is the head's origin; the face is centered at y = 0.46 with the eyes 0.36 apart
-- ("eye-right" at x = +0.18), the headband spans y 0.655-0.785.

-- Colors of the original model.
local ORANGE = 0xff8a1f -- PALETTE.carrot500
local ORANGE_DARK = 0xf07818
local BANDANA = 0x4a2f1f
local LEATHER = 0x6b4423
local POUCH = 0x9c6b43
local BUCKLE = 0xd9a441
local GLOVE = 0x8d5a3b
local BOOT = 0x5d4037
local SOLE = 0x3e2a22
local GUN = 0x8bd13a
local GUN_DARK = 0x3a3f45
local MUZZLE = 0x3d8bff -- PALETTE.teamBlue
local TIP = 0xf57c00

local BLACK = 0x1a1a1a -- PALETTE.outline
local WHITE = 0xffffff
local GOLD = 0xffb300 -- PALETTE.superGold

local FACE_Y = 0.46
local FRONT = 0.36 -- z of the head's front face
local SIDE = 0.4 -- x of the head's side faces

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

return {
	-- Purple carrot (they exist): same carrot, another crop.
	["carrot-purple"] = {
		recolor = { [ORANGE] = 0x8e44ad, [ORANGE_DARK] = 0x6a3391, [BANDANA] = 0xffc928 },
	},

	-- Pirate: eye patch, black bandana with a skull, wooden blunderbuss with a golden mouth, a parrot on the shoulder.
	["carrot-pirate"] = {
		recolor = { [BANDANA] = 0x2b2b2b, [GUN] = 0x8d5a3b, [GUN_DARK] = 0x5d4037, [MUZZLE] = 0xb8862b, [TIP] = GOLD },
		hide = { "eye-right", "brow", "goggles" },
		extras = function(rig, G, P)
			local head = rig.node("head")
			-- Eye patch with its strap across the forehead and around the side.
			head:add(box(G, 0.24, 0.22, 0.05, BLACK, 0.18, FACE_Y, FRONT + 0.025))
			head:add(P.blockLimb(G.v3(0.16, FACE_Y + 0.06, FRONT + 0.02), G.v3(-SIDE - 0.01, FACE_Y + 0.2, FRONT + 0.02), 0.045, 0.02, BLACK))
			head:add(box(G, 0.02, 0.045, 0.72, BLACK, SIDE + 0.01, FACE_Y + 0.02, 0))
			-- Skull on the bandana.
			local skull = box(G, 0.13, 0.11, 0.03, WHITE, -0.06, 0.72, FRONT + 0.035)
			skull:add(box(G, 0.03, 0.03, 0.02, BLACK, -0.03, 0.01, 0.015), box(G, 0.03, 0.03, 0.02, BLACK, 0.03, 0.01, 0.015))
			head:add(skull)
			-- Golden earring.
			local earring = G.part(G.torus(0.05, 0.014, 5, 10), GOLD)
			earring.position:set(-SIDE - 0.02, 0.24, 0.05)
			earring.rotation.y = math.pi / 2
			head:add(earring)
			-- Blocky parrot on the left shoulder pad.
			local parrot = G.group()
			parrot.position:set(-0.55, 1.19, -0.02)
			parrot.rotation:set(0, -0.5, 0.12)
			parrot:add(
				box(G, 0.16, 0.22, 0.17, 0x43a047),
				box(G, 0.14, 0.13, 0.14, 0x66bb6a, 0, 0.17, 0.02),
				box(G, 0.06, 0.07, 0.08, 0xffc928, 0, 0.15, 0.12),
				box(G, 0.02, 0.03, 0.03, BLACK, 0.07, 0.19, 0.05),
				box(G, 0.02, 0.03, 0.03, BLACK, -0.07, 0.19, 0.05)
			)
			local tail = box(G, 0.08, 0.22, 0.04, 0xef5350, 0, -0.16, -0.08)
			tail.rotation.x = -0.5
			parrot:add(tail)
			rig.node("torso"):add(parrot)
		end,
	},

	-- Secret agent: black suit and tie, sunglasses, silenced rifle.
	["carrot-agent"] = {
		recolor = {
			[ORANGE_DARK] = 0x23262b,
			[BANDANA] = 0x23262b,
			[LEATHER] = 0x15171a,
			[POUCH] = 0x2b2f35,
			[BUCKLE] = 0xc0c6cc,
			[GLOVE] = 0xf5f5f5,
			[BOOT] = 0x15171a,
			[SOLE] = 0x0d0e10,
			[GUN] = 0x2b2f35,
			[GUN_DARK] = 0x15171a,
			[MUZZLE] = 0x9aa4ad,
			[TIP] = 0x15171a,
		},
		hide = { "goggles", "bandolier" },
		extras = function(rig, G, P)
			local torso = rig.node("torso")
			-- White shirt front between the lapels, red tie.
			local front = 0.22 -- z of the chest's front face
			torso:add(box(G, 0.22, 0.42, 0.02, WHITE, 0, 0.9, front + 0.01))
			for _, side in { -1, 1 } do
				local lapel = box(G, 0.09, 0.4, 0.03, 0x15171a, side * 0.13, 0.92, front + 0.02)
				lapel.rotation.z = side * 0.25
				torso:add(lapel)
			end
			torso:add(box(G, 0.08, 0.3, 0.025, 0xc62828, 0, 0.84, front + 0.03))
			torso:add(box(G, 0.1, 0.07, 0.035, 0xc62828, 0, 1.04, front + 0.03))
			-- Sunglasses over both eyes, with arms back to the ears.
			local head = rig.node("head")
			local glasses = G.group()
			glasses.position:set(0, FACE_Y, FRONT + 0.06)
			glasses.rotation.z = -0.04
			glasses:add(
				box(G, 0.28, 0.19, 0.04, BLACK, -0.18, 0, 0),
				box(G, 0.27, 0.18, 0.04, BLACK, 0.18, 0, 0),
				box(G, 0.1, 0.04, 0.03, BLACK, 0, 0.04, 0)
			)
			local shine = box(G, 0.07, 0.025, 0.02, WHITE, -0.22, 0.04, 0.025)
			shine.rotation.z = 0.5
			glasses:add(shine)
			head:add(glasses)
			for _, side in { -1, 1 } do
				head:add(box(G, 0.02, 0.035, 0.42, BLACK, side * (SIDE + 0.01), FACE_Y + 0.03, FRONT - 0.18))
			end
			-- Earpiece and its coiled wire down to the collar.
			head:add(box(G, 0.04, 0.07, 0.07, WHITE, SIDE + 0.02, 0.36, -0.06))
			head:add(P.blockLimb(G.v3(SIDE + 0.02, 0.33, -0.06), G.v3(SIDE - 0.06, -0.02, -0.12), 0.018, 0.018, WHITE))
			-- Silencer on the rifle.
			local silencer = G.part(G.cylinder(0.1, 0.1, 0.32, 8), 0x15171a)
			silencer.rotation.x = math.pi / 2
			silencer.position:set(0, 0.02, 1.56)
			rig.node("weapon"):add(silencer)
		end,
	},
}
