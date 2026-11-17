--!nocheck
-- Port of packages/client/src/models/skins/garlic-healer.ts
-- Skins of the Alho Curandeiro. Colors and part names come from Models/garlic-healer.luau.
-- The body is a head of garlic with six cloves (`garlicRadiusAt`, `garlicSurface`): the face takes
-- the front clove (between the grooves at ±GARLIC_FACE_EDGE), from height 0.75 to 1.45; the satchel
-- hangs on the left hip and its strap crosses under the chin; the neck and the stalk are on top,
-- from 1.55 up (that is where hats sit, so skins leave it alone).
--
-- The body helpers are copies of the model's (a model module only returns its factory). Clothes
-- (sheets over the bulb in three.js) are flat panels between points of the skin; a whole turn is a
-- stack of cylinders.

-- Colors of the original model.
local BULB = 0xfff3d6 -- PALETTE.cream
local GROOVE = 0xe6d3a3
local NECK = 0xd9c48f
local TUFT = 0xb0935a
local PEEL = 0xb39ddb
local PEEL_DARK = 0x9a82cc
local ARM = 0xe2cfa0
local LEG = 0xdcc896
local GLOVE = 0x81c784
local CUFF = 0xf1f8e9
local BOOT = 0x7b5a3c
local BROW = 0x5a4632
local LID = 0xead9ad
local CHEEK = 0xf4a6a0
local MOUTH = 0x4a1f1a
local BAG = 0x9c7446
local BAG_FLAP = 0x7a5530
local STRAP = 0x6b4a2b
local PATCH = 0xf7ecd0
local CROSS = 0x4caf50 -- PALETTE.leaf500

local GOLD = 0xffb300 -- PALETTE.superGold
local STEEL = 0xb0bec5 -- PALETTE.robotSteel
local WOOD = 0x8d5a3b
local LEATHER = 0x5d4037
local LEATHER_DARK = 0x3e2723
local SLATE = 0x455a64
local CLOVE = 0xf5f0e1

local TURN = math.pi * 2

