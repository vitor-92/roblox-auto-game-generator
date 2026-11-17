--!nocheck
-- Port of packages/client/src/models/skins/et-abductor.ts
-- Skins of the ET Abdutor. Colors and part names come from Models/et-abductor.luau.
-- "body" is the alien sitting in the saucer (y 0 is the top of the disk; the torso shows up to about
-- y 0.4, where the head starts); "head" is centered on the skull, an egg of radii 0.42 x 0.47 x 0.39;
-- "saucer" spins, and its flat top (y 0.11) shows between the dome (radius 0.62) and the rim (0.85).

-- Colors of the original model.
local SKIN = 0x5fd3a6
local SKIN_DARK = 0x3fae86
local EYE = 0x2a1b3d
local EYE_SHINE = 0xb39ddb
local GLOW = 0x7cfccf -- PALETTE.alienMint
local CYAN = 0x4dd0e1
local SAUCER = 0x78909c
local SAUCER_DARK = 0x546e7a
local DOME = 0xb2ebf2
local GUN = 0xcfd8dc

local BLACK = 0x1a1a1a -- PALETTE.outline
local WHITE = 0xffffff
local CREAM = 0xfff3d6 -- PALETTE.cream
local GOLD = 0xffb300 -- PALETTE.superGold
local STEEL = 0xb0bec5 -- PALETTE.robotSteel

local SHIRT = 0xff8a1f -- PALETTE.carrot500
local MUD = 0x7a4b2a

