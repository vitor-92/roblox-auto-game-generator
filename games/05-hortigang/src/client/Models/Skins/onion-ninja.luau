--!nocheck
-- Skins of the Cebola Ninja (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/onion-ninja.ts). Colors and node names come from Models/onion-ninja.luau.
-- "torso" has the feet at y = 0 (it leans from the hips): the body block spans y 0.34 to 0.70
-- (0.56 wide, 0.42 deep: front at z = 0.21, sides at x = ±0.28) with the sash at 0.4; the head
-- (0.86 wide, widened to 0.94 between 0.78 and 1.14; front at z = 0.4) spans 0.68 to 1.24 and
-- narrows to the tip up to 1.46 (hats sit there: skins leave it alone). "band" holds the headband
-- (y 1.1 to 1.25, its front at z = 0.41) and the face (eyes at y 0.95, 0.36 apart); the mouth is
-- at 0.8. The arms come out of the sides at (±0.31, 0.62) and hang 0.3 along -Y; "grip-right" is in
-- the right fist, with the knife standing along +Y.
-- While she is cloaked the model draws every part, these included, as a see-through shadow.

-- Colors of the original model.
local C = {
	bulb = 0x9b4fd1,
	layer = 0x7b3bb0,
	tip = 0x8a44c2,
	sprout = 0xb36ae6,
	sproutLeaf = 0x6f35a5,
	band = 0x3a2350,
	tail = 0x2e1b40,
	body = 0x8040b8,
	sash = 0xec5f9b,
	arm = 0x8e44c4,
	leg = 0x6a2f9a,
	hand = 0x2a2630,
	boot = 0x221c2a,
}

local GOLD = 0xffb300 -- PALETTE.superGold
local CREAM = 0xfff3d6 -- PALETTE.cream
local STEEL = 0xcfd8dc

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

-- A square ring lying flat around the origin: four bars, `bite` shortens the front-right one.
local function squareRing(G, w, d, bar, color, bite)
	local g = G.group()
	bite = bite or 0
	g:add(
		box(G, w - bite, bar, bar, color, -bite / 2, 0, d / 2 - bar / 2),
		box(G, w, bar, bar, color, 0, 0, -d / 2 + bar / 2),
		box(G, bar, bar, d, color, -w / 2 + bar / 2, 0, 0),
		box(G, bar, bar, d - bite, color, w / 2 - bar / 2, 0, -bite / 2)
	)
	return g
end

