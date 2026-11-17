--!nocheck
-- Port of packages/client/src/models/skins/toaster-bot.ts
--
-- Skins of the Robô Torradeira. Colors and part names come from Models/toaster-bot.luau.
-- 'torso' is the toaster box (TOASTER_BODY: its origin is the middle of the underside; the face is
-- on the front, +Z, and the lever on the +X end). The lid, with the two slots, is where hats sit,
-- so skins keep off its middle. 'toast-front' and 'toast-back' are the two slices (they jump out
-- and vanish when he fires, with whatever hangs on them); 'hand-left' and 'hand-right' are the
-- oven mitts (+Z along the mitt).
--
-- Approximations: the flat elliptical stains are flattened spheres (Roblox cylinders cannot be
-- elliptical); the yolk is a whole flattened sphere (half of it inside the box) instead of a dome.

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
local EMBER = 0xff8a1f -- PALETTE.carrot500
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

local function applyCFrame(geo, cf)
	for _, p in geo.pieces do
		p.cf = cf * p.cf
	end
	return geo
end

-- Quaternion.setFromUnitVectors as a CFrame rotation.
local function fromUnitVectors(from, to)
	local f = Vector3.new(from.x, from.y, from.z).Unit
	local t = Vector3.new(to.x, to.y, to.z).Unit
	local axis = f:Cross(t)
	local dot = math.clamp(f:Dot(t), -1, 1)
	if axis.Magnitude < 1e-6 then
		if dot > 0 then
			return CFrame.new()
		end
		local ortho = if math.abs(f.X) < 0.9 then Vector3.xAxis else Vector3.yAxis
		return CFrame.fromAxisAngle(f:Cross(ortho).Unit, math.pi)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(dot))
end

-- A flat irregular stain lying on the XY plane (facing +Z), about `size` across.
local function blotch(G, size, stretch, turn)
	return G.sphere(size / 2):scale(stretch, 1, 0.012 / size):rotateZ(turn)
end

-- Puts a geometry made facing +Z on a face of the box: 'front', 'back', 'left' (-X) or 'right' (+X), at (u, y) on it.
local function onFace(geometry, face, u, y, lift)
	lift = lift or 0.005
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

-- A wisp of smoke: puffs climbing from `from` and leaning toward `drift`, overlapping so they read
-- as one plume, thinner and paler toward the top.
local function wisp(G, from, drift)
	local g = G.group()
	-- {size, height, how far along the drift}
	local puffs = {
		{ 0.075, 0, 0 },
		{ 0.1, 0.1, 0.06 },
		{ 0.085, 0.22, 0.15 },
		{ 0.062, 0.33, 0.19 },
		{ 0.04, 0.42, 0.16 },
	}
	for idx, pf in puffs do
		local i = idx - 1
		local puff = G.part(G.icosahedron(pf[1]), if i < 3 then SMOKE else SMOKE_LIGHT, { flat = true })
		puff.position:copy(from):addScaledVector(drift, pf[3])
		puff.position.y = from.y + pf[2]
		puff.rotation:set(i, i * 2, 0)
		g:add(puff)
	end
	return g
end

-- A strip of bacon along a path: thin slabs set in a zigzag, so it ripples the way fried bacon
-- does, with the streak of fat along its middle. Returns meat, fat (lists of geometries to merge).
local function baconStrip(G, points, height)
	local meat, fat = {}, {}
	local forward = G.v3(1, 0, 0)
	for i = 1, #points - 1 do
		local from, to = points[i], points[i + 1]
		local along = G.v3():subVectors(to, from)
		local length = along:length()
		local turn = fromUnitVectors(forward, along:clone():normalize())
		local middle = from:clone():add(to):multiplyScalar(0.5)
		local ripple = if (i - 1) % 2 == 1 then 0.42 else -0.42
		local function place(geometry)
			return applyCFrame(geometry:rotateY(ripple):rotateX(ripple * 0.35), turn):translate(middle.x, middle.y, middle.z)
		end
		table.insert(meat, place(G.box(length * 1.12, height, 0.04)))
		table.insert(fat, place(G.box(length * 1.12, height * 0.28, 0.052)))
	end
	return meat, fat
end

-- Points around the box at height `y`, `lift` away from it, starting at the front left corner and going around by the front.
local function around(G, y, lift)
	local halfW = W / 2 + lift
	local halfD = D / 2 + lift
	local corner = 0.1
	local outline = {
		{ -halfW + corner, halfD },
		{ halfW - corner, halfD },
		{ halfW, halfD - corner },
		{ halfW, -halfD + corner },
		{ halfW - corner, -halfD },
		{ -halfW + corner, -halfD },
		{ -halfW, -halfD + corner },
		{ -halfW, halfD - corner },
		{ -halfW + corner, halfD },
	}
	local points = {}
	for i = 1, #outline - 1 do
		local x, z = outline[i][1], outline[i][2]
		local nextX, nextZ = outline[i + 1][1], outline[i + 1][2]
		local steps = math.max(1, math.floor(math.sqrt((nextX - x) ^ 2 + (nextZ - z) ^ 2) / 0.13 + 0.5))
		for step = 0, steps - 1 do
			local t = step / steps
			table.insert(points, G.v3(x + (nextX - x) * t, y, z + (nextZ - z) * t))
		end
	end
	table.insert(points, points[1]:clone())
	return points