return {
	-- Bubblegum: pink alien with purple antennae in a lilac saucer, blowing a gum bubble.
	["et-bubblegum"] = {
		recolor = {
			[SKIN] = 0xff7eb6,
			[SKIN_DARK] = 0x8e44ad,
			[GLOW] = 0xe1a8ff,
			[CYAN] = 0xff4fa3,
			[SAUCER] = 0xb39ddb,
			[SAUCER_DARK] = 0x7e57c2,
			[DOME] = 0xf3c4ff,
			[GUN] = 0xd1c4e9,
		},
		extras = function(rig, G, _P)
			-- Blown from the corner of the mouth away from the ray gun.
			local bubble = G.part(G.sphere(0.12), 0xffc1dd)
			bubble.position:set(-0.1, -0.22, 0.47)
			local shine = G.part(G.sphere(0.03), WHITE)
			shine.position:set(-0.15, -0.16, 0.56)
			rig.node("head"):add(bubble, shine)
		end,
	},

	-- Tourist on Earth: hawaiian shirt, a camera around the neck, white-framed sunglasses,
	-- a yellow water pistol and a saucer painted like a beach float.
	["et-tourist"] = {
		-- The eyes go black: behind the lenses they read as wraparound shades.
		recolor = { [EYE] = BLACK, [EYE_SHINE] = BLACK, [SAUCER] = CREAM, [SAUCER_DARK] = 0x26a69a, [CYAN] = GOLD, [GUN] = 0xffc928 },
		extras = function(rig, G, P)
			local body = rig.node("body")
			-- Untucked shirt, wider at the hem, with short sleeves.
			local function shirtRadius(y)
				return 0.31 - (0.07 * y) / 0.42
			end
			local shirt = G.part(G.cylinder(shirtRadius(0.42), shirtRadius(0), 0.42, 10), SHIRT, { flat = true })
			shirt.position.y = 0.21
			body:add(shirt, P.limb(G.v3(0.18, 0.3, 0), G.v3(0.25, 0.3, 0.14), 0.075, SHIRT))
			rig.node("arm"):add(P.limb(G.v3(0, 0, 0), G.v3(-0.15, 0.15, 0.04), 0.075, SHIRT))
			-- Flowers of the print: { angle around the body (0 = front), height, color }.
			local flowers = {
				{ -0.7, 0.1, CREAM },
				{ 0.75, 0.13, 0xff6fae },
				{ 2.4, 0.2, CREAM },
				{ -2.3, 0.24, 0xff6fae },
			}
			for _, f in flowers do
				local angle, y, color = f[1], f[2], f[3]
				local flower = G.part(G.sphere(0.075), color, { flat = true })
				local r = shirtRadius(y) - 0.02
				flower.position:set(math.sin(angle) * r, y, math.cos(angle) * r)
				body:add(flower)
			end
			-- Camera on its strap.
			local camera = G.part(G.box(0.2, 0.14, 0.1), 0x37474f, { flat = true })
			camera.position:set(-0.02, 0.2, 0.33)
			camera.rotation.z = 0.12
			local lens = G.part(G.cylinder(0.055, 0.065, 0.08, 10), STEEL)
			lens.rotation.x = math.pi / 2
			lens.position:set(-0.02, 0.2, 0.41)
			local strap = G.part(G.torus(0.25, 0.015, 4, 16), BLACK)
			strap.rotation.x = math.pi / 2 + 0.3
			strap.position:set(0, 0.33, 0.06)
			body:add(camera, lens, strap)

			-- White-framed sunglasses following the tilt of the eyes.
			local head = rig.node("head")
			for _, side in { -1, 1 } do
				local frame = G.part(G.cylinder(0.185, 0.185, 0.04, 12), WHITE)
				frame.rotation:set(math.pi / 2, 0, side * -0.45)
				frame.scale:set(1.2, 1, 0.8)
				frame.position:set(side * 0.19, 0.05, 0.43)
				local glass = G.part(G.cylinder(0.15, 0.15, 0.04, 12), BLACK)
				glass.rotation:copy(frame.rotation)
				glass.scale:copy(frame.scale)
				glass.position:set(side * 0.19, 0.05, 0.445)
				head:add(frame, glass)
			end
		end,
	},

	-- ET de Varginha (the 1996 sighting in Minas Gerais): oily brown skin, big red eyes, three
	-- crests on the head, and a saucer that has been rusting in a pasture ever since.
	["et-varginha"] = {
		recolor = {
			[SKIN] = MUD,
			[SKIN_DARK] = 0x4e2c17,
			[EYE] = 0xe53935,
			[EYE_SHINE] = 0xffccbc,
			[GLOW] = 0xff7043,
			[CYAN] = 0xffca28,
			[SAUCER] = 0xb4532a,
			[SAUCER_DARK] = 0x5d3a26,
			[DOME] = 0xd9c27a,
			[GUN] = 0x9e7b5a,
		},
		extras = function(rig, G, _P)
			local head = rig.node("head")
			-- Three lumps swelling out of the skull: one on each side and one on the forehead (the very
			-- top is left for hats).
			for _, side in { -1, 1 } do
				local lump = G.part(G.sphere(0.2), MUD)
				lump.scale:set(0.9, 1, 1.5)
				lump.rotation.z = side * -0.6
				lump.position:set(side * 0.27, 0.2, -0.04)
				head:add(lump)
			end
			local forehead = G.part(G.sphere(0.15), MUD)
			forehead.scale:set(0.9, 0.9, 1.3)
			forehead.rotation.x = 0.55
			forehead.position:set(0, 0.32, 0.19)
			head:add(forehead)
			-- Oily shine.
			for _, p in { { -0.19, 0.37, 0.14 }, { 0.36, 0.34, 0.06 } } do
				local shine = G.part(G.sphere(0.045), 0xe0b48a)
				shine.scale:set(1.5, 0.6, 0.9)
				shine.position:set(p[1], p[2], p[3])
				head:add(shine)
			end
			-- Bigger, rounder eyes over the original ones.
			for _, side in { -1, 1 } do
				local eye = G.part(G.sphere(0.19), 0xe53935)
				eye.scale:set(1.15, 0.92, 0.47)
				eye.rotation.z = side * -0.45
				eye.position:set(side * 0.19, 0.05, 0.335)
				head:add(eye)
			end
			-- Rusty saucer: steel patches riveted on and holes eaten through the paint.
			local saucer = rig.node("saucer")
			local function onDisk(mesh, angle, radius)
				mesh.position:set(math.cos(angle) * radius, 0.115, math.sin(angle) * radius)
				mesh.rotation.y = -angle + 0.2
				saucer:add(mesh)
			end
			onDisk(G.part(G.box(0.2, 0.03, 0.3), SAUCER, { flat = true }), 0.6, 0.72)
			onDisk(G.part(G.box(0.16, 0.03, 0.22), STEEL, { flat = true }), 3.9, 0.73)
			onDisk(G.part(G.cylinder(0.09, 0.09, 0.02, 7), 0x3e2723, { flat = true }), 2.2, 0.73)
			onDisk(G.part(G.cylinder(0.06, 0.06, 0.02, 6), 0x3e2723, { flat = true }), 5.2, 0.72)
		end,
	},
}