return {
	-- Red onion: a purple-red bulb with pale lines between its layers, a green sprout, and a white headband.
	["onion-red"] = {
		recolor = {
			[C.bulb] = 0xb0204a,
			[C.layer] = 0xedc7dc,
			[C.tip] = 0x8a1838,
			[C.sprout] = 0x5cbf3a,
			[C.sproutLeaf] = 0x3a8a2c,
			[C.body] = 0x8e1c40,
			[C.arm] = 0x9c2048,
			[C.leg] = 0x711b3a,
			[C.band] = 0xf7f1f8,
			[C.tail] = 0xe6dcea,
		},
	},

	-- Samurai: red headband with a golden crest, shoulder plates, a skirt of armor plates under a
	-- sash, and a katana instead of the kitchen knives (its scabbard on the left hip).
	["onion-samurai"] = {
		recolor = { [C.band] = 0xb3202c, [C.tail] = 0x9c1b26 },
		hide = { "knife-left", "knife-right" },
		extras = function(rig, G, P)
			local torso = rig.node("torso")
			local ARMOR = 0x3a3340
			local ARMOR_LIGHT = 0x554b5e
			local SASH = 0xe8d9b0
			local SCABBARD = 0x2b2530

			-- Skirt: plates hanging from the sash all around, with a golden hem.
			for i, x in { -0.14, 0.14 } do
				local color = if i == 1 then ARMOR else ARMOR_LIGHT
				torso:add(box(G, 0.27, 0.2, 0.03, color, x, 0.29, 0.245), box(G, 0.27, 0.2, 0.03, color, x, 0.29, -0.245))
			end
			for _, side in { -1, 1 } do
				torso:add(box(G, 0.03, 0.2, 0.42, if side < 0 then ARMOR_LIGHT else ARMOR, side * 0.315, 0.29, 0))
			end
			torso:add(box(G, 0.6, 0.04, 0.52, GOLD, 0, 0.19), box(G, 0.64, 0.09, 0.5, SASH, 0, 0.41), box(G, 0.11, 0.11, 0.1, SASH, -0.2, 0.41, 0.25))

			-- Shoulder plates: three slats each, stepping down and out.
			for _, side in { -1, 1 } do
				local pad = G.group()
				pad.position:set(side * 0.3, 0.72, 0)
				pad.rotation.z = -side * 0.45
				for i = 0, 2 do
					local color = if i == 2 then GOLD elseif i == 1 then ARMOR_LIGHT else ARMOR
					pad:add(box(G, 0.14, 0.05, 0.42 - i * 0.03, color, side * (0.04 + i * 0.1), -i * 0.015, 0))
				end
				torso:add(pad)
			end

			-- Golden crest on the forehead, a V above the headband (not on top).
			local band = rig.node("band")
			for _, side in { -1, 1 } do
				local horn = box(G, 0.05, 0.2, 0.04, GOLD, side * 0.07, 1.32, 0.42)
				horn.rotation.z = -side * 0.5
				band:add(horn)
			end
			band:add(box(G, 0.09, 0.07, 0.05, GOLD, 0, 1.24, 0.43))

			-- Katana in the right fist: long handle, golden guard, long blade.
			local katana = G.group()
			katana:add(
				box(G, 0.06, 0.26, 0.05, ARMOR, 0, 0.01, 0),
				box(G, 0.07, 0.05, 0.06, GOLD, 0, -0.07, 0),
				box(G, 0.15, 0.03, 0.15, GOLD, 0, 0.15, 0),
				box(G, 0.07, 0.6, 0.025, STEEL, 0.005, 0.47, 0),
				box(G, 0.04, 0.12, 0.024, STEEL, 0.02, 0.81, 0)
			)
			rig.node("grip-right"):add(katana)

			-- Its scabbard through the sash on the left hip, pointing back.
			local mouthEnd = G.v3(-0.3, 0.46, 0.16)
			local tipEnd = G.v3(-0.4, 0.28, -0.52)
			torso:add(P.blockLimb(mouthEnd, tipEnd, 0.07, 0.05, SCABBARD))
			local cap = box(G, 0.08, 0.08, 0.08, GOLD)
			cap.position:copy(tipEnd)
			local collar = box(G, 0.08, 0.08, 0.08, GOLD)
			collar.position:copy(mouthEnd)
			torso:add(cap, collar)
		end,
	},

	-- Onion rings: she is breaded and fried. Golden crumbed body, fried rings around the belly and
	-- the head (someone took a bite of one) and on the arms, a ketchup headband and a little pot of
	-- sauce at the waist.
	["onion-rings"] = {
		recolor = {
			[C.bulb] = 0xe2a03c,
			[C.layer] = 0xbf7a22,
			[C.tip] = 0xc98628,
			[C.body] = 0xd08a30,
			[C.arm] = 0xd9953a,
			[C.leg] = 0xcf8a30,
			[C.band] = 0xb3261e,
			[C.tail] = 0xa02019,
			[C.boot] = 0x6d4c41,
			[C.hand] = 0x8a5a2b,
		},
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			local RING = 0xf2c468
			local CRUMB = 0xf7dc9a
			local SAUCE = 0xb3261e

			-- Crumbs of breading stuck on the head and the body (clear of the face).
			for i, c in {
				{ -0.3, 0.72, 0.4 },
				{ 0.34, 0.75, 0.4 },
				{ 0.48, 0.9, 0.1 },
				{ -0.48, 1.0, -0.2 },
				{ 0.2, 1.3, -0.3 },
				{ -0.2, 1.0, -0.41 },
				{ 0.25, 0.85, -0.41 },
				{ -0.12, 0.6, 0.22 },
				{ 0.15, 0.48, -0.22 },
			} do
				local crumb = box(G, 0.05, 0.05, 0.05, CRUMB, c[1], c[2], c[3])
				crumb.rotation:set(i, i * 2, 0.5)
				torso:add(crumb)
			end

			-- A big ring low around the belly, with a bite taken out of it, and one tossed over the tip.
			local belly = squareRing(G, 0.76, 0.62, 0.1, RING, 0.22)
			belly.position.y = 0.54
			belly.rotation:set(-0.05, -0.3, 0.07)
			local top = squareRing(G, 0.8, 0.74, 0.09, RING)
			top.position:set(0.015, 1.3, -0.01)
			top.rotation:set(0.06, 0.2, -0.11)
			torso:add(belly, top)
			-- Small ones on the arms, like bracelets.
			for _, entry in { { "arm-left", -0.16 }, { "arm-right", -0.12 } } do
				local bracelet = box(G, 0.2, 0.07, 0.2, RING, 0, entry[2], 0)
				bracelet.rotation.z = 0.15
				rig.node(entry[1]):add(bracelet)
			end

			-- The pot of sauce hanging at the waist.
			local pot = G.group()
			pot.position:set(-0.24, 0.32, 0.22)
			pot.rotation:set(0, -0.6, 0.1)
			pot:add(box(G, 0.17, 0.14, 0.17, CREAM), box(G, 0.14, 0.03, 0.14, SAUCE, 0, 0.07, 0))
			torso:add(pot)
		end,
	},
}
