--!nocheck
-- Skins of the Robô Torradeira (blocky toy style, docs/ART-STYLE.md). Colors and part names come
-- from Models/toaster-bot.luau.
-- 'torso' is the toaster box (TOASTER_BODY: its origin is the middle of the underside; the shell is
-- 1.3 wide (X) and 0.84 deep (Z) from y 0.06 to 1.05; the face is on the front, +Z, centered at
-- y 0.6; the lever is on the +X end and the glowing vent on the -X end). 'toast-front' and
-- 'toast-back' are the two slices (they jump out and vanish when he fires, with whatever hangs on
-- them); 'hand-left' and 'hand-right' are the fists (+Z forward, the fist's top at y 0.11).

local toaster = require(script.Parent.Parent["toaster-bot"])
local C = toaster.TOASTER_COLORS
local TOASTER_SLOT = toaster.TOASTER_SLOT
local TOASTER_TOAST = toaster.TOASTER_TOAST
local W, D, TOP = toaster.TOASTER_BODY.width, toaster.TOASTER_BODY.depth, toaster.TOASTER_BODY.top
local CREAM = 0xfff3d6 -- PALETTE.cream

-- Anos 50.
local MINT = 0xa3e0c8
local MINT_DARK = 0x5fbfa2
local MINT_DEEP = 0x2f7f6a
local PINK = 0xf8bbd0
local PINK_DARK = 0xf48fb1
local POLISHED = 0xe3e9ec

-- Torrada Queimada.
local SOOT = 0x3b3633
local SOOT_LIGHT = 0x5c544f
local SOOT_DARK = 0x231f1d
local CHAR = 0x151210
local ASH = 0x8a817a
local EMBER = 0xff8a1f
local EMBER_HOT = 0xff5722
local SMOKE = 0x9e9e9e
local SMOKE_LIGHT = 0xc4c4c4

-- Café da Manhã.
local BUTTER = 0xffe066
local BUTTER_MELTED = 0xffd23f
local EGG_WHITE = 0xfffdf5
local YOLK = 0xffb300 -- PALETTE.superGold
local BACON = 0xa8432f
local BACON_FAT = 0xf6d7b0
local MUG = 0xfafafa
local MUG_STRIPE = 0x4db6ac
local COFFEE = 0x4e342e

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

-- Puts a flat box geometry made facing +Z on a face of the box: 'front', 'back', 'left' (-X) or
-- 'right' (+X), at (u, y) on it.
local function onFace(geometry, face, u, y, lift)
	lift = lift or 0.008
	if face == "front" then
		return geometry:translate(u, y, D / 2 + lift)
	elseif face == "back" then
		return geometry:rotateY(math.pi):translate(u, y, -D / 2 - lift)
	elseif face == "left" then
		return geometry:rotateY(-math.pi / 2):translate(-W / 2 - lift, y, u)
	else
		return geometry:rotateY(math.pi / 2):translate(W / 2 + lift, y, u)
	end
end

-- A blocky stain on a face: two crossed flat boxes, about `size` across, turned by `turn`.
local function stain(G, size, turn)
	return G.merge(G.box(size, size * 0.6, 0.012), G.box(size * 0.6, size, 0.012)):rotateZ(turn)
end

-- A wisp of smoke: blocky puffs climbing from `from` and leaning toward `drift`, paler at the top.
local function wisp(G, from, drift)
	local g = G.group()
	for idx, pf in { { 0.13, 0, 0 }, { 0.16, 0.13, 0.08 }, { 0.12, 0.29, 0.17 }, { 0.08, 0.42, 0.2 } } do
		local puff = box(G, pf[1], pf[1], pf[1], if idx < 3 then SMOKE else SMOKE_LIGHT)
		puff.position:copy(from):addScaledVector(drift, pf[3])
		puff.position.y = from.y + pf[2]
		puff.rotation:set(idx * 0.4, idx * 0.7, 0)
		g:add(puff)
	end
	return g
end

return {
	-- A 50s kitchen: mint enamel, cream lid, polished trim, pastel pink fists and lever.
	["toaster-retro"] = {
		recolor = {
			[C.chrome] = MINT,
			[C.chromeLight] = CREAM,
			[C.shine] = 0xdff7ee,
			[C.chromeDark] = MINT_DARK,
			[C.patch] = 0xc4eedd,
			[C.bolt] = POLISHED,
			[C.base] = 0xf2e2b8,
			[C.grill] = MINT_DEEP,
			[C.lever] = PINK_DARK,
			[C.leverArm] = POLISHED,
			[C.wire] = POLISHED,
			[C.mitt] = PINK,
			[C.cuff] = PINK_DARK,
			[C.spring] = POLISHED,
			[C.foot] = MINT_DARK,
			[C.cord] = 0xd9c9a3,
			[C.plug] = PINK,
		},
	},

	-- Burnt to a crisp: sooty black metal with stains, carbonized toasts, sparks where the enamel
	-- used to shine, and wisps of smoke out of the ends of the slots.
	["toaster-burnt"] = {
		recolor = {
			[C.chrome] = SOOT,
			[C.chromeLight] = SOOT_LIGHT,
			[C.shine] = ASH,
			[C.chromeDark] = SOOT_DARK,
			[C.patch] = 0x4d4541,
			[C.bolt] = CHAR,
			[C.base] = CHAR,
			[C.slot] = 0x0d0b0a,
			[C.heat] = EMBER_HOT,
			[C.toast] = 0x1c1512,
			[C.crumb] = 0x35231a,
			[C.grill] = CHAR,
			[C.lever] = 0x2a1c14,
			[C.leverArm] = SOOT_LIGHT,
			[C.wire] = 0x4a4340,
			[C.mitt] = 0x6d4c41,
			[C.cuff] = EMBER,
			[C.spring] = 0x6b635d,
			[C.foot] = SOOT_DARK,
			[C.cord] = CHAR,
			[C.plug] = 0x8a7f73,
			[C.prong] = 0x5c544f,
			[C.sparkle] = 0xffb74d,
		},
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			-- Soot stains, and ash where the fire licked.
			local stains = G.part(
				G.merge(
					onFace(stain(G, 0.2, 0.3), "front", -0.48, 0.24),
					onFace(stain(G, 0.26, -0.4), "front", 0.46, 0.86),
					onFace(stain(G, 0.3, 0.2), "back", 0.2, 0.62),
					onFace(stain(G, 0.26, 0.5), "left", 0.24, 0.3),
					onFace(stain(G, 0.2, 0.1), "right", -0.25, 0.3)
				),
				CHAR
			)
			local ash = G.part(
				G.merge(
					onFace(stain(G, 0.1, -0.5), "front", -0.42, 0.3, 0.014),
					onFace(stain(G, 0.12, 0.4), "back", 0.28, 0.5, 0.014)
				),
				ASH
			)
			-- Scorched rims around the slots, burnt blacker than the rest of the lid.
			local scorch = G.part(
				G.merge(
					G.box(TOASTER_SLOT.length + 0.1, 0.02, TOASTER_SLOT.width + 0.07):translate(0, TOP + 0.03, -TOASTER_SLOT.z),
					G.box(TOASTER_SLOT.length + 0.1, 0.02, TOASTER_SLOT.width + 0.07):translate(0, TOP + 0.03, TOASTER_SLOT.z)
				),
				CHAR
			)
			torso:add(stains, ash, scorch)
			-- Smoke out of the ends of the slots, drifting away to the sides.
			local e = TOASTER_SLOT.length / 2 + 0.04
			torso:add(
				wisp(G, G.v3(e, TOP + 0.1, -TOASTER_SLOT.z), G.v3(1, 0, -0.5)),
				wisp(G, G.v3(-e, TOP + 0.1, TOASTER_SLOT.z), G.v3(-1, 0, 0.2))
			)
		end,
	},

	-- He became the breakfast table: diner-blue enamel, butter melting on the toasts, a fried egg
	-- stuck to his side, a strip of bacon for a scarf and a mug of coffee in one fist.
	["toaster-breakfast"] = {
		recolor = {
			[C.chrome] = 0x8ec3ea,
			[C.chromeDark] = 0x4f8fc4,
			[C.patch] = 0xc6e2f5,
			[C.crumb] = 0xffe9a8,
			[C.lever] = 0x8d5a3b,
		},
		extras = function(rig, G, _P)
			local torso = rig.node("torso")

			-- Butter: a pat on top of each slice, melting over the crust and down its face.
			local top = TOASTER_TOAST.height / 2
			for _, def in { { "toast-front", 0.3 }, { "toast-back", -0.5 } } do
				local name, turn = def[1], def[2]
				local melted = G.part(
					G.merge(
						G.box(0.4, 0.03, TOASTER_TOAST.thick + 0.03):translate(0, top + 0.012, 0),
						G.box(0.08, 0.16, 0.02):translate(-0.1, top - 0.07, TOASTER_TOAST.thick / 2 + 0.012)
					),
					BUTTER_MELTED
				)
				local pat = box(G, 0.17, 0.07, 0.13, BUTTER, 0.03, top + 0.06, 0)
				pat.rotation:set(0, turn, 0.08)
				rig.node(name):add(melted, pat)
			end

			-- Fried egg slapped on the -X end, over the vent's top corner: the white in two blocky
			-- layers, the yolk on it.
			local egg = G.group()
			egg.position:set(-W / 2 - 0.02, TOP - 0.16, 0.18)
			egg.rotation.z = 0.15
			egg:add(
				box(G, 0.04, 0.34, 0.38, EGG_WHITE),
				box(G, 0.04, 0.22, 0.5, EGG_WHITE, 0, -0.04, -0.02),
				box(G, 0.09, 0.15, 0.15, YOLK, -0.04, 0.02, 0.02)
			)
			torso:add(egg)

			-- Bacon scarf: a strip around his foot (the nearest he has to a neck), wavy (each side
			-- a little tilted), knotted at the front, with the two ends hanging beside the legs.
			local SCARF_Y = 0.18
			local scarf = G.group()
			scarf.position.y = SCARF_Y
			torso:add(scarf)
			local w, d = W / 2 + 0.04, D / 2 + 0.04
			for _, s in {
				{ W + 0.1, 0, d, 0, 0.08 },
				{ W + 0.1, 0, -d, 0, -0.08 },
				{ D + 0.1, -w, 0, math.pi / 2, -0.1 },
				{ D + 0.1, w, 0, math.pi / 2, 0.1 },
			} do
				local strip = box(G, s[1], 0.15, 0.05, BACON, s[2], 0, s[3])
				strip.rotation:set(0, s[4], s[5])
				strip:add(box(G, s[1], 0.04, 0.06, BACON_FAT))
				scarf:add(strip)
			end
			local knot = box(G, 0.16, 0.16, 0.1, BACON, -0.34, 0, d + 0.04)
			scarf:add(knot)
			for _, t in { { -0.42, -0.2, 0.25 }, { -0.28, -0.17, -0.2 } } do
				local tail = box(G, 0.12, 0.28, 0.04, BACON, t[1], t[2], d + 0.06)
				tail.rotation.z = t[3]
				tail:add(box(G, 0.03, 0.28, 0.05, BACON_FAT))
				scarf:add(tail)
			end

			-- A mug of coffee on the right fist, held level.
			local mug = G.group()
			mug.position:set(0, 0.24, 0.14)
			mug:add(
				box(G, 0.22, 0.24, 0.22, MUG),
				box(G, 0.23, 0.06, 0.23, MUG_STRIPE, 0, -0.03, 0),
				box(G, 0.17, 0.02, 0.17, COFFEE, 0, 0.115, 0),
				box(G, 0.05, 0.14, 0.05, MUG, 0.16, 0, 0),
				box(G, 0.06, 0.04, 0.05, MUG, 0.13, 0.06, 0),
				box(G, 0.06, 0.04, 0.05, MUG, 0.13, -0.06, 0)
			)
			rig.node("hand-right"):add(mug)
		end,
	},
}
