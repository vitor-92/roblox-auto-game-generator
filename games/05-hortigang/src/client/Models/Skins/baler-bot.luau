--!nocheck
-- Skins of the Robô Enfardadeira (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/baler-bot.ts). Colors and node names come from Models/baler-bot.luau.
--
-- Geometry the extras use ('torso' space, model units): the chamber is BALER_BOX (x ±0.54,
-- y 0.4 to 1.38, z -0.6 to 0.46, the face on its front). The 'face' group sits on the front
-- (z = 0.46): the eyes are centered at y 1.14, 0.46 apart (0.22 wide), the mouth spans y 0.51 to
-- 0.93 under a steel lip at y 0.98. The 'lid' group sits on the top (y 1.38), the flywheel on the
-- right side (x 0.62, y 1.0, radius 0.3), the patch on the left side. The tires (radius 0.36) are
-- at x ±0.68, z -0.2; their spin groups are 'wheel-left-spin' / 'wheel-right-spin'.

local baler = require(script.Parent.Parent["baler-bot"])
local C = baler.BALER_COLORS
local BOX = baler.BALER_BOX
local TOP, BACK, W = BOX.top, BOX.back, BOX.width
local FACE_Y = 1.14

local SUPER_GOLD = 0xffb300
local LEAF_500 = 0x4caf50
local CARROT_500 = 0xff8a1f
local CREAM = 0xfff3d6

-- Enfardadeira Verde.
local SAGE = 0x6fb34f
local SAGE_DARK = 0x4a8a3a

-- Fardo Junino.
local HAT = 0xf5dc8f
local HAT_BAND = 0xd93a4a
local HAT_FRAY = 0xe8c860
local BAMBOO = 0xc8b26a
local STRING = 0x6b4a2b
local FLAGS = { SUPER_GOLD, LEAF_500, 0xf06292, 0x4a8cf0 }
local CHEEK = 0xff8fb0
local FRECKLE = 0x8d4f3a
local CHITA = { 0xf06292, 0x4a8cf0 }

-- Fardo Monstro.
local MONSTER = 0x7a3fc0
local MONSTER_DARK = 0x4f2a80
local CHROME = 0xe3e9ec
local CHROME_DARK = 0xb8c4cc
local FIRE = CARROT_500
local FIRE_CORE = SUPER_GOLD
local BLACK_TIRE = 0x1e2224

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

-- A square of chita (flowery cloth) facing +Z: the cloth and two white flowers (3 Parts).
local function chitaPatch(G, color, width, height)
	local g = G.group()
	g:add(box(G, width, height, 0.03, color))
	g:add(G.part(
		G.merge(
			G.box(0.07, 0.07, 0.02):rotateZ(math.pi / 4):translate(-width * 0.2, height * 0.15, 0.02),
			G.box(0.07, 0.07, 0.02):rotateZ(math.pi / 4):translate(width * 0.22, -height * 0.18, 0.02)
		),
		CREAM,
		{ flat = true }
	))
	return g
end

-- A painted flame facing +Z, licking back toward +X: a body and three tongues (boxes).
local function flameGeometry(G, scale)
	local function slab(x0, y0, x1, y1, width)
		local dx, dy = (x1 - x0) * scale, (y1 - y0) * scale
		return G.box(math.sqrt(dx * dx + dy * dy), width * scale, 0.02)
			:rotateZ(math.atan2(dy, dx))
			:translate((x0 + x1) / 2 * scale, (y0 + y1) / 2 * scale, 0.01)
	end
	return G.merge(
		slab(0, -0.01, 0.3, -0.01, 0.29),
		slab(0.24, -0.11, 0.62, -0.09, 0.09),
		slab(0.26, 0.0, 0.72, 0.02, 0.1),
		slab(0.22, 0.12, 0.58, 0.15, 0.07)
	)
end

