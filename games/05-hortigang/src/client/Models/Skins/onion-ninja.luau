--!nocheck
-- Port of packages/client/src/models/skins/onion-ninja.ts
-- Skins of the Cebola Ninja. Colors and part names come from Models/onion-ninja.luau.
-- The body is a pointed onion bulb (`onionRadiusAt`, `onionSurface`, `onionShell`): the headband
-- with the eyes goes around it from height 0.8 to 1.07, the mouth is below it at 0.66, the arms come
-- out of the sides at 0.7, and hats sit on the pointed top from about 1.28 up (skins leave it alone).
-- While she is cloaked the model draws every part, these included, as a see-through shadow.
--
-- The body helpers are copies of the model's (a model module only returns its factory). Clothes
-- (sheets over the bulb in three.js) are flat panels between points of the skin; a whole turn is a
-- stack of cylinders.

-- Colors of the original model (ONION_COLORS).
local C = {
	bulb = 0xf3e5f5,
	layer = 0xce93d8,
	tip = 0xb98ad6,
	sprout = 0x4caf50,
	sproutLeaf = 0x7cb342,
	band = 0x2a2630,
	tail = 0x232029,
	lid = 0x1c1a21,
	eye = 0xfffdf7,
	pupil = 0x1a1a1a,
	mouth = 0x4a2a4f,
	arm = 0xdcc3ea,
	leg = 0xcfb2e0,
	hand = 0x3a3542,
	boot = 0x2f2b36,
	blade = 0xb0bec5,
	handle = 0x6d4c41,
}

local GOLD = 0xffb300 -- PALETTE.superGold
local CREAM = 0xfff3d6 -- PALETTE.cream
local TURN = math.pi * 2

----------------------------------------------------------------------------
-- Copies of the model's body helpers.
----------------------------------------------------------------------------
local FACETS = 12
local STEP = TURN / FACETS
local PROFILE = {
	{ 0.25, 0.02 },
	{ 0.28, 0.24 },
	{ 0.36, 0.39 },
	{ 0.48, 0.47 },
	{ 0.62, 0.5 },
	{ 0.78, 0.49 },
	{ 0.94, 0.44 },
	{ 1.08, 0.36 },
	{ 1.2, 0.27 },
	{ 1.31, 0.19 },
	{ 1.41, 0.13 },
	{ 1.48, 0.09 },
	{ 1.51, 0.02 },
}
local BULB_BOTTOM = PROFILE[1][1]
local ONION_BAND = { bottom = 0.8, top = 1.07, lift = 0.03 }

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

local STACK = {}
for i = 1, #PROFILE - 1 do
	local y0, y1 = PROFILE[i][1], PROFILE[i + 1][1]
	local n = if math.abs(PROFILE[i + 1][2] - PROFILE[i][2]) > 0.1 then 2 else 1
	for k = 0, n - 1 do
		local a, b = y0 + (y1 - y0) * k / n, y0 + (y1 - y0) * (k + 1) / n
		table.insert(STACK, { a, b, profileRadius((a + b) / 2) * 0.95 })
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

local function lopsided(azimuth)
	return 1 + 0.03 * math.sin(azimuth + 2.1) + 0.02 * math.sin(2 * azimuth + 0.5)
end

local function onionSurface(G, azimuth, y, lift)
	lift = lift or 0
	local f = azimuth / STEP - 0.5
	local k = math.floor(f)
	local t = f - k
	local a0 = (k + 0.5) * STEP
	local a1 = a0 + STEP
	local r0 = profileRadius(y) * lopsided(a0)
	local r1 = profileRadius(y) * lopsided(a1)
	local x = math.sin(a0) * r0 * (1 - t) + math.sin(a1) * r1 * t
	local z = math.cos(a0) * r0 * (1 - t) + math.cos(a1) * r1 * t
	local length = math.sqrt(x * x + z * z)
	if length == 0 then
		length = 1
	end
	local floor = bulbRadius(y)
	if length < floor then
		x, z = x / length * floor, z / length * floor
		length = floor
	end
	local out = lift / math.cos((t - 0.5) * STEP)
	return G.v3(x + (x / length) * out, y, z + (z / length) * out)
