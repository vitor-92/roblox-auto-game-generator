--!nocheck
-- Port of packages/client/src/models/skins/blender-bot.ts
-- Skins of the Robô Liquidificador. Colors and part names come from Models/blender-bot.luau.
-- "torso" is the box body (0.85 x 0.85 x 0.6, bottom at y 0.025, front face at z 0.3) and "jar"
-- sits on it: glass from y 0.12 (radius 0.3) to the rim at y 0.92 (radius 0.42), lid on top.

-- Colors of the original model.
local RUST = 0x8d6e63
local RUST_DARK = 0x6d4c41
local PLATE = 0xbcaaa4
local STEEL = 0xb0bec5 -- PALETTE.robotSteel
local STEEL_DARK = 0x78909c
local LID = 0x9e2a2a
local SMOOTHIE = 0xe5737a
local CHUNK = 0xc62828
local GLASS = 0xe0f7fa
local PANEL = 0x26a69a
local KNOB = 0xd32f2f
local EYE_YELLOW = 0xffd54f
local BOOT = 0x4e342e

local CREAM = 0xfff3d6 -- PALETTE.cream
local GOLD = 0xffb300 -- PALETTE.superGold
local WHITE = 0xffffff

-- Radius of the glass at height y (jar space).
local function glassAt(y)
	return 0.3 + ((y - 0.12) / 0.8) * 0.12
end