return {
	-- A sage-green farm baler with a gold counterweight, fresh from the paint shop.
	["baler-green"] = {
		recolor = {
			[C.sheet] = SAGE,
			[C.sheetDark] = SAGE_DARK,
			[C.flywheel] = 0x34413a,
			[C.flyFace] = 0x5ea845,
			[C.weight] = SUPER_GOLD,
		},
	},

	-- Festa junina: a frayed straw hat with a red band, bunting on a bamboo pole behind, rosy cheeks
	-- with freckles and chita patches sewn on (the grass stem stays: he's ready for the quadrilha).
	["baler-junino"] = {
		hide = { "needles", "spool" },
		extras = function(rig, G, P)
			local S = require(script.Parent.Parent["style-farm"])(G, P)
			local torso = rig.node("torso")
			local hat = G.group("straw-hat")
			hat.position:set(0.03, TOP + 0.09, -0.08)
			hat.rotation:set(-0.05, 0, 0.1)
			hat:add(box(G, 1.24, 0.06, 1.16, HAT))
			hat:add(box(G, 0.62, 0.3, 0.58, HAT, 0, 0.18, 0))
			hat:add(box(G, 0.64, 0.09, 0.6, HAT_BAND, 0, 0.08, 0))
			-- The frayed brim: straw sticking out at the corners.
			local fray = {}
			for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				table.insert(
					fray,
					S.strawGeometry(2, 0.16, 0.7)
						:rotateZ(-c[1] * 1.2)
						:rotateY(c[2] * c[1] * 0.6)
						:translate(c[1] * 0.6, 0, c[2] * 0.56)
				)
			end
			hat:add(G.part(G.merge(table.unpack(fray)), HAT_FRAY, { flat = true }))
			torso:add(hat)
			-- The bamboo pole behind and the bunting from its tip down to the back corners.
			local tip = G.v3(0, TOP + 0.95, BACK - 0.06)
			torso:add(box(G, 0.07, 1.0, 0.07, BAMBOO, 0, TOP + 0.45, BACK - 0.06))
			local byColor = {}
			for s, side in { -1, 1 } do
				local to = G.v3(side * (W / 2 + 0.02), TOP + 0.04, BACK - 0.04)
				torso:add(P.blockLimb(tip, to, 0.025, 0.025, STRING))
				for k = 1, 4 do
					local u = k / 5
					local p = tip:clone():lerp(to, u)
					local color = FLAGS[(k + s) % #FLAGS + 1]
					byColor[color] = byColor[color] or {}
					table.insert(
						byColor[color],
						G.box(0.1, 0.1, 0.02):rotateZ(math.pi / 4):translate(p.x, p.y - 0.07, p.z - 0.01)
					)
				end
			end
			for color, geos in byColor do
				torso:add(G.part(G.merge(table.unpack(geos)), color, { flat = true }))
			end
			-- Rosy cheeks and freckles beside the eyes.
			local face = rig.node("face")
			local freckles = {}
			for _, side in { -1, 1 } do
				face:add(box(G, 0.13, 0.1, 0.03, CHEEK, side * 0.44, FACE_Y - 0.08, 0.015))
				for _, d in { { -0.03, 0.0 }, { 0.03, 0.02 }, { 0.0, -0.03 } } do
					table.insert(freckles, G.box(0.035, 0.035, 0.02):translate(side * 0.44 + d[1], FACE_Y - 0.08 + d[2], 0.04))
				end
			end
			face:add(G.part(G.merge(table.unpack(freckles)), FRECKLE, { flat = true }))
			-- Chita patches on the left side and on the back.
			local left = chitaPatch(G, CHITA[1], 0.3, 0.26)
			left.position:set(-W / 2 - 0.016, 0.62, 0.22)
			left.rotation:set(0, -math.pi / 2, -0.2)
			local back = chitaPatch(G, CHITA[2], 0.28, 0.24)
			back.position:set(0.26, 1.0, BACK - 0.016)
			back.rotation:set(0, math.pi, 0.25)
			torso:add(left, back)
		end,
	},

	-- A monster truck: lifted on giant tires and chunky springs, purple paint with flames on the
	-- lid, chrome everywhere and two exhaust stacks spitting fire.
	["baler-monster"] = {
		hide = { "spool" },
		recolor = {
			[C.sheet] = MONSTER,
			[C.sheetDark] = MONSTER_DARK,
			[C.frame] = CHROME,
			[C.frameDark] = 0x2f2f35,
			[C.plate] = CHROME_DARK,
			[C.hub] = CHROME,
			[C.tire] = BLACK_TIRE,
			[C.flywheel] = 0x2f2f35,
			[C.flyFace] = FIRE,
			[C.weight] = FIRE_CORE,
		},
		extras = function(rig, G, P)
			local S = require(script.Parent.Parent["style-farm"])(G, P)
			local torso = rig.node("torso")
			-- Lifted: the whole machine rides high over the axle.
			torso.position.y = 0.3
			local body = rig.node("body")
			for _, spec in { { "wheel-left", -1 }, { "wheel-right", 1 } } do
				local name, side = spec[1], spec[2]
				rig.node(name).position:set(side * 0.9, 0.56, -0.16)
				local spin = rig.root:getObjectByName(name .. "-spin")
				if spin then
					-- Removing the old tire looks the same as hiding it and saves its Parts.
					for _, child in table.clone(spin.children) do
						spin:remove(child)
					end
					spin:add(S.tire(0.56, 0.42, BLACK_TIRE, CHROME, 8))
				end
			end
			-- The axle, and fat springs up to the chassis.
			body:add(box(G, 1.6, 0.12, 0.12, CHROME_DARK, 0, 0.56, -0.16))
			local coils = {}
			for _, side in { -1, 1 } do
				for _, z in { 0.1, -0.42 } do
					for k = 0, 2 do
						table.insert(coils, G.box(0.18, 0.045, 0.18):rotateY(k * 0.5):translate(side * 0.36, 0.5 + k * 0.08, z))
					end
				end
			end
			body:add(G.part(G.merge(table.unpack(coils)), FIRE_CORE, { flat = true }))
			-- Hot-rod flames on the lid, licking back from the front edge.
			local lid = rig.node("lid")
			for _, x in { -0.22, 0.22 } do
				local outer = flameGeometry(G, 0.95):rotateX(-math.pi / 2):rotateY(math.pi / 2):translate(x, 0.08, 0.42)
				local inner = G.box(0.14, 0.02, 0.3):translate(x, 0.1, 0.24)
				lid:add(G.part(outer, FIRE, { flat = true }), G.part(inner, FIRE_CORE, { flat = true }))
			end
			-- Two chrome stacks at the back, fire out of the top.
			for _, side in { -1, 1 } do
				local stack = G.group()
				stack.position:set(side * 0.34, TOP, BACK + 0.12)
				stack.rotation.z = -side * 0.12
				stack:add(G.part(G.cylinder(0.07, 0.07, 0.5, 8):translate(0, 0.25, 0), CHROME))
				local flame = box(G, 0.16, 0.16, 0.16, FIRE, 0, 0.6, 0)
				flame.rotation:set(0.6, 0.6, 0)
				local core = box(G, 0.1, 0.1, 0.1, FIRE_CORE, 0, 0.76, 0)
				core.rotation:set(0.6, 0.6, 0)
				stack:add(flame, core)
				torso:add(stack)
			end
		end,
	},
}
