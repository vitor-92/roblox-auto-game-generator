--!nocheck
-- Port of packages/client/src/models/skins/harvester-bot.ts
--
-- Skins of the Robô Colheitadeira. Colors and part names come from Models/harvester-bot.luau.
-- 'torso' holds the body (HARVESTER_BODY: x ±0.5, y 0.38 to 1.42, z -0.95 to 0.3), the 'cab' on top
-- of its front (HARVESTER_CAB; the cab group's origin is the middle of its floor, its windshield at
-- z 0.26 in it, with the eyes at (-0.18, 0.34) and (0.18, 0.36)), the 'roof' over it (origin at
-- the middle of the roof, the beacon at its back right) and the 'header' in front (HARVESTER_HEADER;
-- floor at y -0.42 in its group, back wall at z 0.08, front edge at z 0.64). The two big front
-- tires are at x ±0.67, their tops at y 1.0.
--
-- Approximations: the rust blotches are flattened spheres (TS: flattened icosahedra, same count);
-- the nest's torus is Scene3's ring of cylinders; the bird's beak is a round cone.

local harvester = require(script.Parent.Parent["harvester-bot"])
local C = harvester.HARVESTER_COLORS
local HARVESTER_HEADER = harvester.HARVESTER_HEADER
local W, FRONT = harvester.HARVESTER_BODY.width, harvester.HARVESTER_BODY.front
local CAB_DEPTH = harvester.HARVESTER_CAB.front - harvester.HARVESTER_CAB.back

local TRACTOR_RED = 0xb8432f -- PALETTE.tractorRed
local SUPER_GOLD = 0xffb300 -- PALETTE.superGold
local CREAM = 0xfff3d6 -- PALETTE.cream
local CARROT = 0xff8a1f -- PALETTE.carrot500

-- Colheitadeira Vermelha.
local RED = TRACTOR_RED
local RED_DARK = 0x8e3324

-- Sucata Enferrujada.
local RUST = 0xb0643a
local RUST_DARK = 0x6e3518
local RUST_LIGHT = 0xd98a4e
local PRIMER = 0x6f8f86
local TAPE = 0xcfcfc4
local GRIME = 0x3b3027
local TWIG = 0x7a5232
local BIRD = 0x8d6e63
local BIRD_BELLY = CREAM

-- Mecha da Safra.
local ARMOR = 0xf2f4f7
local GUNMETAL = 0x3a4250
local GUNMETAL_DARK = 0x2b313a
local GOLD = SUPER_GOLD
local GLOW = 0xffe14d
local VISOR = 0x1f2a36

-- An irregular blotch, flat on a surface that faces +Z, about `size` across.
local function blotch(G, size, seed)
	local geos = {}
	for k = 0, 2 do
		geos[k + 1] = G.icosahedron(size * (0.55 - k * 0.12))
			:scale(1.3, 0.9, 0.06)
			:rotateZ(seed + k * 1.9)
			:translate(
				math.cos(seed * 3 + k * 2.1) * size * 0.35,
				math.sin(seed * 2 + k * 1.7) * size * 0.25,
				0
			)
	end
	return G.merge(table.unpack(geos))
end

