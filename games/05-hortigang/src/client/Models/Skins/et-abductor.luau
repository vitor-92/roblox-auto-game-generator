--!nocheck
-- Skins of the ET Abdutor (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/et-abductor.ts). Colors and part names come from Models/et-abductor.luau.
-- "body" is the alien sitting in the saucer: the suit is a box 0.5 wide, 0.4 tall (y 0 to 0.4) and
-- 0.38 deep (front at z 0.19); "chest-gem" sits on that front at y 0.24. "head" is at y 0.74 of
-- "body": the skull is 0.8 wide (x ±0.4), from y -0.34 to 0.42, with the face at z 0.33; the eyes
-- are at (±0.18, 0.07), tilted ±0.32, and the mouth at (0.02, -0.14). The antennae and the top of
-- the head are where hats sit, so skins leave them alone. "saucer" spins: the purple ring on top
-- (radius 0.62) ends at y 0.15, and the grey disk (radius 0.86) shows around it at y 0.07.

-- Colors of the original model.
local SKIN = 0xa6e84e
local SKIN_DARK = 0x6fb43a
local EYE = 0x2a1b3d
local EYE_SHINE = 0xb39ddb
local GLOW = 0xd2f76a
local CYAN = 0x4dd0e1
local BEAM = 0x7cfccf -- PALETTE.alienMint
local SAUCER = 0xb9c2cf
local SAUCER_DARK = 0x5d4f80
local SAUCER_TOP = 0x9b59d0
local DOME = 0xb2ebf2
local GUN = 0xd5dbe3
local GUN_BODY = 0x7d45c4
local SUIT = 0x8e4fd6
local SUIT_LIGHT = 0xdcd3ee
local BELT = 0xf08c28

local BLACK = 0x1a1a1a -- PALETTE.outline
local WHITE = 0xffffff
local CREAM = 0xfff3d6 -- PALETTE.cream
local GOLD = 0xffb300 -- PALETTE.superGold
local STEEL = 0xb0bec5 -- PALETTE.robotSteel

local SHIRT = 0xff8a1f -- PALETTE.carrot500
local MUD = 0x7a4b2a

local FACE_Z = 0.33

