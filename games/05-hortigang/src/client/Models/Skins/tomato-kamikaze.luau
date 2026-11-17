--!nocheck
-- Skins of the Tomate Kamikaze (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/tomato-kamikaze.ts). Colors and node names come from
-- Models/tomato-kamikaze.luau.
-- "torso" has its origin at the hips: the body block spans y -0.04 to 0.38 (front at z = 0.24),
-- the dynamite "belt" sits at y 0.06. "head" (origin at the head's bottom, y 0.34 in torso space) is
-- a 1.0 x 0.78 x 0.88 box (front at z = 0.44) widened to 1.1 between y 0.11 and 0.67 and raised to
-- 0.86 in the middle; the face is centered at y 0.43 with the eyes 0.42 apart ("eye-right" at
-- x = +0.21) and the grin at y 0.22. The arms ("arm-left", "arm-right") hang 0.3 along -Y with the
-- cuff around y -0.23 and the fist at -0.39, turned forward into a guard.
-- Everything here hangs on the torso, the head or the arms, so it vanishes when he turns into sauce.

-- Colors of the original model.
local RED = 0xf2382c
local RED_DARK = 0xc62020
local GLOVE = 0xe53935
local CUFF = 0x4e342e
local LEAF = 0x5cbf3a
local LEAF_DARK = 0x3a8a2c
local FUSE = 0x4a2f1f
local BOOT = 0x5d4037
local SAUCE = 0xd32f2f
local SAUCE_DARK = 0xb71c1c

local BLACK = 0x1a1a1a -- PALETTE.outline
local WHITE = 0xffffff
local CREAM = 0xfff3d6 -- PALETTE.cream
local GOLD = 0xffb300 -- PALETTE.superGold
local CARROT = 0xff8a1f -- PALETTE.carrot500
local KETCHUP = 0xd32f2f

local FRONT = 0.44 -- z of the head's front face

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

return {
	-- Green tomato: picked too early. The body takes the green of the leaves, the stalk goes yellow,
	-- the sauce is green, and one cheek is already ripening.
	["tomato-green"] = {
		recolor = {
			[RED] = 0x6cc04a,
			[RED_DARK] = 0x3f9a35,
			[GLOVE] = 0x58b13e,
			[LEAF] = 0xe6cf52,
			[LEAF_DARK] = 0xb39b2d,
			[SAUCE] = 0x388e3c,
			[SAUCE_DARK] = 0x2e7d32,
		},
		extras = function(rig, G, _P)
			rig.node("head"):add(box(G, 0.24, 0.16, 0.03, CARROT, -0.34, 0.27, FRONT + 0.015))
		end,
	},

	-- Lucha libre: golden mask with the eyes showing through cream-rimmed holes, a champion's belt
	-- instead of the dynamite, taped wrists.
	["tomato-luchador"] = {
		hide = { "belt", "face" },
		extras = function(rig, G, P)
			local head = rig.node("head")
			-- The mask covers the head from the nose up; the grin stays out under it.
			head:add(box(G, 1.14, 0.52, 0.92, GOLD, 0, 0.52), box(G, 0.86, 0.12, 0.8, GOLD, 0, 0.82, -0.02))
			for _, side in { -1, 1 } do
				local rim = box(G, 0.34, 0.27, 0.02, CREAM, side * 0.21, 0.45, 0.47)
				rim.rotation.z = -side * 0.25
				rim:add(box(G, 0.27, 0.2, 0.02, RED, 0, 0, 0.006))
				head:add(rim)
			end
			-- Emblem on the forehead: a little green leaf.
			local emblem = box(G, 0.11, 0.11, 0.03, LEAF, 0, 0.68, 0.475)
			emblem.rotation.z = math.pi / 4
			head:add(emblem)
			local face = P.faceKit({ width = 0.42, eye = 0.2, mood = "angry", mouth = "grin", mouthY = -0.21, browTilt = 0.4 })
			face.position:set(0, 0.43, 0.48)
			head:add(face)

			-- Champion's belt: black strap, a big golden plate with a gem, two side plates.
			local torso = rig.node("torso")
			local plate = box(G, 0.32, 0.22, 0.05, GOLD, 0, 0.07, 0.3)
			local gem = G.part(G.octahedron(0.08), 0xff4d4d, { flat = true })
			gem.position.z = 0.03
			plate:add(gem)
			torso:add(box(G, 0.7, 0.14, 0.56, BLACK, 0, 0.06), plate)
			for _, side in { -1, 1 } do
				torso:add(box(G, 0.04, 0.12, 0.16, GOLD, side * 0.355, 0.06, 0.08))
			end

			-- Taped wrists, just above the fists.
			for _, name in { "arm-left", "arm-right" } do
				rig.node(name):add(box(G, 0.23, 0.07, 0.23, CREAM, 0, -0.25))
			end
		end,
	},

	-- Ketchup bottle mascot: a white label with a green stripe around the bottom of the head, white
	-- gloves and legs, red boots (and fuse: a squirt), a squeeze spout on the back of the head with
	-- a drop hanging, ketchup running down the label.
	["tomato-ketchup"] = {
		recolor = { [RED] = KETCHUP, [RED_DARK] = WHITE, [GLOVE] = 0xf2f2f2, [CUFF] = KETCHUP, [BOOT] = KETCHUP, [FUSE] = KETCHUP },
		hide = { "belt" },
		extras = function(rig, G, _P)
			local head = rig.node("head")
			-- Label and stripe, under the grin.
			head:add(box(G, 1.13, 0.15, 0.93, WHITE, 0, 0.085), box(G, 1.14, 0.045, 0.94, LEAF, 0, 0.05))
			-- Logo on the back: a little tomato with its leaf.
			head:add(box(G, 0.2, 0.18, 0.03, KETCHUP, 0, 0.36, -0.455), box(G, 0.14, 0.05, 0.03, LEAF, 0, 0.47, -0.455))
			-- Plastic shine.
			local shine = box(G, 0.07, 0.22, 0.02, WHITE, -0.36, 0.63, FRONT + 0.01)
			shine.rotation.z = -0.4
			head:add(shine)
			-- Ketchup running over the label, on the right.
			head:add(box(G, 0.07, 0.2, 0.03, KETCHUP, 0.3, 0.09, 0.47), box(G, 0.1, 0.09, 0.035, KETCHUP, 0.3, -0.02, 0.47))

			-- Spout on the back of the head, pointing up and back, with a drop at the tip.
			local spout = G.group()
			spout.position:set(0.24, 0.72, -0.3)
			spout.rotation.x = -0.6
			spout:add(
				box(G, 0.26, 0.12, 0.26, WHITE, 0, 0.06),
				box(G, 0.16, 0.12, 0.16, WHITE, 0, 0.17),
				box(G, 0.08, 0.14, 0.08, WHITE, 0, 0.29),
				box(G, 0.07, 0.09, 0.07, KETCHUP, 0, 0.39)
			)
			head:add(spout)
		end,
	},
}