----------------------------------------------------------------------------
-- Copies of the model's body helpers.
----------------------------------------------------------------------------
local PROFILE = {
	{ 0.27, 0.02 },
	{ 0.3, 0.34 },
	{ 0.39, 0.56 },
	{ 0.54, 0.69 },
	{ 0.74, 0.74 },
	{ 0.94, 0.73 },
	{ 1.11, 0.67 },
	{ 1.26, 0.56 },
	{ 1.39, 0.43 },
	{ 1.5, 0.33 },
	{ 1.6, 0.26 },
	{ 1.64, 0.02 },
}
local BULB_BOTTOM = PROFILE[1][1]
local BULB_TOP = PROFILE[#PROFILE][1]
local GROOVES = {}
for i, degrees in { 40, 95, 150, 210, 265, 320 } do
	GROOVES[i] = (degrees * math.pi) / 180
end
local GARLIC_FACE_EDGE = GROOVES[1]

local function profileRadius(y)
	if y <= BULB_BOTTOM then
		return PROFILE[1][2]
	end
	for i = 2, #PROFILE do
		local y0, r0 = PROFILE[i - 1][1], PROFILE[i - 1][2]
		local y1, r1 = PROFILE[i][1], PROFILE[i][2]
		if y <= y1 then
			return r0 + ((r1 - r0) * (y - y0)) / (y1 - y0)
		end
	end
	return PROFILE[#PROFILE][2]
end

local function depthAt(y)
	local t = math.min(1, math.max(0, (y - BULB_BOTTOM) / (BULB_TOP - BULB_BOTTOM)))
	return 0.06 + 0.14 * math.sin(math.pi * t)
end

local STACK = {}
do
	local function smooth(y)
		return profileRadius(y) * (1 - depthAt(y) * 0.35) * 0.97
	end
	for i = 1, #PROFILE - 1 do
		local y0, y1 = PROFILE[i][1], PROFILE[i + 1][1]
		local n = if math.abs(PROFILE[i + 1][2] - PROFILE[i][2]) > 0.1 then 2 else 1
		for k = 0, n - 1 do
			local a, b = y0 + (y1 - y0) * k / n, y0 + (y1 - y0) * (k + 1) / n
			table.insert(STACK, { a, b, smooth((a + b) / 2) })
		end
	end
end
local function bulbRadius(y)
	for _, s in STACK do
		if y <= s[2] then
			return s[3]
		end
	end
	return STACK[#STACK][3]
end

local function acrossClove(azimuth)
	local a = azimuth % TURN
	if a < GROOVES[1] then
		a += TURN
	end
	for k = 1, #GROOVES do
		local start = GROOVES[k]
		local stop = if k < #GROOVES then GROOVES[k + 1] else GROOVES[1] + TURN
		if a <= stop then
			return (a - start) / (stop - start)
		end
	end
	return 0
end

local function garlicRadiusAt(y, azimuth)
	azimuth = azimuth or 0
	local bulge = math.sin(math.pi * acrossClove(azimuth)) ^ 0.55
	local lopsided = 1 + 0.04 * math.sin(azimuth + 2.1) + 0.025 * math.sin(2 * azimuth + 0.5)
	local r = profileRadius(y) * (1 - depthAt(y) * (1 - bulge)) * lopsided
	return math.max(r, bulbRadius(y))
end

local function garlicSurface(G, azimuth, y, lift)
	local r = garlicRadiusAt(y, azimuth) + (lift or 0)
	return G.v3(math.sin(azimuth) * r, y, math.cos(azimuth) * r)
end

local function azimuthAt(x, y)
	local azimuth = 0
	for _ = 1, 4 do
		azimuth = math.asin(math.clamp(x / garlicRadiusAt(y, azimuth), -1, 1))
	end
	return azimuth
end

local function garlicStrapHeight(azimuth)
	return 0.9 + 0.36 * math.cos(azimuth - 2.36)
end

----------------------------------------------------------------------------
-- Geometry helpers.
----------------------------------------------------------------------------
local function cross(G, a, b)
	return G.v3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
end

-- Rotates `geo` so that its local X, Y, Z axes become r, u, n (orthonormal, right-handed).
local function orient(geo, r, u, n)
	local m23 = math.clamp(n.y, -1, 1)
	local x, y, z = math.asin(-m23), 0, 0
	if math.abs(m23) < 0.9999999 then
		y = math.atan2(n.x, n.z)
		z = math.atan2(r.y, u.y)
	else
		y = math.atan2(-r.z, r.x)
	end
	return geo:rotateZ(z):rotateX(x):rotateY(y)
end

-- A flat panel filling the quad a-b (bottom edge), c-d (top edge): one facet of a sheet.
local function quadGeo(G, a, b, c, d, thick)
	local right = G.v3((b.x - a.x + d.x - c.x) / 2, (b.y - a.y + d.y - c.y) / 2, (b.z - a.z + d.z - c.z) / 2)
	local up = G.v3((c.x - a.x + d.x - b.x) / 2, (c.y - a.y + d.y - b.y) / 2, (c.z - a.z + d.z - b.z) / 2)
	local w, h = right:length(), up:length()
	right:normalize()
	local n = cross(G, right, up):normalize()
	local u = cross(G, n, right)
	return orient(G.box(w * 1.08 + 0.01, h * 1.04 + 0.01, thick), right, u, n)
		:translate((a.x + b.x + c.x + d.x) / 4, (a.y + b.y + c.y + d.y) / 4, (a.z + b.z + c.z + d.z) / 4)
end

local function steps(a, b, maxStep)
	local n = math.max(1, math.ceil((b - a) / maxStep - 1e-6))
	local out = {}
	for i = 0, n do
		out[i + 1] = a + (b - a) * i / n
	end
	return out
end

local function liftAt(lift, y, azimuth)
	return if type(lift) == "function" then lift(y, azimuth) else lift
end

-- garlicShell: a sheet that follows the skin of the bulb between two heights and two azimuths
-- (`from` < `to`), `lift` above it (a number, or a function of height and azimuth).
local function garlicShell(G, bottom, top, from, to, lift)
	lift = lift or 0
	local ys = { bottom }
	for _, p in PROFILE do
		local y = p[1]
		if y > bottom + 0.02 and y < top - 0.06 and y - ys[#ys] >= 0.13 then
			table.insert(ys, y)
		end
	end
	table.insert(ys, top)
	local geos = {}
	if to - from >= TURN - 1e-6 then
		-- A whole turn: a stack of cylinders just over the skin.
		for i = 1, #ys - 1 do
			local y0, y1 = ys[i], ys[i + 1]
			local function widest(y)
				local r = 0
				for k = 0, 15 do
					local a = k / 16 * TURN
					r = math.max(r, garlicRadiusAt(y, a) + liftAt(lift, y, a))
				end
				return r
			end
			table.insert(geos, G.cylinder(widest(y1), widest(y0), y1 - y0, 12):translate(0, (y0 + y1) / 2, 0))
		end
	else
		local azimuths = steps(from, to, 0.5)
		local rows = {}
		for i, y in ys do
			rows[i] = {}
			for j, a in azimuths do
				rows[i][j] = garlicSurface(G, a, y, liftAt(lift, y, a))
			end
		end
		for i = 1, #ys - 1 do
			for j = 1, #azimuths - 1 do
				table.insert(geos, quadGeo(G, rows[i][j], rows[i][j + 1], rows[i + 1][j], rows[i + 1][j + 1], 0.02))
			end
		end
	end
	return G.merge(table.unpack(geos))
end

-- A piece of clothing over the bulb between two heights and two azimuths, `lift` above the skin.
local function dress(G, color, bottom, top, from, to, lift)
	return G.part(garlicShell(G, bottom, top, from, to, lift), color, { flat = true })
end

-- Lift of a coat that follows the body down to the belly and hangs straight from there.
local function hanging(lift)
	return function(y, azimuth)
		return lift + (if y < 0.74 then math.max(0, garlicRadiusAt(0.74, azimuth) * 0.97 - garlicRadiusAt(y, azimuth)) else 0)
	end
end

-- A thin tube through points on the skin: {azimuth, height, lift} (through the points themselves:
-- a CatmullRomCurve3 in three.js).
local function tube(G, points, radius, color)
	local path = {}
	for _, p in points do
		table.insert(path, garlicSurface(G, p[1], p[2], p[3]))
	end
	return G.part(G.tube(path, radius), color)
end

-- A green cross (the healer's sign), its arms `size` long.
local function crossSign(G, size)
	return G.part(G.merge(G.box(size, size * 0.34, 0.04), G.box(size * 0.34, size, 0.04)), CROSS, { flat = true })
end

-- Three's rotation.set(x, y, z, 'YXZ') on a node: the Y turn goes on a wrapper group (returned).
local function yxz(G, node, x, y, z)
	local wrap = G.group()
	wrap.rotation.y = y
	node.rotation:set(x, 0, z)
	wrap:add(node)
	return wrap
end

return {
	-- Black garlic (aged until it turns black and sweet): dark shiny cloves, golden straw paper skin.
	["garlic-black"] = {
		recolor = {
			[BULB] = 0x35271f,
			[GROOVE] = 0x1e1511,
			[LID] = 0x4d392d,
			[ARM] = 0x2c2019,
			[LEG] = 0x2a1e18,
			[NECK] = 0xd9a84e,
			[TUFT] = 0xa87b2e,
			[PEEL] = 0xe3bb5c,
			[PEEL_DARK] = 0xc79a3e,
			[BROW] = 0xe3bb5c,
			[CHEEK] = 0xc76f6a,
			[MOUTH] = 0x8a2f2a,
		},
		extras = function(rig, G, P)
			-- The shine of a sticky black clove, on the forehead's side.
			rig.node("torso"):add(G.part(garlicShell(G, 1.11, 1.39, 0.86, 1.2, 0.008), 0x7a6152, { flat = true }))
		end,
	},

	-- Vampire hunter: long dark coat with a tall collar, a bandolier of garlic cloves with the green
	-- cross for a pendant, a wooden stake in the satchel. The peeling paper is the coat's torn lining.
	["garlic-vampire"] = {
		recolor = {
			[ARM] = 0x2d2a38,
			[LEG] = 0x1f1d27,
			[BOOT] = 0x15141a,
			[GLOVE] = 0x6d4c41,
			[CUFF] = 0x4e342e,
			[BAG] = LEATHER,
			[BAG_FLAP] = LEATHER_DARK,
			[STRAP] = 0x4e342e,
			[PEEL] = 0x3a3648,
			[PEEL_DARK] = 0x6a2c4a,
		},
		hide = { "bag-cross", "bag-patch" },
		extras = function(rig, G, P)
			local torso = rig.node("torso")
			local COAT = 0x2d2a38
			local LINING = 0x6a2c4a
			-- Coat: the back and the sides, open on the face; it hangs straight from the belly like a cape.
			local coat = dress(G, COAT, 0.26, 1.26, GARLIC_FACE_EDGE, TURN - GARLIC_FACE_EDGE, hanging(0.04))
			-- Tall collar standing away from the head, plum inside.
			local open = 1.0
			local function flare(y)
				return 0.045 + (y - 1.16) * 0.7
			end
			local collar = dress(G, COAT, 1.16, 1.58, open, TURN - open, flare)
			local lining = G.part(
				garlicShell(G, 1.2, 1.58, open, TURN - open, function(y)
					return flare(y) - 0.012
				end),
				LINING,
				{ flat = true }
			)
			torso:add(coat, collar, lining)

			-- Bandolier: garlic cloves strung along the strap, across the front.
			for _, azimuth in { -0.36, -0.1, 0.44, 0.7 } do
				local bead = G.part(G.sphere(0.085), CLOVE, { flat = true })
				bead.scale:set(0.85, 1.3, 0.7)
				bead.position:copy(garlicSurface(G, azimuth, garlicStrapHeight(azimuth) - 0.05, 0.06))
				bead.rotation:set(0, azimuth, azimuth * 0.5 + 0.15)
				torso:add(bead)
			end
			-- The green cross hangs from it as a pendant.
			local pendant = crossSign(G, 0.2)
			pendant.position:copy(garlicSurface(G, 0.17, garlicStrapHeight(0.17) - 0.13, 0.06))
			pendant.rotation:set(0.25, 0.17, 0.12)
			torso:add(pendant)

			-- Wooden stake stuck in the satchel, point up.
			local stake = G.part(G.merge(G.cylinder(0.045, 0.04, 0.4, 6), G.cone(0.045, 0.16, 6):translate(0, 0.28, 0)), WOOD, { flat = true })
			stake.position:set(0.2, 0.1, -0.08)
			stake.rotation.z = -0.3
			rig.node("bag"):add(stake)
		end,
	},

	-- Doctor Garlic: open white coat, stethoscope around the neck, a head mirror on the forehead,
	-- round golden glasses, and the satchel is a leather doctor's case with the green cross.
	["garlic-doctor"] = {
		recolor = {
			[ARM] = 0xf7f9fa,
			[LEG] = 0xdfe5e8,
			[BOOT] = SLATE,
			[GLOVE] = 0xa5d6a7,
			[BAG] = LEATHER,
			[BAG_FLAP] = LEATHER_DARK,
			[STRAP] = LEATHER_DARK,
			[PATCH] = 0xffffff,
		},
		hide = { "peel", "bag-cloves" },
		extras = function(rig, G, P)
			local torso = rig.node("torso")
			local WHITE = 0xf7f9fa
			local WHITE_SHADE = 0xdfe5e8
			local edge = GARLIC_FACE_EDGE
			-- Lab coat, open on the face, with its collar turned down and a breast pocket with pens.
			local coat = dress(G, WHITE, 0.4, 1.24, edge, TURN - edge, hanging(0.04))
			local collar = dress(G, WHITE_SHADE, 1.1, 1.3, edge + 0.04, TURN - edge - 0.04, 0.08)
			local pocket = dress(G, WHITE_SHADE, 0.6, 0.82, 0.92, 1.36, 0.065)
			local pens = G.part(
				G.merge(G.box(0.035, 0.13, 0.03):translate(-0.04, 0, 0), G.box(0.035, 0.1, 0.03):translate(0.03, -0.015, 0)),
				CROSS
			)
			pens.position:copy(garlicSurface(G, 1.12, 0.85, 0.075))
			pens.rotation.y = 1.12
			torso:add(coat, collar, pocket, pens)

			-- Stethoscope: around the back of the neck, both ends hanging in front over the coat.
			local hose = tube(G, {
				{ -0.9, 1.0, 0.1 },
				{ -0.98, 1.16, 0.1 },
				{ -1.35, 1.3, 0.1 },
				{ -2.2, 1.34, 0.1 },
				{ -math.pi, 1.35, 0.1 },
				{ -TURN + 2.2, 1.34, 0.1 },
				{ -TURN + 1.35, 1.3, 0.1 },
				{ -TURN + 0.98, 1.14, 0.1 },
				{ -TURN + 0.9, 0.96, 0.1 },
				{ -TURN + 0.88, 0.84, 0.1 },
			}, 0.03, SLATE)
			local chestPiece = G.part(G.cylinder(0.085, 0.085, 0.04, 10), STEEL, { flat = true })
			local chestWrap = yxz(G, chestPiece, math.pi / 2, 0.88, 0)
			chestWrap.position:copy(garlicSurface(G, 0.88, 0.78, 0.11))
			torso:add(hose, chestWrap)

			-- Head mirror: a band around the forehead and the shiny disc in front (not on top).
			local band = dress(G, SLATE, 1.4, 1.47, 0, TURN, 0.012)
			local mirrorAt = garlicSurface(G, 0.1, 1.5, 0.07)
			local mirror = G.part(G.cylinder(0.15, 0.15, 0.035, 12), STEEL, { flat = true })
			local mirrorWrap = yxz(G, mirror, math.pi / 2 - 0.75, 0.1, 0)
			mirrorWrap.position:copy(mirrorAt)
			local hole = G.part(G.cylinder(0.04, 0.04, 0.045, 8), SLATE)
			local holeWrap = yxz(G, hole, math.pi / 2 - 0.75, 0.1, 0)
			holeWrap.position:copy(mirrorAt)
			torso:add(band, mirrorWrap, holeWrap)

			-- Round glasses: a golden rim around each eye, and the bridge. The eyes sit where the model
			-- puts them (on the face clove, turned YXZ (-0.28, azimuth * 0.7, 0)).
			local face = rig.node("face")
			local rims = {}
			for i, e in { { -0.21, 1.1, 0.15 }, { 0.23, 1.14, 0.18 } } do
				local azimuth = azimuthAt(e[1], e[2])
				local at = garlicSurface(G, azimuth, e[2], -0.04)
				local pitch, turn = -0.28, azimuth * 0.7
				local radius = e[3] * 1.13
				-- (0, 0, 0.07) turned by the eye, plus the eye's position.
				local k = 0.07
				local front = G.v3(
					at.x + k * math.cos(pitch) * math.sin(turn),
					at.y - k * math.sin(pitch),
					at.z + k * math.cos(pitch) * math.cos(turn)
				)
				local rim = G.part(G.torus(radius, 0.022, 5, 14), GOLD)
				local wrap = yxz(G, rim, pitch, turn, 0)
				wrap.position:copy(front)
				face:add(wrap)
				rims[i] = { front = front, radius = radius }
			end
			local left, right = rims[1], rims[2]
			local from = left.front:clone():add(G.v3(left.radius, 0.02, 0.02))
			local to = right.front:clone():add(G.v3(-right.radius, 0.02, 0.02))
			face:add(G.part(G.segment(from, to, 0.02), GOLD))

			-- Doctor's case: a handle and a golden clasp; the cross and its plate a little bigger.
			local bag = rig.node("bag")
			local handle = G.part(G.torus(0.1, 0.025, 5, 8, math.pi), LEATHER_DARK)
			handle.position.y = 0.01
			local clasp = G.part(G.box(0.09, 0.08, 0.04), GOLD, { flat = true })
			clasp.position:set(0, -0.06, 0.16)
			bag:add(handle, clasp)
			rig.node("bag-patch").scale:multiplyScalar(1.2)
			rig.node("bag-cross").scale:multiplyScalar(1.2)
		end,
	},
}