return {
	-- Bubblegum: pink alien with purple antennae in a lilac saucer, blowing a gum bubble.
	["et-bubblegum"] = {
		recolor = {
			[SKIN] = 0xff7eb6,
			[SKIN_DARK] = 0x8e44ad,
			[GLOW] = 0xe1a8ff,
			[CYAN] = 0xff4fa3,
			[BEAM] = 0xffa6dc,
			[SAUCER] = 0xd1c4e9,
			[SAUCER_DARK] = 0x7e57c2,
			[SAUCER_TOP] = 0xff8cc6,
			[DOME] = 0xf3c4ff,
			[GUN] = 0xede4ff,
			[GUN_BODY] = 0xb06ad9,
			[SUIT] = 0xa66de0,
			[BELT] = 0xff4fa3,
		},
		extras = function(rig, G, _P)
			-- Blown from the corner of the mouth away from the ray gun.
			local bubble = G.part(G.sphere(0.14), 0xffc1dd)
			bubble.position:set(-0.12, -0.15, FACE_Z + 0.12)
			local shine = G.part(G.box(0.05, 0.05, 0.02), WHITE, { flat = true })
			shine.position:set(-0.17, -0.09, FACE_Z + 0.25)
			rig.node("head"):add(bubble, shine)
		end,
	},

	-- Tourist on Earth: hawaiian shirt, a camera around the neck, white-framed sunglasses,
	-- a yellow water pistol and a saucer painted like a beach float.
	["et-tourist"] = {
		-- The eyes go black: behind the lenses they read as wraparound shades.
		recolor = {
			[EYE] = BLACK,
			[EYE_SHINE] = BLACK,
			[SAUCER] = CREAM,
			[SAUCER_DARK] = 0x26a69a,
			[SAUCER_TOP] = 0xff6fae,
			[CYAN] = GOLD,
			[GUN] = 0xfff0a0,
			[GUN_BODY] = 0xffc928,
			[SUIT] = SHIRT,
			[SUIT_LIGHT] = CREAM,
			[BELT] = 0x8d6e63,
		},
		hide = { "chest-gem" },
		extras = function(rig, G, P)
			local body = rig.node("body")
			-- Flowers of the print on the shirt: { x, y, z, turn, color }.
			for _, f in {
				{ -0.14, 0.3, 0.195, 0, CREAM },
				{ 0.16, 0.13, 0.195, 0, 0xff6fae },
				{ 0.255, 0.26, 0.05, math.pi / 2, CREAM },
				{ -0.255, 0.16, -0.06, -math.pi / 2, 0xff6fae },
				{ 0.05, 0.25, -0.195, math.pi, CREAM },
			} do
				local flower = G.part(G.box(0.1, 0.1, 0.02), f[5], { flat = true })
				flower.position:set(f[1], f[2], f[3])
				flower.rotation:set(0, f[4], math.pi / 4)
				local middle = G.part(G.box(0.04, 0.04, 0.02), GOLD, { flat = true })
				middle.position.z = 0.01
				flower:add(middle)
				body:add(flower)
			end
			-- Camera on its strap.
			local camera = G.part(G.box(0.2, 0.14, 0.1), 0x37474f, { flat = true })
			camera.position:set(-0.02, 0.22, 0.25)
			camera.rotation.z = 0.12
			local lens = G.part(G.cylinder(0.055, 0.055, 0.08, 10):rotateX(math.pi / 2), STEEL)
			lens.position.z = 0.08
			camera:add(lens)
			body:add(camera)
			for _, side in { -1, 1 } do
				body:add(P.blockLimb(G.v3(side * 0.08, 0.27, 0.25), G.v3(side * 0.16, 0.44, 0.12), 0.025, 0.02, BLACK))
			end

			-- White-framed sunglasses following the tilt of the eyes.
			local head = rig.node("head")
			for _, side in { -1, 1 } do
				local frame = G.part(G.box(0.31, 0.21, 0.04), WHITE, { flat = true })
				frame.position:set(side * 0.18, 0.07, FACE_Z + 0.06)
				frame.rotation.z = side * 0.32
				local glass = G.part(G.box(0.25, 0.15, 0.03), BLACK, { flat = true })
				glass.position.z = 0.02
				frame:add(glass)
				head:add(frame)
			end
			local bridge = G.part(G.box(0.1, 0.04, 0.04), WHITE, { flat = true })
			bridge.position:set(0, 0.04, FACE_Z + 0.06)
			head:add(bridge)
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
			[BEAM] = 0xffb27a,
			[SAUCER] = 0xb4532a,
			[SAUCER_DARK] = 0x5d3a26,
			[SAUCER_TOP] = 0x8a5a3a,
			[DOME] = 0xd9c27a,
			[GUN] = 0x9e7b5a,
			[GUN_BODY] = 0x6d4c41,
			[SUIT] = 0x5d4a3a,
			[SUIT_LIGHT] = 0xa1887f,
		},
		extras = function(rig, G, _P)
			local head = rig.node("head")
			-- Three crests swelling out of the skull: one on each side and one on the forehead (the very
			-- top is left for hats).
			for _, side in { -1, 1 } do
				local crest = G.part(G.box(0.12, 0.3, 0.46), MUD, { flat = true })
				crest.position:set(side * 0.43, 0.2, -0.04)
				crest.rotation.z = -side * 0.35
				head:add(crest)
			end
			local forehead = G.part(G.box(0.2, 0.12, 0.3), MUD, { flat = true })
			forehead.position:set(0, 0.38, 0.12)
			forehead.rotation.x = 0.3
			head:add(forehead)
			-- Oily shine.
			for _, p in { { -0.2, 0.3, FACE_Z + 0.005 }, { 0.41, 0.06, 0.12 } } do
				local shine = G.part(G.box(0.1, 0.04, 0.02), 0xe0b48a, { flat = true })
				shine.position:set(p[1], p[2], p[3])
				shine.rotation.y = if p[1] > 0.4 then math.pi / 2 else 0
				head:add(shine)
			end
			-- Bigger, rounder eyes over the original ones.
			for _, side in { -1, 1 } do
				local eye = G.part(G.box(0.24, 0.2, 0.04), 0xe53935, { flat = true })
				eye.position:set(side * 0.18, 0.07, FACE_Z + 0.04)
				eye.rotation.z = side * 0.2
				local shine = G.part(G.box(0.06, 0.06, 0.02), 0xffccbc, { flat = true })
				shine.position:set(-side * 0.05, 0.04, 0.02)
				eye:add(shine)
				head:add(eye)
			end
			-- Rusty saucer: steel patches riveted on and holes eaten through the paint.
			local saucer = rig.node("saucer")
			local function onDisk(mesh, angle, radius)
				mesh.position:set(math.cos(angle) * radius, 0.075, math.sin(angle) * radius)
				mesh.rotation.y = -angle + 0.2
				saucer:add(mesh)
			end
			onDisk(G.part(G.box(0.18, 0.02, 0.24), 0x8a3d1e, { flat = true }), 0.6, 0.74)
			onDisk(G.part(G.box(0.16, 0.02, 0.2), STEEL, { flat = true }), 3.9, 0.74)
			onDisk(G.part(G.box(0.14, 0.02, 0.14), 0x3e2723, { flat = true }), 2.2, 0.74)
			onDisk(G.part(G.box(0.1, 0.02, 0.1), 0x3e2723, { flat = true }), 5.2, 0.74)
		end,
	},
}