end

return {
	-- A 50s kitchen: mint enamel where the chrome was, cream details, polished trim, pastel pink mitts.
	["toaster-retro"] = {
		recolor = {
			[C.chrome] = MINT,
			[C.chromeLight] = CREAM,
			[C.shine] = 0xdff7ee,
			[C.chromeDark] = MINT_DARK,
			[C.patch] = 0xc4eedd,
			[C.bolt] = POLISHED,
			[C.base] = 0xf2e2b8,
			[C.eyeRing] = POLISHED,
			[C.dial] = 0xffffff,
			[C.brow] = MINT_DEEP,
			[C.grill] = MINT_DEEP,
			[C.lever] = PINK_DARK,
			[C.leverArm] = POLISHED,
			[C.wire] = 0xcfd8dc,
			[C.mitt] = PINK,
			[C.mittThumb] = PINK_DARK,
			[C.spring] = POLISHED,
			[C.foot] = MINT_DARK,
			[C.cord] = 0xd9c9a3,
			[C.plug] = PINK,
		},
	},

	-- Burnt to a crisp: sooty black metal with stains, carbonized toasts, ember eyes, sparks where the
	-- chrome used to shine, and wisps of smoke out of the ends of the slots.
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
			[C.eyeRing] = CHAR,
			[C.dial] = EMBER,
			[C.pointer] = 0xffe082,
			[C.brow] = 0x0f0c0b,
			[C.grill] = EMBER_HOT,
			[C.lever] = 0x2a1c14,
			[C.leverArm] = SOOT_LIGHT,
			[C.wire] = 0x2f2a28,
			[C.mitt] = 0x6d4c41,
			[C.mittThumb] = 0x4e342e,
			[C.cuff] = 0x8d7b6c,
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
					onFace(blotch(G, 0.24, 1.3, 0.3), "front", -0.31, 0.34),
					onFace(blotch(G, 0.36, 1.1, -0.4), "front", 0.28, 0.58),
					onFace(blotch(G, 0.32, 1.2, 0.2), "back", 0.2, 0.56),
					onFace(blotch(G, 0.24, 1.2, -0.3), "back", -0.3, 0.35),
					onFace(blotch(G, 0.26, 1.2, 0.5), "left", 0.05, 0.6),
					onFace(blotch(G, 0.2, 1.1, 0.1), "right", -0.13, 0.36)
				),
				CHAR
			)
			local ash = G.part(
				G.merge(
					onFace(blotch(G, 0.12, 1.5, -0.5), "front", -0.38, 0.29, 0.012),
					onFace(blotch(G, 0.14, 1.5, 0.4), "back", 0.3, 0.44, 0.012),
					onFace(blotch(G, 0.14, 1.4, 0.2), "left", 0.12, 0.5, 0.012),
					onFace(blotch(G, 0.12, 1.4, 0.6), "right", -0.14, 0.62)
				),
				ASH
			)
			-- Scorched rims around the slots, burnt blacker than the rest of the lid.
			local scorch = G.part(
				G.merge(
					G.box(TOASTER_SLOT.length + 0.1, 0.012, TOASTER_SLOT.width + 0.07):translate(0, TOP + 0.022, -TOASTER_SLOT.z),
					G.box(TOASTER_SLOT.length + 0.1, 0.012, TOASTER_SLOT.width + 0.07):translate(0, TOP + 0.022, TOASTER_SLOT.z)
				),
				CHAR
			)
			torso:add(stains, ash, scorch)
			-- Smoke out of the ends of the slots, drifting away to the sides (the middle is the hat's).
			local e = TOASTER_SLOT.length / 2 + 0.03
			torso:add(
				wisp(G, G.v3(e, TOP + 0.07, -TOASTER_SLOT.z), G.v3(1, 0, -0.5)),
				wisp(G, G.v3(-e, TOP + 0.07, TOASTER_SLOT.z), G.v3(-1, 0, 0.2))
			)
		end,
	},

	-- He became the breakfast table: butter melting on the toasts, a fried egg stuck to his side, a
	-- strip of bacon for a scarf and a mug of coffee in one mitt.
	["toaster-breakfast"] = {
		recolor = {
			[C.crumb] = 0xffe9a8,
			[C.lever] = 0x8d5a3b,
		},
		extras = function(rig, G, _P)
			local torso = rig.node("torso")

			-- Butter: a pat on top of each slice, melting over the crust and down its face.
			for _, def in { { "toast-front", 0.3 }, { "toast-back", -0.5 } } do
				local name, turn = def[1], def[2]
				local top = TOASTER_TOAST.height / 2
				local melted = G.part(
					G.merge(
						G.box(0.34, 0.03, TOASTER_TOAST.thick + 0.03):translate(0, top + 0.012, 0),
						G.box(0.08, 0.16, 0.02):translate(-0.1, top - 0.07, TOASTER_TOAST.thick / 2 + 0.012),
						G.box(0.06, 0.1, 0.02):translate(0.09, top - 0.04, -TOASTER_TOAST.thick / 2 - 0.012)
					),
					BUTTER_MELTED
				)
				local pat = G.part(G.box(0.17, 0.06, 0.13), BUTTER, { flat = true })
				pat.position:set(0.03, top + 0.05, 0)
				pat.rotation:set(0, turn, 0.08)
				rig.node(name):add(melted, pat)
			end

			-- Fried egg slapped over the top edge of the -X end: the white hangs down the side, bends
			-- over the rounded edge and reaches the rim of the lid; the yolk sits on the bend.
			local EGG = G.v3(-W / 2, TOP - 0.1, 0.1)
			local function disc(radius, lean, x, y, z)
				return G.cylinder(radius, radius * 1.06, 0.035, 8):rotateZ(lean):translate(x, y, z)
			end
			local white = G.part(
				G.merge(
					disc(0.2, math.pi / 2, -0.012, -0.2, 0.02),
					disc(0.13, math.pi / 2, -0.012, -0.3, -0.14),
					disc(0.12, math.pi / 2, -0.012, -0.36, 0.1),
					disc(0.19, math.pi / 4, 0.035, 0.035, 0),
					disc(0.15, 0.12, 0.16, 0.112, 0.03)
				),
				EGG_WHITE,
				{ flat = true }
			)
			white.position:copy(EGG)
			local yolk = G.part(G.sphere(0.1), YOLK, { flat = true })
			yolk.scale.y = 0.75
			yolk.position:copy(EGG):add(G.v3(0.025, 0.045, 0))
			yolk.rotation.z = math.pi / 4
			torso:add(white, yolk)

			-- Bacon scarf: a rippled strip around his foot (the nearest he has to a neck), knotted at the
			-- front, with the two ends hanging beside the legs.
			local SCARF_Y = 0.13
			local meat, fat = baconStrip(G, around(G, 0, 0.035), 0.17)
			local knotAt = G.v3(-0.34, 0, D / 2 + 0.06)
			local tails = {
				{ knotAt, G.v3(-0.4, -0.13, D / 2 + 0.1), G.v3(-0.46, -0.27, D / 2 + 0.07), G.v3(-0.47, -0.4, D / 2 + 0.1) },
				{ knotAt, G.v3(-0.27, -0.12, D / 2 + 0.11), G.v3(-0.25, -0.25, D / 2 + 0.08) },
			}
			for _, tail in tails do
				local tailMeat, tailFat = baconStrip(G, tail, 0.15)
				table.move(tailMeat, 1, #tailMeat, #meat + 1, meat)
				table.move(tailFat, 1, #tailFat, #fat + 1, fat)
			end
			table.insert(meat, G.sphere(0.1):scale(1, 0.9, 0.7):translate(knotAt.x, 0, knotAt.z))
			local scarf = G.part(G.merge(table.unpack(meat)), BACON, { flat = true })
			local streak = G.part(G.merge(table.unpack(fat)), BACON_FAT, { flat = true })
			scarf.position.y = SCARF_Y
			streak.position.y = SCARF_Y
			torso:add(scarf, streak)

			-- A mug of coffee in the right mitt, held level.
			local hand = rig.node("hand-right")
			local mug = G.group()
			mug.position:set(0.02, 0.17, 0.3)
			mug.rotation:set(0.35, 0, 0)
			local cup = G.part(G.cylinder(0.14, 0.12, 0.24, 9), MUG, { flat = true })
			local stripe = G.part(G.cylinder(0.139, 0.132, 0.06, 9), MUG_STRIPE, { flat = true })
			stripe.position.y = -0.02
			stripe.scale:set(1.02, 1, 1.02)
			local coffee = G.part(G.cylinder(0.115, 0.115, 0.02, 9), COFFEE)
			coffee.position.y = 0.115
			local handle = G.part(G.torus(0.075, 0.026, 5, 8, math.pi):rotateZ(-math.pi / 2), MUG, { flat = true })
			handle.position.x = 0.13
			mug:add(cup, stripe, coffee, handle)
			hand:add(mug)
		end,
	},
}