end

local function onionRadiusAt(G, y, azimuth)
	local p = onionSurface(G, azimuth or 0, y)
	return math.sqrt(p.x * p.x + p.z * p.z)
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

-- onionShell: a sheet that follows the skin of the bulb between two heights and two azimuths
-- (`from` < `to`), `lift` above it (a number, or a function of height and azimuth).
local function onionShell(G, bottom, top, from, to, lift)
	lift = lift or 0
	local ys = { bottom }
	for _, p in PROFILE do
		local y = p[1]
		if y > bottom + 0.015 and y < top - 0.05 and y - ys[#ys] >= 0.12 then
			table.insert(ys, y)
		end
	end
	table.insert(ys, top)
	local geos = {}
	if to - from >= TURN - 1e-6 then
		for i = 1, #ys - 1 do
			local y0, y1 = ys[i], ys[i + 1]
			local function widest(y)
				local r = 0
				for k = 0, FACETS - 1 do
					local a = (k + 0.5) * STEP
					r = math.max(r, onionRadiusAt(G, y, a) + liftAt(lift, y, a))
				end
				return r
			end
			table.insert(geos, G.cylinder(widest(y1), widest(y0), y1 - y0, FACETS):translate(0, (y0 + y1) / 2, 0))
		end
	else
		local azimuths = steps(from, to, 0.5)
		local rows = {}
		for i, y in ys do
			rows[i] = {}
			for j, a in azimuths do
				rows[i][j] = onionSurface(G, a, y, liftAt(lift, y, a))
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
	return G.part(onionShell(G, bottom, top, from, to, lift), color, { flat = true })
end

-- Lift of a skirt: it follows the body down to the belly and hangs from there, flaring a little.
local function hanging(G, lift, flare)
	flare = flare or 0
	return function(y, azimuth)
		return lift
			+ (if y < 0.6
				then math.max(0, onionRadiusAt(G, 0.6, azimuth) * 0.98 - onionRadiusAt(G, y, azimuth)) + (0.6 - y) * flare
				else 0)
	end
end

-- A ring lying flat (its hole along Y), `bite` radians of it missing.
local function ring(G, radius, tubeRadius, color, bite)
	return G.part(G.torus(radius, tubeRadius, 6, 14, TURN - (bite or 0)):rotateX(math.pi / 2), color, { flat = true })
end

-- onionBlade (copy of the model's): a flat blade standing along +Y from its heel, cutting edge
-- toward -X; `bend` curves it back like a katana.
local function onionBlade(G, length, width, bend, color)
	bend = bend or 0
	local STEPS = 5
	local function spineAt(u)
		return width * 0.3 + bend * u * u
	end
	local function taperAt(u)
		return if u < 0.6 then 1 else 1 - ((u - 0.6) / 0.4) ^ 1.7
	end
	local geos = {}
	for i = 0, STEPS - 1 do
		local u0, u1 = i / STEPS, (i + 1) / STEPS
		local back0, back1 = spineAt(u0), spineAt(u1)
		local edge0, edge1 = back0 - width * taperAt(u0), back1 - width * math.max(taperAt(u1), 0.15)
		local h = length / STEPS
		local w = ((back0 - edge0) + (back1 - edge1)) / 2
		local cx = ((back0 + edge0) + (back1 + edge1)) / 4
		local lean = math.atan2((back1 + edge1) / 2 - (back0 + edge0) / 2, h)
		table.insert(geos, G.box(w, h * 1.04, 0.024):rotateZ(-lean):translate(cx, (u0 + u1) / 2 * length, 0))
	end
	local g = G.group()
	g:add(G.part(G.merge(table.unpack(geos)), color or C.blade, { flat = true }))
	return g
end

return {
	-- Red onion: the purple-red bulb with pale lines between its layers, and a white headband.
	["onion-red"] = {
		recolor = {
			[C.bulb] = 0x8e2459,
			[C.layer] = 0xedc7dc,
			[C.tip] = 0x6a1a43,
			[C.arm] = 0x7d1f4e,
			[C.leg] = 0x711b46,
			[C.band] = 0xf7f1f8,
			[C.tail] = 0xe6dcea,
		},
	},

	-- Samurai: red headband with a golden crest, shoulder plates, a skirt of armor plates under a
	-- sash, and a katana instead of the kitchen knives (its scabbard on the left hip).
	["onion-samurai"] = {
		recolor = {
			[C.band] = 0xb3202c,
			[C.tail] = 0x9c1b26,
		},
		hide = { "knife-left", "knife-right" },
		extras = function(rig, G, P)
			local torso = rig.node("torso")
			local ARMOR = 0x3a3340
			local ARMOR_LIGHT = 0x554b5e
			local SASH = 0xe8d9b0
			local SCABBARD = 0x2b2530

			-- Skirt: six plates hanging from the sash, each with a golden edge.
			local function skirt(color, top, lift, which)
				local geos = {}
				for k = 0, 5 do
					if which(k) then
						table.insert(geos, onionShell(G, 0.27, top, (k * TURN) / 6 - 0.42, (k * TURN) / 6 + 0.42, lift))
					end
				end
				return G.part(G.merge(table.unpack(geos)), color, { flat = true })
			end
			torso:add(
				skirt(ARMOR, 0.57, hanging(G, 0.035, 0.3), function(k)
					return k % 2 == 0
				end),
				skirt(ARMOR_LIGHT, 0.57, hanging(G, 0.035, 0.3), function(k)
					return k % 2 == 1
				end),
				skirt(GOLD, 0.33, hanging(G, 0.05, 0.3), function()
					return true
				end)
			)
			torso:add(dress(G, SASH, 0.54, 0.63, 0, TURN, 0.045))
			local sashKnot = G.part(G.dodecahedron(0.075), SASH, { flat = true })
			sashKnot.position:copy(onionSurface(G, 0.55, 0.58, 0.09))
			torso:add(sashKnot)

			-- Shoulder plates: three slats each, stepping down and out.
			for _, side in { -1, 1 } do
				local pad = G.group()
				pad.position:copy(onionSurface(G, (side * math.pi) / 2, 0.84, -0.02))
				pad.rotation.z = -side * 0.55
				for i = 0, 2 do
					local color = if i == 2 then GOLD elseif i == 1 then ARMOR_LIGHT else ARMOR
					local slat = G.part(G.box(0.13, 0.045, 0.4 - i * 0.03), color, { flat = true })
					slat.position:set(side * (0.05 + i * 0.1), -i * 0.012, 0)
					pad:add(slat)
				end
				torso:add(pad)
			end

			-- Golden crest on the forehead, above the headband (not on top).
			local crest = G.part(G.torus(0.1, 0.028, 5, 8, math.pi):rotateZ(math.pi), GOLD, { flat = true })
			crest.position:copy(onionSurface(G, 0, ONION_BAND.top + 0.12, 0.03))
			crest.rotation.x = -0.45
			rig.node("band"):add(crest)

			-- Katana in the right fist: long handle, round golden guard, curved blade.
			local katana = G.group()
			local handle = G.part(G.box(0.055, 0.26, 0.045), ARMOR, { flat = true })
			handle.position.y = 0.01
			local wrap = G.part(G.box(0.062, 0.05, 0.052), GOLD)
			wrap.position.y = -0.06
			local guard = G.part(G.cylinder(0.085, 0.085, 0.03, 8), GOLD, { flat = true })
			guard.position.y = 0.155
			local blade = onionBlade(G, 0.78, 0.075, 0.07)
			blade.position.y = 0.17
			katana:add(handle, wrap, guard, blade)
			rig.node("grip-right"):add(katana)

			-- Its scabbard through the sash on the left hip, pointing back.
			local hip = onionSurface(G, -1.75, 0.58, 0.1)
			local mouthEnd = hip:clone():add(G.v3(0.02, 0.07, 0.24))
			local tipEnd = hip:clone():add(G.v3(-0.1, -0.16, -0.62))
			local scabbard = P.limb(mouthEnd, tipEnd, 0.042, SCABBARD)
			local cap = G.part(G.sphere(0.052), GOLD, { flat = true })
			cap.position:copy(tipEnd)
			local collar = G.part(G.sphere(0.052), GOLD, { flat = true })
			collar.position:copy(mouthEnd)
			torso:add(scabbard, cap, collar)
		end,
	},

	-- Onion rings: she is breaded and fried. Golden crumbed body, fried rings around the body and the
	-- arms (someone took a bite of one), a ketchup headband and a little pot of sauce at the waist.
	["onion-rings"] = {
		recolor = {
			[C.bulb] = 0xe2a03c,
			[C.layer] = 0xbf7a22,
			[C.tip] = 0xc98628,
			[C.arm] = 0xd9953a,
			[C.leg] = 0xcf8a30,
			[C.band] = 0xb3261e,
			[C.tail] = 0xa02019,
			[C.boot] = 0x6d4c41,
			[C.hand] = 0x8a5a2b,
		},
		extras = function(rig, G, P)
			local torso = rig.node("torso")
			local RING = 0xf2c468
			local CRUMB = 0xf7dc9a
			local SAUCE = 0xb3261e
			local CORD = 0x6d4c41

			-- Crumbs of breading stuck all over her (little tetrahedra in three.js: little balls here).
			local crumbs = {}
			for i = 0, 21 do
				local azimuth = i * 2.4 + 0.5
				local y = 0.34 + ((i * 0.37) % 1) * 0.98
				if not (y > ONION_BAND.bottom - 0.05 and y < ONION_BAND.top + 0.05) then
					local at = onionSurface(G, azimuth, y, 0.008)
					table.insert(crumbs, G.tetrahedron(0.04 + (i % 3) * 0.008):translate(at.x, at.y, at.z))
				end
			end
			torso:add(G.part(G.merge(table.unpack(crumbs)), CRUMB, { flat = true }))

			-- A big ring low around the belly, with a bite taken out of it, and one tossed over her pointed head.
			local belly = ring(G, onionRadiusAt(G, 0.45) + 0.06, 0.078, RING, 0.55)
			belly.position.y = 0.45
			belly.rotation:set(-0.05, -0.95, 0.07)
			local top = ring(G, onionRadiusAt(G, 1.17) + 0.065, 0.066, RING)
			top.position:set(0.015, 1.17, -0.01)
			top.rotation:set(0.06, 0, -0.11)
			torso:add(belly, top)
			-- Small ones on the arms, like bracelets.
			for _, entry in { { "arm-left", { -0.15 } }, { "arm-right", { -0.1, -0.2 } } } do
				for n, y in entry[2] do
					local bracelet = ring(G, 0.075, 0.036, RING)
					bracelet.position.y = y
					bracelet.rotation.z = if n > 1 then -0.2 else 0.15
					rig.node(entry[1]):add(bracelet)
				end
			end

			-- The pot of sauce, hanging from a cord around the waist.
			torso:add(dress(G, CORD, 0.625, 0.665, 0, TURN, 0.012))
			local pot = G.group()
			local POT_AT = -0.62
			pot.position:copy(onionSurface(G, POT_AT, 0.585, 0.11))
			-- rotation.set(0, POT_AT, 0.1, 'YXZ'): with no X turn the XYZ order gives the same.
			pot.rotation:set(0, POT_AT, 0.1)
			local cup = G.part(G.cylinder(0.115, 0.088, 0.13, 8), CREAM, { flat = true })
			local sauce = G.part(G.cylinder(0.098, 0.098, 0.03, 8), SAUCE)
			sauce.position.y = 0.056
			pot:add(cup, sauce)
			torso:add(pot)
		end,
	},
}
