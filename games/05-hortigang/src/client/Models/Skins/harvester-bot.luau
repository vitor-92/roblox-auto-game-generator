--!nocheck
-- Skins of the Robô Colheitadeira (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/harvester-bot.ts). Colors and node names come from Models/harvester-bot.luau.
--
-- Geometry the extras use ('torso' space, model units): the body is HARVESTER_BODY (x ±0.5,
-- y 0.4 to 1.36, z -0.92 to 0.3). The 'cab' group's origin is the middle of the cab's floor
-- (HARVESTER_CAB: 0.82 wide, 0.62 tall). The 'windshield' group is hinged at the cab's bottom front
-- edge and leans back: its +Y runs up the glass (0.65 long), its front surface is at z 0.01. The
-- 'face' group sits on it 0.4 up: eyes at x ±0.22 (0.23 wide), the grin 0.24 below them. The
-- 'roof' group's origin is the middle of the roof slab (top at y 0.05, front edge at z 0.23), the
-- beacon on its back right. The 'header' group's origin is its hinge: floor at y -0.4, back wall at z 0.08, front
-- edge at z 0.64, 2.0 wide. The two big front tires (radius 0.5) are at x ±0.67.

local harvester = require(script.Parent.Parent["harvester-bot"])
local C = harvester.HARVESTER_COLORS
local HEADER = harvester.HARVESTER_HEADER
local W, FRONT = harvester.HARVESTER_BODY.width, harvester.HARVESTER_BODY.front

local SUPER_GOLD = 0xffb300
local CARROT = 0xff8a1f

-- Colheitadeira Vermelha.
local RED = 0xe0402c
local RED_DARK = 0xa83020

-- Sucata Enferrujada.
local RUST = 0xb8693c
local RUST_DARK = 0x7a3c1c
local RUST_LIGHT = 0xe0925a
local PRIMER = 0x6f9f8a
local TAPE = 0xdcdccc
local GRIME = 0x3b3027
local TWIG = 0x8a5a32
local BIRD = 0x9a7a6a
local BIRD_BELLY = 0xfff3d6
local DOT = 0x1a1a1a

-- Mecha da Safra.
local ARMOR = 0xf2f4f7
local GUNMETAL = 0x3a4250
local GUNMETAL_DARK = 0x2b313a
local GOLD = SUPER_GOLD
local GLOW = 0x7cf6ff
local VISOR = 0x1f2a36

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

-- An irregular blotch of three tilted squares, flat on a surface facing +Z, about `size` across.
local function blotch(G, size, seed)
	local geos = {}
	for k = 0, 2 do
		local s = size * (0.62 - k * 0.14)
		geos[k + 1] = G.box(s, s * 0.8, 0.02)
			:rotateZ(seed + k * 1.9)
			:translate(math.cos(seed * 3 + k * 2.1) * size * 0.3, math.sin(seed * 2 + k * 1.7) * size * 0.22, 0)
	end
	return G.merge(table.unpack(geos))
end