return {
	-- A 50s kitchen appliance: pastel mint enamel, cream details, chrome pipes and a vanilla shake.
	["blender-retro"] = {
		recolor = {
			[RUST] = 0xa3e0c8,
			[RUST_DARK] = 0xcfd8dc,
			[PLATE] = CREAM,
			[STEEL_DARK] = CREAM,
			[LID] = 0x5fbfa2,
			[SMOOTHIE] = 0xffe7a8,
			[PANEL] = CREAM,
			[BOOT] = 0x5fbfa2,
		},
		extras = function(rig, G, _P)
			-- Chrome trim around the body, between the mouth and the control panel.
			local trim = G.part(G.box(0.9, 0.045, 0.66), 0xe3e9ec)
			trim.position.y = 0.31
			rig.node("torso"):add(trim)
		end,
	},

	-- Strawberry smoothie: the jar is full to the brim with pink, a striped straw pokes out through
	-- the side of the glass and a strawberry hangs on the rim.
	["blender-smoothie"] = {
		recolor = {
			[RUST] = 0xffe4d6,
			[RUST_DARK] = 0xf48fb1,
			[PLATE] = 0xf8bbd0,
			[STEEL_DARK] = 0xf06292,
			[LID] = 0xec407a,
			[SMOOTHIE] = 0xf06292,
			[GLASS] = 0xf8bbd0,
			[PANEL] = 0x81c784,
			[KNOB] = 0xec407a,
			[BOOT] = 0xc2185b,
		},
		extras = function(rig, G, _P)
			local jar = rig.node("jar")
			-- Foam up to the brim, over the smoothie of the original (which squashes in the super).
			local foam = G.part(G.cylinder(glassAt(0.84) - 0.03, glassAt(0.52) - 0.03, 0.32, 12), 0xf8bbd0)
			foam.position.y = 0.68
			-- Straw: leaves the jar through the side of the glass, leaning out and a little forward.
			local from = G.v3(0.12, 0.48, 0.05)
			local to = G.v3(0.76, 0.9, 0.3)
			local axis = G.v3():subVectors(to, from)
			local length = axis:length()
			local straw = G.group()
			straw.position:copy(from)
			straw:setRotationFromUnitVectors(G.v3(0, 1, 0), axis:normalize())
			local tube = G.part(G.cylinder(0.038, 0.038, length, 8), WHITE)
			tube.position.y = length / 2
			straw:add(tube)
			for i = 0, 3 do
				local stripe = G.part(G.cylinder(0.042, 0.042, 0.06, 8), 0xe53950)
				stripe.position.y = length - 0.07 - i * 0.12
				stripe.rotation.z = 0.35 -- Candy-cane slant.
				straw:add(stripe)
			end
			-- Strawberry hooked on the rim, front left.
			-- TS: berry.rotation.set(0, yaw, 0) then berry.rotateX(0.12) (a local pitch after the yaw);
			-- Scene3 Eulers are XYZ only, so the pitch lives on an inner group.
			local berry = G.group()
			berry.position:set(-0.4, 0.74, 0.42)
			berry.rotation:set(0, math.atan2(-0.4, 0.42), 0)
			local pitch = G.group()
			pitch.rotation.x = 0.12 -- Leaning out a little, so the crown shows from the front.
			berry:add(pitch)
			local fruit = G.part(G.cone(0.16, 0.32, 7), 0xe53950, { flat = true })
			fruit.rotation.x = math.pi
			local leaves = G.part(G.cone(0.15, 0.1, 5), 0x66bb6a, { flat = true })
			leaves.position.y = 0.2
			pitch:add(fruit, leaves)
			for _, xy in { { -0.05, 0.08 }, { 0.055, 0.05 }, { 0, -0.03 } } do
				local x, y = xy[1], xy[2]
				local seed = G.part(G.sphere(0.022), CREAM)
				seed.position:set(x, y, 0.16 * ((y + 0.16) / 0.32) * 0.88)
				pitch:add(seed)
			end
			jar:add(foam, straw, berry)
		end,
	},

	-- Collector's edition: matte black body, golden trim, blades, claws and shoes, jewels for
	-- buttons, champagne in the jar, a gold tooth and a golden bow tie at the neck.
	["blender-gold"] = {
		recolor = {
			[RUST] = 0x2b2d33,
			[RUST_DARK] = 0x3a3f45,
			[PLATE] = 0xc68400,
			[STEEL] = GOLD,
			[STEEL_DARK] = 0x15171a,
			[LID] = GOLD,
			[SMOOTHIE] = 0xffd76a,
			[CHUNK] = CREAM,
			[GLASS] = CREAM,
			[PANEL] = 0x15171a,
			[KNOB] = GOLD,
			[EYE_YELLOW] = CREAM,
			[BOOT] = GOLD,
		},
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			-- Golden trim along the top and bottom edges of the body.
			for _, y in { 0.865, 0.035 } do
				local trim = G.part(G.box(0.89, 0.045, 0.64), GOLD)
				trim.position.y = y
				torso:add(trim)
			end
			-- Bow tie at the neck (the jar base), a little crooked.
			local bow = G.group()
			bow.position:set(0, 0.95, 0.42)
			for _, side in { -1, 1 } do
				-- TS: 4-sided cone; Scene3 cones are round.
				local wing = G.part(G.cone(0.15, 0.26, 4), GOLD, { flat = true })
				wing.rotation.z = (side * math.pi) / 2
				wing.scale.z = 0.45
				wing.position.x = side * 0.15
				bow:add(wing)
			end
			local knot = G.part(G.box(0.09, 0.11, 0.1), 0xc68400, { flat = true })
			bow:add(knot)
			bow.rotation.z = -0.1
			torso:add(bow)
			-- Jewels for buttons: an emerald over the knob, a ruby and an amethyst beside it.
			for _, j in { { -0.24, 0.045, 0xe53950 }, { -0.12, 0.065, 0x2ecc71 }, { 0, 0.045, 0xab47bc } } do
				local x, size, color = j[1], j[2], j[3]
				local gem = G.part(G.octahedron(size), color, { flat = true })
				gem.position:set(x, 0.17, if x == -0.12 then 0.39 else 0.34)
				gem.scale.z = 0.7
				torso:add(gem)
			end
			-- Gold tooth.
			local tooth = G.part(G.box(0.055, 0.12, 0.02), GOLD)
			tooth.position:set(-0.1, 0.42, 0.35)
			torso:add(tooth)
		end,
	},
}
