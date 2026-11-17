--!nocheck
-- Skins of the Brócolis Tanque (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/broccoli-tank.ts). Colors and part names come from Models/broccoli-tank.luau.
-- The floret crown ("crown", inside "head") is a big blob in the middle, a ring of six around it
-- and two on top; hats sit on top of it, so the skins only dress its sides.
-- "head" holds the face block: 0.74 wide, 0.7 tall (from y = 0), 0.62 deep centered on z = 0.12
-- (front at z = 0.43). The chest front is at z = 0.36 in "torso" space and the neck at y = 0.9.

-- Colors of the original model.
local CROWN = 0x4fa83a
local CROWN_DARK = 0x3a8a2c
local STALK = 0x9bc53d
local STALK_DARK = 0x7ea52c
local PLATE = 0x4a6cd4
local STEEL = 0xa3afbf
local BOOT = 0x4e7d24

local WHITE = 0xffffff
local CREAM = 0xfff3d6 -- PALETTE.cream
local GOLD = 0xffb300 -- PALETTE.superGold
local RED = 0xd32f2f
local LEAF = 0x4caf50 -- PALETTE.leaf500
local SOIL = 0x1d2b1a -- PALETTE.soil900
local MINT = 0x7cfccf -- PALETTE.alienMint

-- The florets of the crown the skins hang things on: center and radius, in the crown's space.
-- `i` is the TS 0-based ring index.
local function ringFloret(i)
	local a = (i / 6) * math.pi * 2 + 0.3
	return { center = { math.cos(a) * 0.5, 0.12 + (i % 2) * 0.08, math.sin(a) * 0.45 }, radius = 0.34 }
end
local MIDDLE_FLORET = { center = { 0, 0.32, 0 }, radius = 0.5 }
local TOP_FLORET = { center = { 0.18, 0.7, 0.1 }, radius = 0.3 }

-- A point on the surface of a floret, in the direction `toward`.
local function onFloret(floret, toward)
	local x, y, z = toward[1], toward[2], toward[3]
	local l = math.sqrt(x * x + y * y + z * z)
	local k = floret.radius * 0.88 / l
	local c = floret.center
	return { c[1] + x * k, c[2] + y * k, c[3] + z * k }
end

-- Balls of one color at `points`, as a single mesh.
local function balls(G, points, radius, color)
	local geos = {}
	for _, p in points do
		table.insert(geos, G.sphere(radius):translate(p[1], p[2], p[3]))
	end
	return G.part(G.merge(table.unpack(geos)), color)
end

