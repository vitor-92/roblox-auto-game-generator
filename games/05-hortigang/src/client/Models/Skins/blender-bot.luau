--!nocheck
-- Skins of the Robô Liquidificador (blocky toy style, docs/ART-STYLE.md). Colors and node names come
-- from Models/blender-bot.luau.
-- "torso" has its origin at the hips: the chest is a 0.86 x 0.62 x 0.6 box from y 0.08 to 0.7 (front
-- at z = 0.3), the red "panel" sits on it at y 0.38. "jar" sits on the chest (its origin at torso
-- y 0.7): motor base from 0 to 0.16, the glass box 0.78 x 0.9 x 0.64 from 0.16 to 1.06 (front at
-- z = 0.32), the lid at y 1.13 (0.88 x 0.14 x 0.74). The face is on the smoothie's front (z = 0.26),
-- "mouth" is the grin.

-- Colors of the original model.
local BODY = 0xeef1f4
local BODY_DARK = 0xb8c2cc
local RED = 0xe53935
local LID = 0xd32f2f
local PANEL = 0xb71c1c
local DIAL = 0xfff3d6
local KNOB = 0x3a3f45
local LIGHT = 0xffd54f
local STEEL = 0xa3afbf
local STEEL_DARK = 0x5f6b78
local BOOT = 0x8a96a3
local SOLE = 0x4a525c
local GLASS = 0xe0f7fa
local SMOOTHIE = 0x7fd64a
local FOAM = 0xb5ef7a
local CHUNK = 0x4caf32
local BLADE = 0xc9d1d9

local CREAM = 0xfff3d6
local GOLD = 0xffb300 -- PALETTE.superGold
local WHITE = 0xffffff

local CHEST_FRONT = 0.3
local CHEST_W, CHEST_D = 0.86, 0.6

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

return {
	-- A 50s kitchen appliance: pastel mint enamel, cream details, chrome trim and a vanilla shake.
	["blender-retro"] = {
		recolor = {
			[BODY] = 0xa3e0c8,
			[BODY_DARK] = 0x7fcfb2,
			[RED] = 0x5fbfa2,
			[LID] = 0xf48fb1,
			[PANEL] = CREAM,
			[KNOB] = 0x5fbfa2,
			[LIGHT] = 0xf48fb1,
			[STEEL] = 0xe3e9ec,
			[STEEL_DARK] = 0xcfd8dc,
			[BOOT] = 0x5fbfa2,
			[SOLE] = 0x2f7f6a,
			[SMOOTHIE] = 0xffe7a8,
			[FOAM] = 0xfff6d8,
			[CHUNK] = 0xf3d98b,
		},
		extras = function(rig, G, _P)
			-- Chrome trim around the waist of the body.
			rig.node("torso"):add(box(G, CHEST_W + 0.04, 0.06, CHEST_D + 0.04, 0xe3e9ec, 0, 0.16, 0))
		end,
	},

	-- Strawberry smoothie: pink jar to the brim, a striped straw poking out of the lid and a
	-- strawberry hooked on the rim.
	["blender-smoothie"] = {
		recolor = {
			[BODY] = 0xffe4d6,
			[BODY_DARK] = 0xf8bbd0,
			[RED] = 0xf48fb1,
			[LID] = 0xec407a,
			[PANEL] = 0x81c784,
			[KNOB] = 0xc2185b,
			[STEEL_DARK] = 0xf06292,
			[BOOT] = 0xc2185b,
			[SOLE] = 0x880e4f,
			[SMOOTHIE] = 0xf06292,
			[FOAM] = 0xf8bbd0,
			[CHUNK] = 0xe53950,
			[GLASS] = 0xf8bbd0,
		},
		extras = function(rig, G, P)
			local jar = rig.node("jar")
			-- Straw: up through the lid, leaning out to the left, with red stripes.
			local from, to = G.v3(-0.14, 0.7, -0.08), G.v3(-0.42, 1.62, -0.02)
			local straw = P.blockLimb(from, to, 0.08, 0.08, WHITE)
			local length = G.v3():subVectors(to, from):length()
			for i = 0, 2 do
				straw:add(box(G, 0.09, 0.07, 0.09, 0xe53950, 0, length / 2 - 0.12 - i * 0.18, 0))
			end
			jar:add(straw)
			-- Strawberry hooked on the rim, front left.
			local berry = G.group()
			berry.position:set(-0.36, 1.0, 0.38)
			berry.rotation.z = 0.2
			berry:add(box(G, 0.22, 0.2, 0.18, 0xe53950), box(G, 0.14, 0.1, 0.12, 0xe53950, 0, -0.13, 0))
			for _, xy in { { -0.06, 0.04 }, { 0.05, -0.03 }, { -0.02, -0.08 } } do
				berry:add(box(G, 0.03, 0.03, 0.02, CREAM, xy[1], xy[2], 0.095))
			end
			berry:add(box(G, 0.24, 0.05, 0.2, 0x66bb6a, 0, 0.12, 0))
			local stem = P.blockLeaf(0.05, 0.1, 0x4caf50)
			stem.position.y = 0.14
			berry:add(stem)
			jar:add(berry)
		end,
	},

	-- Collector's edition: matte black body, golden trim, fists and boots, jewels for lamps,
	-- champagne in the jar, a golden bow tie at the neck and a gold tooth.
	["blender-gold"] = {
		recolor = {
			[BODY] = 0x2b2d33,
			[BODY_DARK] = 0x15171a,
			[RED] = 0x3a3f45,
			[LID] = GOLD,
			[PANEL] = 0x15171a,
			[DIAL] = GOLD,
			[KNOB] = 0x15171a,
			[LIGHT] = 0x2ecc71,
			[STEEL] = GOLD,
			[STEEL_DARK] = 0x15171a,
			[BOOT] = GOLD,
			[SOLE] = 0xc68400,
			[SMOOTHIE] = 0xffd76a,
			[FOAM] = CREAM,
			[CHUNK] = CREAM,
			[GLASS] = CREAM,
			[BLADE] = GOLD,
		},
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			-- Golden trim along the top and bottom edges of the body.
			for _, y in { 0.68, 0.11 } do
				torso:add(box(G, CHEST_W + 0.04, 0.05, CHEST_D + 0.04, GOLD, 0, y))
			end
			-- Bow tie at the neck, a little crooked.
			local bow = G.group()
			bow.position:set(0, 0.64, CHEST_FRONT + 0.06)
			bow.rotation.z = -0.1
			for _, side in { -1, 1 } do
				local wing = box(G, 0.16, 0.16, 0.06, GOLD, side * 0.11, 0)
				wing.rotation.z = math.pi / 4
				bow:add(wing)
			end
			bow:add(box(G, 0.08, 0.1, 0.08, 0xc68400))
			torso:add(bow)
			-- Jewels: a ruby and an amethyst over the dial (the lamps turn emerald).
			for _, j in { { -0.15, 0xe53950 }, { 0.03, 0xab47bc } } do
				local gem = G.part(G.octahedron(0.06), j[2], { flat = true })
				gem.position:set(j[1], 0.52, CHEST_FRONT + 0.07)
				torso:add(gem)
			end
			-- Gold tooth in the grin.
			rig.node("mouth"):add(box(G, 0.05, 0.06, 0.02, GOLD, -0.06, 0.025, 0.035))
		end,
	},
}