return {
	-- The same machine in tractor red, with silver hubs.
	["harvester-red"] = {
		recolor = {
			[C.paint] = RED,
			[C.paintDark] = RED_DARK,
			[C.bat] = 0xf06a50,
			[C.auger] = 0xc84a35,
			[C.hub] = 0xe3e0d6,
			[C.grain] = SUPER_GOLD,
		},
	},

	-- Thirty harvests without a wash: rusty paint with blotches, a primer-green replacement panel,
	-- tape on the header, a cracked windshield, dark smoke and a bird nesting on the roof.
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
			[C.smoke] = 0x6b6763,
			[C.beacon] = 0xa86a3c,
			[C.plate] = PRIMER,
			[C.grain] = 0xc9a25a,
		},
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			-- Rust blotches on both sides.
			for _, side in { -1, 1 } do
				local spots = G.group()
				spots.position:set(side * (W / 2 + 0.012), 0, 0)
				spots.rotation.y = side * (math.pi / 2)
				spots:add(
					G.part(
						G.merge(blotch(G, 0.36, 1 + side):translate(0.3, 0.74, 0), blotch(G, 0.28, 3 + side):translate(-0.42, 1.12, 0)),
						RUST_DARK,
						{ flat = true }
					),
					G.part(blotch(G, 0.2, 5 + side):translate(-0.1, 0.62, 0.012), RUST_LIGHT, { flat = true })
				)
				torso:add(spots)
			end
			-- A replacement panel in primer on the front of the body, bolted on crooked.
			local panel = box(G, 0.3, 0.26, 0.03, PRIMER, 0.3, 1.16, FRONT + 0.015)
			panel.rotation.z = -0.12
			torso:add(panel)
			-- A crack across the corner of the windshield.
			local crackGeos = {}
			for i, s in { { 0.36, 0.62, 0.27, 0.56 }, { 0.27, 0.56, 0.3, 0.5 }, { 0.27, 0.56, 0.17, 0.6 } } do
				local x0, y0, x1, y1 = s[1], s[2], s[3], s[4]
				local length = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
				crackGeos[i] = G.box(length, 0.025, 0.02)
					:rotateZ(math.atan2(y1 - y0, x1 - x0))
					:translate((x0 + x1) / 2, (y0 + y1) / 2, 0.02)
			end
			rig.node("windshield"):add(G.part(G.merge(table.unpack(crackGeos)), GRIME, { flat = true }))
			-- Tape over a split in the header's back wall.
			local tape = G.part(G.merge(G.box(0.36, 0.08, 0.02):rotateZ(0.5), G.box(0.36, 0.08, 0.02):rotateZ(-0.6)), TAPE, { flat = true })
			tape.position:set(-0.55, HEADER.floor + 0.26, HEADER.back + 0.05)
			rig.node("header"):add(tape)
			-- A bird's nest on the roof, with its owner.
			local nest = G.group("nest")
			nest.position:set(-0.2, 0.05, -0.06)
			nest:add(G.part(
				G.merge(
					G.box(0.3, 0.08, 0.08):translate(0, 0.04, 0.11),
					G.box(0.3, 0.08, 0.08):translate(0, 0.04, -0.11),
					G.box(0.08, 0.08, 0.3):translate(0.11, 0.04, 0):rotateY(0.2),
					G.box(0.08, 0.08, 0.3):translate(-0.11, 0.04, 0):rotateY(-0.2)
				),
				TWIG,
				{ flat = true }
			))
			local bird = G.group()
			bird.position:set(0, 0.14, 0)
			bird.rotation.y = 0.5
			bird:add(box(G, 0.16, 0.14, 0.2, BIRD))
			bird:add(box(G, 0.1, 0.08, 0.04, BIRD_BELLY, 0, -0.02, 0.09))
			bird:add(box(G, 0.12, 0.11, 0.12, BIRD, 0, 0.11, 0.06))
			bird:add(box(G, 0.04, 0.04, 0.07, CARROT, 0, 0.1, 0.15))
			local tail = box(G, 0.08, 0.03, 0.12, BIRD, 0, 0.04, -0.14)
			tail.rotation.x = -0.5
			bird:add(tail)
			bird:add(G.part(
				G.merge(G.box(0.03, 0.03, 0.02):translate(-0.035, 0.13, 0.12), G.box(0.03, 0.03, 0.02):translate(0.035, 0.13, 0.12)),
				DOT,
				{ flat = true }
			))
			nest:add(bird)
			rig.node("roof"):add(nest)
		end,
	},

	-- An anime mecha of the harvest: white armor over gunmetal, gold trim and a gold V-fin crest,
	-- a dark visor with glowing eye slits, shoulder plates over the tires and a wheat emblem.
	["harvester-mecha"] = {
		hide = { "beacon", "eye-left", "eye-right", "brow-left", "brow", "wiper" },
		recolor = {
			[C.paint] = ARMOR,
			[C.paintDark] = GUNMETAL,
			[C.steel] = 0x5c6672,
			[C.steelDark] = GUNMETAL_DARK,
			[C.bat] = GOLD,
			[C.glass] = 0x8fa3b8,
			[C.cabFrame] = GUNMETAL,
			[C.roof] = ARMOR,
			[C.hub] = GOLD,
			[C.auger] = ARMOR,
			[C.exhaust] = GUNMETAL,
			[C.smoke] = 0xb8c7d9,
			[C.vent] = GOLD,
			[C.plate] = 0xc9d1da,
			[C.grain] = 0xffcf40,
		},
		extras = function(rig, G, _P)
			-- The visor over the eyes with two glowing slits angled into a scowl.
			local face = rig.node("face")
			face:add(box(G, 0.74, 0.2, 0.04, VISOR, 0, 0.01, 0.03))
			for _, side in { -1, 1 } do
				local slit = G.part(G.box(0.22, 0.06, 0.03), GLOW, { neon = true })
				slit.position:set(side * 0.2, 0.0, 0.055)
				slit.rotation.z = side * 0.2
				face:add(slit)
			end
			-- The V-fin on the front of the roof, and a gem at its root.
			local crest = G.group("v-fin")
			crest.position:set(0, 0.06, 0.2)
			crest.rotation.x = -0.25
			local finGeos = {}
			for i, side in { -1, 1 } do
				finGeos[i] = G.box(0.08, 0.5, 0.05):translate(0, 0.25, 0):rotateZ(-side * 0.75)
			end
			crest:add(G.part(G.merge(table.unpack(finGeos)), GOLD, { flat = true }))
			local gem = G.part(G.box(0.1, 0.1, 0.06):rotateZ(math.pi / 4), 0xff4d4d, { flat = true })
			gem.position.y = 0.03
			crest:add(gem)
			rig.node("roof"):add(crest)
			-- Shoulder plates over the front tires, with gold trim.
			local torso = rig.node("torso")
			for _, side in { -1, 1 } do
				local shoulder = G.group()
				shoulder.position:set(side * 0.72, 1.16, 0.0)
				shoulder.rotation.z = -side * 0.35
				shoulder:add(box(G, 0.48, 0.12, 0.74, ARMOR))
				shoulder:add(box(G, 0.07, 0.15, 0.76, GOLD, side * 0.22, 0, 0))
				torso:add(shoulder)
			end
			-- The emblem on the chest: a gold diamond with a sheaf of wheat.
			local emblem = G.group()
			emblem.position:set(0, 1.12, FRONT + 0.02)
			emblem:add(G.part(G.box(0.24, 0.24, 0.04):rotateZ(math.pi / 4), GOLD, { flat = true }))
			emblem:add(G.part(
				G.merge(
					G.box(0.03, 0.18, 0.02):translate(0, 0, 0.03),
					G.box(0.03, 0.12, 0.02):rotateZ(0.4):translate(-0.03, 0.03, 0.03),
					G.box(0.03, 0.12, 0.02):rotateZ(-0.4):translate(0.03, 0.03, 0.03)
				),
				ARMOR,
				{ flat = true }
			))
			torso:add(emblem)
		end,
	},
}