return {
	-- Cauliflower: the pale cousin. Cream florets on a lighter stalk, wrapped in its green leaves.
	["broccoli-cauliflower"] = {
		recolor = { [CROWN] = CREAM, [CROWN_DARK] = 0xe6d8ae, [STALK] = 0xc3e08f, [STALK_DARK] = 0xa3c76d },
		extras = function(rig, G, _P)
			-- Leaves cupping the crown from below, at the sides and the back (the face stays clear).
			for _, entry in { { 1.35, 1 }, { -1.4, 0.9 }, { 2.35, 0.95 }, { -2.45, 1.05 }, { 3.2, 0.9 } } do
				local angle, size = entry[1], entry[2]
				-- TS uses rotation order 'YXZ' (yaw, then pitch); Scene3 is XYZ only, so the
				-- yaw goes on a wrapper group and the pitch + scale on the leaf itself.
				local yaw = G.group()
				yaw.position:set(math.sin(angle) * 0.76, -0.04, math.cos(angle) * 0.72)
				yaw.rotation.y = angle
				local leaf = G.part(G.cone(0.32, 0.66, 5), LEAF, { flat = true })
				leaf.scale:set(size, size, 0.3 * size)
				leaf.rotation.x = 0.55
				yaw:add(leaf)
				rig.node("crown"):add(yaw)
			end
		end,
	},

	-- Walking Christmas tree: pine-green florets with baubles and a string of lights, and a scarf.
	["broccoli-xmas"] = {
		recolor = { [CROWN] = 0x2e7d32, [CROWN_DARK] = 0x1f5c26 },
		extras = function(rig, G, _P)
			local crown = rig.node("crown")
			-- String of lights hung around the florets, a bit crooked.
			local wireRadius = 0.83
			local wire = G.part(G.torus(wireRadius, 0.016, 4, 24), SOIL)
			local string = G.group()
			string.position.y = 0.2
			string.rotation:set(0.1, 0, 0.16)
			string.scale.z = 0.94
			wire.rotation.x = math.pi / 2
			string:add(wire)
			local bulbs = { {}, {}, {}, {} }
			local bulbCount = 12
			for i = 0, bulbCount - 1 do
				local a = (i / bulbCount) * math.pi * 2 + 0.2
				table.insert(bulbs[i % 4 + 1], { math.cos(a) * wireRadius, -0.03, math.sin(a) * wireRadius })
			end
			local lightColors = { GOLD, MINT, RED, CREAM }
			for i, points in bulbs do
				string:add(balls(G, points, 0.07, lightColors[i]))
			end
			crown:add(string)
			-- Baubles on the sides of the florets (nothing on the very top: that is where hats go).
			local gold = balls(G, {
				onFloret(ringFloret(1), { 0.3, -0.2, 1 }),
				onFloret(ringFloret(3), { -1, 0.2, -0.3 }),
				onFloret(TOP_FLORET, { 0.9, 0, 0.5 }),
			}, 0.1, GOLD)
			local red = balls(G, {
				onFloret(ringFloret(2), { -0.6, 0.3, 0.8 }),
				onFloret(ringFloret(5), { 0.7, 0.3, -0.7 }),
				onFloret(MIDDLE_FLORET, { 0.35, 0.45, 0.85 }),
			}, 0.1, RED)
			local cream = balls(G, {
				onFloret(ringFloret(0), { 1, 0.4, 0.3 }),
				onFloret(ringFloret(4), { 0, 0.3, -1 }),
				onFloret(MIDDLE_FLORET, { -0.45, 0.5, 0.75 }),
			}, 0.1, CREAM)
			crown:add(gold, red, cream)
			-- Chunky scarf around the neck, with one end hanging over the chest.
			local torso = rig.node("torso")
			local scarf = G.part(G.box(0.9, 0.18, 0.8), RED, { flat = true })
			scarf.position:set(0, 0.97, 0.1)
			local stripe = G.part(G.box(0.92, 0.05, 0.82), CREAM, { flat = true })
			scarf:add(stripe)
			local scarfEnd = G.part(G.box(0.22, 0.42, 0.07), RED, { flat = true })
			scarfEnd.position:set(-0.24, 0.74, 0.46)
			scarfEnd.rotation:set(0.1, -0.2, 0.12)
			local fringe = G.part(G.box(0.23, 0.09, 0.075), CREAM)
			fringe.position.y = -0.2
			scarfEnd:add(fringe)
			torso:add(scarf, scarfEnd)
		end,
	},

	-- Zen bonsai: a pruned little tree. Wooden trunk, moss-green pads, a hachimaki on the forehead,
	-- training wire on one branch and a glazed pot (mended with gold) for shorts.
	["broccoli-bonsai"] = {
		recolor = {
			[CROWN] = 0x6f8f3a,
			[CROWN_DARK] = 0x556f2b,
			[STALK] = 0x8d5a3b,
			[STALK_DARK] = 0x6b4226,
			[PLATE] = 0x6b4226,
			[STEEL] = 0x6f8f3a,
			[BOOT] = 0x3b2a20,
		},
		hide = { "shorts" },
		extras = function(rig, G, _P)
			-- The pot, worn at the hips: the legs come out through the bottom.
			local POT = 0x2e6f73
			local pot = G.part(G.box(1.12, 0.3, 0.8), POT, { flat = true })
			pot.position.y = 0.66
			local base = G.part(G.box(0.96, 0.22, 0.68), POT, { flat = true })
			base.position.y = -0.24
			local rim = G.part(G.box(1.22, 0.1, 0.9), 0x3d8a8c, { flat = true })
			rim.position.y = 0.18
			pot:add(base, rim)
			-- Kintsugi: a crack mended with gold on the front.
			local crack = G.part(
				G.merge(
					G.box(0.035, 0.16, 0.02):rotateZ(0.5):translate(0.04, 0.12, 0),
					G.box(0.035, 0.16, 0.02):rotateZ(-0.6):translate(0.04, 0, 0),
					G.box(0.035, 0.15, 0.02):rotateZ(0.4):translate(0.05, -0.12, 0)
				),
				GOLD
			)
			crack.position:set(-0.1, 0.56, 0.41)
			rig.node("body"):add(pot, crack)

			-- Hachimaki: white band with a red dot, knotted at the back.
			local head = rig.node("head")
			local band = G.part(G.box(0.79, 0.1, 0.67), WHITE, { flat = true })
			band.position:set(0, 0.52, 0.12)
			local dot = G.part(G.box(0.08, 0.08, 0.02), RED, { flat = true })
			dot.position:set(0, 0.52, 0.465)
			local knot = G.part(G.box(0.14, 0.12, 0.1), WHITE, { flat = true })
			knot.position:set(0.05, 0.52, -0.23)
			head:add(band, dot, knot)
			for idx, lean in { 0.35, -0.2 } do
				local i = idx - 1 -- TS map index (0-based)
				local tail = G.part(G.box(0.13, 0.5 - i * 0.1, 0.04):translate(0, -0.25 + i * 0.05, 0), WHITE, { flat = true })
				tail.position:set(0.05, 0.48, -0.26)
				tail.rotation:set(-0.4, 0, lean)
				head:add(tail)
			end

			-- A few blossoms on the sides of the pads.
			local blossoms = balls(G, {
				onFloret(ringFloret(2), { -0.7, 0.5, 0.6 }),
				onFloret(ringFloret(0), { 1, 0.5, 0.4 }),
				onFloret(ringFloret(3), { -1, 0.4, 0.2 }),
				onFloret(ringFloret(4), { 0.3, 0.4, -1 }),
				onFloret(MIDDLE_FLORET, { 0.5, 0.45, 0.8 }),
			}, 0.075, 0xf7a8c4)
			rig.node("crown"):add(blossoms)

			-- Copper training wire coiled around the right branch.
			local coils = {}
			for _, y in { -0.08, -0.18, -0.28 } do
				table.insert(coils, G.torus(0.24, 0.022, 4, 10):rotateX(math.pi / 2 + 0.28):translate(0, y, 0))
			end
			rig.node("arm-right"):add(G.part(G.merge(table.unpack(coils)), 0xc77b3a))
		end,
	},
}