return {
	-- The same machine in tractor red, with silver hubs.
	["harvester-red"] = {
		recolor = {
			[C.paint] = RED,
			[C.paintDark] = RED_DARK,
			[C.bat] = 0xd9644a,
			[C.auger] = 0xc04a35,
			[C.hub] = 0xe3e0d6,
			[C.grain] = SUPER_GOLD,
		},
	},

	-- Thirty harvests without a wash: rusty paint with blotches, a primer-green replacement panel,
	-- tape on the header, a cracked windshield, black smoke and a bird nesting on the roof.
	["harvester-rust"] = {
		recolor = {
			[C.paint] = RUST,
			[C.paintDark] = RUST_DARK,
			[C.steel] = 0x8d8178,
			[C.steelDark] = 0x5a5049,
			[C.bat] = 0x9c6b43,
			[C.glass] = 0xa9c4bd,
			[C.roof] = 0xb9b2a0,
			[C.auger] = PRIMER,
			[C.hub] = 0x6d5a4a,
			[C.smoke] = 0x5b5753,
			[C.beacon] = 0xa86a3c,
			[C.plate] = PRIMER,
			[C.grain] = 0xc9a25a,
		},
		extras = function(rig, G, P)
			local F = require(script.Parent.Parent["farm-parts"])(G, P)
			local torso = rig.node("torso")
			-- Rust blotches on both sides and the back.
			for _, side in { -1, 1 } do
				local spots = G.group()
				spots.position:set(side * (W / 2 + 0.006), 0, 0)
				spots.rotation.y = side * (math.pi / 2)
				spots:add(
					G.part(
						G.merge(
							blotch(G, 0.34, 1 + side):translate(0.3, 0.75, 0),
							blotch(G, 0.26, 3 + side):translate(-0.45, 1.15, 0)
						),
						RUST_DARK,
						{ flat = true }
					),
					G.part(
						blotch(G, 0.18, 5 + side):translate(-0.1, 0.62, 0.008),
						RUST_LIGHT,
						{ flat = true }
					)
				)
				torso:add(spots)
			end
			-- A replacement panel in primer on the front of the body, bolted on crooked.
			local panel = G.group()
			panel.position:set(0.28, 1.2, FRONT + 0.012)
			panel.rotation.z = -0.12
			panel:add(G.part(G.box(0.3, 0.24, 0.02), PRIMER, { flat = true }))
			panel:add(F.bolts({
				{ -0.12, 0.09, 0.015 },
				{ 0.12, 0.09, 0.015 },
				{ -0.12, -0.09, 0.015 },
			}, C.bolt))
			torso:add(panel)
			-- A crack across the corner of the windshield.
			local crackGeos = {}
			for i, s in
				{
					{ 0.38, 0.58, 0.3, 0.52 },
					{ 0.3, 0.52, 0.33, 0.45 },
					{ 0.33, 0.45, 0.25, 0.4 },
					{ 0.3, 0.52, 0.22, 0.55 },
				}
			do
				local x0, y0, x1, y1 = s[1], s[2], s[3], s[4]
				local length = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
				crackGeos[i] = G.box(length, 0.015, 0.01)
					:rotateZ(math.atan2(y1 - y0, x1 - x0))
					:translate((x0 + x1) / 2, (y0 + y1) / 2, CAB_DEPTH / 2 + 0.006)
			end
			rig.node("cab"):add(G.part(G.merge(table.unpack(crackGeos)), GRIME))
			-- Tape over a split in the header's back wall.
			local tape = G.part(
				G.merge(G.box(0.34, 0.07, 0.01):rotateZ(0.5), G.box(0.34, 0.07, 0.01):rotateZ(-0.6)),
				TAPE
			)
			tape.position:set(-0.55, HARVESTER_HEADER.floor + 0.26, HARVESTER_HEADER.back + 0.04)
			rig.node("header"):add(tape)
			-- A bird's nest on the roof, with its owner.
			local nest = G.group("nest")
			nest.position:set(-0.2, 0.05, -0.06)
			nest:add(G.part(G.torus(0.12, 0.05, 4, 9):rotateX(math.pi / 2), TWIG, { flat = true }))
			local twigGeos = {}
			for k = 0, 3 do
				twigGeos[k + 1] = G.cylinder(0.01, 0.01, 0.26, 3)
					:rotateZ(math.pi / 2)
					:rotateY(k * 0.8)
					:translate(0, 0.03, 0)
			end
			nest:add(G.part(G.merge(table.unpack(twigGeos)), TWIG))
			local bird = G.group()
			bird.position:set(0, 0.08, 0)
			bird.rotation.y = 0.5
			bird:add(G.part(G.icosahedron(0.09):scale(1, 0.9, 1.15), BIRD, { flat = true }))
			local belly = G.part(G.icosahedron(0.06), BIRD_BELLY, { flat = true })
			belly.position:set(0, -0.02, 0.05)
			local head = G.part(G.icosahedron(0.06), BIRD, { flat = true })
			head.position:set(0, 0.09, 0.06)
			local beak = G.part(G.cone(0.022, 0.06, 4):rotateX(math.pi / 2), CARROT)
			beak.position:set(0, 0.08, 0.13)
			local tail = G.part(G.box(0.06, 0.02, 0.1):rotateX(-0.5), BIRD, { flat = true })
			tail.position:set(0, 0.04, -0.12)
			bird:add(belly, head, beak, tail)
			for _, side in { -1, 1 } do
				local e = P.eye(0.025, { pupilScale = 0.6 })
				e.position:set(side * 0.04, 0.11, 0.1)
				bird:add(e)
			end
			nest:add(bird)
			rig.node("roof"):add(nest)
		end,
	},

	-- An anime mecha of the harvest: white armor over gunmetal, gold trim and a gold V-fin crest,
	-- a dark visor with glowing eyes, shoulder plates over the tires and a wheat emblem on the chest.
	["harvester-mecha"] = {
		hide = { "beacon" },
		recolor = {
			[C.paint] = ARMOR,
			[C.paintDark] = GUNMETAL,
			[C.steel] = 0x5c6672,
			[C.steelDark] = GUNMETAL_DARK,
			[C.bat] = GOLD,
			[C.glass] = VISOR,
			[C.cabFrame] = GUNMETAL,
			[C.roof] = ARMOR,
			[C.eyeWhite] = GLOW,
			[C.wiper] = GOLD,
			[C.hub] = GOLD,
			[C.auger] = ARMOR,
			[C.exhaust] = GUNMETAL,
			[C.smoke] = 0xb8c7d9,
			[C.vent] = GOLD,
			[C.plate] = 0xc9d1da,
			[C.grain] = 0xffcf40,
		},
		extras = function(rig, G, _P)
			-- The V-fin on the front of the roof, and a gem at its root.
			local crest = G.group("v-fin")
			crest.position:set(0, 0.05, CAB_DEPTH / 2 + 0.08)
			crest.rotation.x = -0.25
			local finGeos = {}
			for i, side in { -1, 1 } do
				finGeos[i] = G.box(0.06, 0.5, 0.035):translate(0, 0.25, 0):rotateZ(-side * 0.75)
			end
			crest:add(G.part(G.merge(table.unpack(finGeos)), GOLD, { flat = true }))
			local gem = G.part(G.octahedron(0.07):scale(1, 1.2, 0.6), GLOW, { flat = true })
			gem.position.y = 0.02
			crest:add(gem)
			rig.node("roof"):add(crest)
			-- Shoulder plates over the front tires, with gold trim.
			local torso = rig.node("torso")
			for _, side in { -1, 1 } do
				local shoulder = G.group()
				shoulder.position:set(side * 0.74, 1.18, 0.02)
				shoulder.rotation.z = -side * 0.35
				shoulder:add(G.part(G.box(0.46, 0.12, 0.72), ARMOR, { flat = true }))
				local trim = G.part(G.box(0.06, 0.14, 0.74), GOLD, { flat = true })
				trim.position.x = side * 0.22
				shoulder:add(trim)
				torso:add(shoulder)
			end
			-- The emblem on the chest: a gold hexagon with a sheaf of wheat.
			local emblem = G.group()
			emblem.position:set(0, 1.18, FRONT + 0.02)
			emblem:add(
				G.part(G.cylinder(0.15, 0.15, 0.04, 6):rotateX(math.pi / 2), GOLD, { flat = true })
			)
			local sheafGeos = {}
			for _, turn in { -0.3, 0, 0.3 } do
				table.insert(
					sheafGeos,
					G.sphere(0.035)
						:scale(0.7, 1.4, 0.5)
						:translate(0, 0.06, 0)
						:rotateZ(turn)
						:translate(0, 0, 0.03)
				)
			end
			table.insert(sheafGeos, G.box(0.02, 0.12, 0.02):translate(0, -0.03, 0.03))
			emblem:add(G.part(G.merge(table.unpack(sheafGeos)), ARMOR, { flat = true }))
			torso:add(emblem)
		end,
	},
}
