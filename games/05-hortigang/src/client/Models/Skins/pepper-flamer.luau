--!nocheck
-- Port of packages/client/src/models/skins/pepper-flamer.ts
-- Skins of the Pimenta Lança-Chamas. Colors and part names come from Models/pepper-flamer.luau.
-- The body is a chili standing on its tip: straight from height 0.64 up (radius `pepperRadiusAt`),
-- bent below into a tip that curls behind the left leg (`pepperSpine`). The face takes the front
-- from 0.75 to 1.4, with the cheeks sticking out to the sides; the canister covers the back.
--
-- The body helpers (pepperRadiusAt, pepperSpine, PEPPER_MUZZLE) are copies of the model's: a model
-- module only returns its factory.

-- Colors of the original model.
local RED = 0xd32f2f
local RED_DARK = 0xa31515
local LIP = 0x8e1010
local LEAF = 0x4caf50 -- PALETTE.leaf500
local LEAF_DARK = 0x2e7d32
local TANK = 0xffc928
local TANK_DARK = 0xd98e00
local METAL = 0x6b7682
local METAL_DARK = 0x3a3f45
local CUFF = 0xe0cfa3
local BOOT = 0x5d4037

local CARROT = 0xff8a1f -- PALETTE.carrot500
local CREAM = 0xfff3d6 -- PALETTE.cream
local GOLD = 0xffb300 -- PALETTE.superGold
local GOLD_DARK = 0xd98e00
local JADE = 0x2bb673
local STEEL = 0xb0bec5 -- PALETTE.robotSteel
local WOOD = 0x8d5a3b
local RUBBER = 0x2b2b2b
local COAT = 0xffc928

local TURN = math.pi * 2

----------------------------------------------------------------------------
-- Copies of the model's body helpers.
----------------------------------------------------------------------------
local HIP_Y = 0.64
local PROFILE = {
	{ HIP_Y, 0.33 },
	{ 0.9, 0.42 },
	{ 1.15, 0.46 },
	{ 1.3, 0.45 },
	{ 1.4, 0.37 },
	{ 1.47, 0.22 },
	{ 1.52, 0.1 },
}
local SPINE = {
	{ -0.8, 0.5, -0.56 },
	{ -0.68, 0.29, -0.52 },
	{ -0.41, 0.23, -0.42 },
	{ -0.13, 0.4, -0.22 },
	{ 0, 0.64, -0.04 },
	{ 0, 0.95, 0 },
	{ 0, 1.25, 0 },
	{ 0, 1.52, 0 },
}
local MUZZLE = { x = 0.13, y = -0.15, z = 0.94 } -- PEPPER_MUZZLE

local function pepperRadiusAt(y)
	if y <= HIP_Y then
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

local function nonuniform(x0, x1, x2, x3, dt0, dt1, dt2, t)
	local t1 = (x1 - x0) / dt0 - (x2 - x0) / (dt0 + dt1) + (x2 - x1) / dt1
	local t2 = (x2 - x1) / dt1 - (x3 - x1) / (dt1 + dt2) + (x3 - x2) / dt2
	t1 *= dt1
	t2 *= dt1
	local c2 = -3 * x1 + 3 * x2 - 2 * t1 - t2
	local c3 = 2 * x1 - 2 * x2 + t1 + t2
	return x1 + t1 * t + c2 * t * t + c3 * t * t * t
end

local function dist2(a, b)
	return (a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2
end

-- CatmullRomCurve3.getPoint(t) (open, centripetal); points are {x, y, z}.
local function curvePoint(t)
	local points = SPINE
	local l = #points
	local p = (l - 1) * t
	local intPoint = math.floor(p)
	local weight = p - intPoint
	if weight == 0 and intPoint == l - 1 then
		intPoint = l - 2
		weight = 1
	end
	local p0 = if intPoint > 0
		then points[intPoint]
		else { 2 * points[1][1] - points[2][1], 2 * points[1][2] - points[2][2], 2 * points[1][3] - points[2][3] }
	local p1 = points[intPoint + 1]
	local p2 = points[intPoint + 2]
	local p3 = if intPoint + 2 < l
		then points[intPoint + 3]
		else { 2 * points[l][1] - points[l - 1][1], 2 * points[l][2] - points[l - 1][2], 2 * points[l][3] - points[l - 1][3] }
	local dt0 = dist2(p0, p1) ^ 0.25
	local dt1 = dist2(p1, p2) ^ 0.25
	local dt2 = dist2(p2, p3) ^ 0.25
	if dt1 < 1e-4 then
		dt1 = 1
	end
	if dt0 < 1e-4 then
		dt0 = dt1
	end
	if dt2 < 1e-4 then
		dt2 = dt1
	end
	return {
		nonuniform(p0[1], p1[1], p2[1], p3[1], dt0, dt1, dt2, weight),
		nonuniform(p0[2], p1[2], p2[2], p3[2], dt0, dt1, dt2, weight),
		nonuniform(p0[3], p1[3], p2[3], p3[3], dt0, dt1, dt2, weight),
	}
end

local ARC = { 0 }
do
	local last = curvePoint(0)
	local sum = 0
	for p = 1, 200 do
		local current = curvePoint(p / 200)
		sum += math.sqrt(dist2(current, last))
		ARC[p + 1] = sum
		last = current
	end
end

local function spinePointAt(u)
	local il = #ARC
	local target = u * ARC[il]
	local low, high = 1, il
	while low <= high do
		local i = math.floor(low + (high - low) / 2)
		local cmp = ARC[i] - target
		if cmp < 0 then
			low = i + 1
		elseif cmp > 0 then
			high = i - 1
		else
			high = i
			break
		end
	end
	local i = math.max(1, high)
	local t
	if ARC[i] == target or i >= il then
		t = (i - 1) / (il - 1)
	else
		t = (i - 1 + (target - ARC[i]) / (ARC[i + 1] - ARC[i])) / (il - 1)
	end
	return curvePoint(t)
end

local HIP_AT = 1
for i = 30, 100 do
	if spinePointAt(i / 100)[2] >= HIP_Y then
		HIP_AT = i / 100
		break
	end
end

-- The chili at `u` along its spine (0 = the end of the tip, 1 = the top): center {x, y, z} and radius.
local function pepperSpine(u)
	local c = spinePointAt(u)
	local radius = if u < HIP_AT then pepperRadiusAt(HIP_Y) * (u / HIP_AT) ^ 0.8 else pepperRadiusAt(c[2])
	return c, radius
end

----------------------------------------------------------------------------
-- Geometry helpers.
----------------------------------------------------------------------------

-- Point on the skin of the straight part of the body: `azimuth` radians around it (0 = front,
-- positive = toward +X, the nozzle's side).
local function around(G, azimuth, y, lift)
	local r = pepperRadiusAt(y) + (lift or 0)
	return G.v3(math.sin(azimuth) * r, y, math.cos(azimuth) * r)
end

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

-- Evenly spaced values from a to b, at most `maxStep` apart (both ends included).
local function steps(a, b, maxStep)
	local n = math.max(1, math.ceil((b - a) / maxStep - 1e-6))
	local out = {}
	for i = 0, n do
		out[i + 1] = a + (b - a) * i / n
	end
	return out
end

-- Lathe-like band around the straight body: `profile` is a list of {radius, y}, swept from
-- `phiStart` for `phiLength` radians (LatheGeometry). A whole turn is a stack of cylinders;
-- a partial one is a sheet of flat panels (Scene3 has no open cylinders).
local function latheGeo(G, profile, phiStart, phiLength)
	local geos = {}
	if phiLength >= TURN - 1e-6 then
		for i = 1, #profile - 1 do
			local r0, y0 = profile[i][1], profile[i][2]
			local r1, y1 = profile[i + 1][1], profile[i + 1][2]
			table.insert(geos, G.cylinder(r1, r0, math.abs(y1 - y0), 12):translate(0, (y0 + y1) / 2, 0))
		end
	else
		local azimuths = steps(phiStart, phiStart + phiLength, 0.45)
		for i = 1, #profile - 1 do
			local r0, y0 = profile[i][1], profile[i][2]
			local r1, y1 = profile[i + 1][1], profile[i + 1][2]
			for j = 1, #azimuths - 1 do
				local a0, a1 = azimuths[j], azimuths[j + 1]
				table.insert(
					geos,
					quadGeo(
						G,
						G.v3(math.sin(a0) * r0, y0, math.cos(a0) * r0),
						G.v3(math.sin(a1) * r0, y0, math.cos(a1) * r0),
						G.v3(math.sin(a0) * r1, y1, math.cos(a0) * r1),
						G.v3(math.sin(a1) * r1, y1, math.cos(a1) * r1),
						0.025
					)
				)
			end
		end
	end
	return G.merge(table.unpack(geos))
end

-- A sleeve over the straight part of the body between two heights, `lift` above the skin.
-- `open` leaves a gap that wide (radians) at the front, for the face.
local function sleeve(G, color, bottom, top, lift, open)
	open = open or 0
	local count = math.max(1, math.floor((top - bottom) / 0.1 + 0.5))
	local profile = {}
	for i = 0, count do
		local y = bottom + ((top - bottom) * i) / count
		table.insert(profile, { pepperRadiusAt(y) + lift, y })
	end
	return G.part(latheGeo(G, profile, open / 2, TURN - open), color, { flat = true })
end

-- Geometry of a spike with its base at `base`, pointing along `direction`.
local function spike(G, base, direction, radius, length, sides)
	local d = direction:clone():normalize()
	return G.cone(radius, length, sides or 4)
		:translate(0, length / 2, 0)
		:rotateX(math.acos(math.clamp(d.y, -1, 1)))
		:rotateY(math.atan2(d.x, d.z))
		:translate(base.x, base.y, base.z)
end

local function merged(G, geometries, color)
	return G.part(G.merge(table.unpack(geometries)), color, { flat = true })
end

return {
	-- Jalapeño: another pepper of the same family. Dark green, a dry brown stalk, an orange canister,
	-- and the little cork scars jalapeños get. The cheeks stay red: it is just as hot.
	["pepper-jalapeno"] = {
		recolor = {
			[RED] = 0x2f7d32,
			[RED_DARK] = 0x1b5e20,
			[LIP] = 0x174d1b,
			[LEAF] = 0xc9a66b,
			[LEAF_DARK] = 0xa1824a,
			[TANK] = CARROT,
			[TANK_DARK] = 0xd96a0a,
		},
		extras = function(rig, G, P)
			local scars = {}
			for _, s in { { -0.95, 1.2, 0.13, 0.25 }, { -1.12, 1.12, 0.1, 0.1 }, { -0.82, 1.08, 0.08, 0.35 } } do
				local azimuth, y, length, tilt = s[1], s[2], s[3], s[4]
				local at = around(G, azimuth, y, 0.004)
				table.insert(scars, G.box(0.018, length, 0.012):rotateZ(tilt):rotateY(azimuth):translate(at.x, at.y, at.z))
			end
			rig.node("torso"):add(G.part(G.merge(table.unpack(scars)), CREAM))
		end,
	},

	-- Firefighter (the irony): yellow turnout coat with reflective stripes, rubber boots, the canister
	-- is a fire extinguisher with its label, and a fire axe hangs from the hip.
	["pepper-firefighter"] = {
		recolor = { [RED_DARK] = COAT, [TANK] = RED, [TANK_DARK] = RED_DARK, [BOOT] = RUBBER, [CUFF] = STEEL },
		hide = { "tank-valve" },
		extras = function(rig, G, P)
			local torso = rig.node("torso")
			-- Coat: a skirt all around under the face, and the back and sides up to the neck, collar raised.
			local open = 2.7
			local skirt = sleeve(G, COAT, 0.52, 0.75, 0.035)
			local back = sleeve(G, COAT, 0.75, 1.16, 0.035, open)
			local hemStripe = sleeve(G, STEEL, 0.58, 0.65, 0.05, 0)
			local backStripe = sleeve(G, STEEL, 0.94, 1.01, 0.05, open)
			-- The collar flares out, so the coat shows from above too.
			local neck = pepperRadiusAt(1.14)
			local collar = G.part(
				latheGeo(G, { { neck + 0.03, -0.08 }, { neck + 0.2, 0.08 }, { neck + 0.12, 0.09 } }, open / 2, TURN - open),
				COAT,
				{ flat = true }
			)
			collar.position.y = 1.2
			torso:add(skirt, back, hemStripe, backStripe, collar)

			-- Extinguisher: a label with a flame on it, and the squeeze handle with its gauge.
			local tank = rig.node("tank")
			local label = G.part(G.cylinder(0.252, 0.252, 0.22, 10), CREAM, { flat = true })
			label.position.y = 0.03
			local flame = G.part(G.octahedron(0.07), CARROT, { flat = true })
			flame.scale:set(0.8, 1.2, 0.3)
			flame.position:set(0, 0.03, -0.25)
			local head = G.part(G.cylinder(0.07, 0.1, 0.12, 8), METAL_DARK, { flat = true })
			head.position.y = 0.43
			local lever = G.part(G.box(0.08, 0.04, 0.3), METAL_DARK, { flat = true })
			lever.position:set(0, 0.53, -0.04)
			lever.rotation.x = 0.3
			local gauge = G.part(G.cylinder(0.055, 0.055, 0.04, 8), CREAM, { flat = true })
			gauge.rotation.z = math.pi / 2
			gauge.position:set(-0.1, 0.44, 0)
			tank:add(label, flame, head, lever, gauge)

			-- Fire axe on the left hip, blade out.
			local axe = G.group()
			axe.position:set(-0.47, 0.72, 0.02)
			axe.rotation.z = 0.2
			axe:add(P.limb(G.v3(0, -0.24, 0), G.v3(0, 0.26, 0), 0.03, WOOD))
			local axeHead = G.part(G.box(0.14, 0.13, 0.06), RED, { flat = true })
			axeHead.position:set(-0.04, 0.16, 0)
			-- A three-sided prism in three.js; a round disc here.
			local blade = G.part(G.cylinder(0.15, 0.15, 0.04, 3), STEEL, { flat = true })
			blade.rotation:set(math.pi / 2, 0, math.pi / 2)
			blade.scale:set(1.25, 1, 0.75)
			blade.position:set(-0.17, 0.16, 0)
			axe:add(axeHead, blade)
			torso:add(axe)
		end,
	},

	-- Chinese dragon: golden mane, crest and tail tuft, long golden whiskers, antlers to the sides, a
	-- jade pearl of a canister, and a golden dragon head for a nozzle, breathing the pilot flame.
	["pepper-dragon"] = {
		recolor = {
			[LEAF] = GOLD,
			[LEAF_DARK] = GOLD_DARK,
			[TANK] = JADE,
			[TANK_DARK] = GOLD,
			[METAL] = GOLD_DARK,
			[CUFF] = GOLD,
			[BOOT] = GOLD_DARK,
		},
		hide = { "bell" },
		extras = function(rig, G, P)
			local torso = rig.node("torso")

			-- Whiskers: long golden arcs from the lip, sagging in front of the cheeks, tips up.
			for _, side in { -1, 1 } do
				local reach = 0.3
				local half = 1.0
				local whisker = G.part(G.torus(reach, 0.028, 4, 9, half * 2):rotateZ(-math.pi / 2 - half), GOLD)
				whisker.position:set(side * math.sin(half) * reach, math.cos(half) * reach, 0)
				local base = G.group()
				base.position:set(side * 0.07, 0.9, pepperRadiusAt(0.9) + 0.05)
				base.rotation.y = side * 0.2
				base:add(whisker)
				torso:add(base)
			end

			-- Antlers to the sides, swept back (the top of the head stays free for hats).
			for _, side in { -1, 1 } do
				local base = around(G, side * 1.8, 1.3, -0.03)
				local out = G.v3(side * 0.8, 0.45, -0.4):normalize()
				torso:add(merged(G, {
					spike(G, base, out, 0.08, 0.42, 5),
					spike(G, base:clone():addScaledVector(out, 0.16), G.v3(side * 0.25, 0.9, 0.35), 0.05, 0.17, 5),
				}, CREAM))
			end

			-- Crest: down the back of the canister, and on along the bent tip.
			local backward = G.v3(0, 0.45, -1)
			rig.node("tank"):add(merged(G, {
				spike(G, G.v3(0, 0.3, -0.17), backward, 0.1, 0.28),
				spike(G, G.v3(0, 0.06, -0.22), backward, 0.1, 0.28),
				spike(G, G.v3(0, -0.18, -0.22), backward, 0.09, 0.24),
			}, GOLD))
			local tipCrest = {}
			for _, u in { 0.34, 0.24, 0.14 } do
				local c, radius = pepperSpine(u)
				local outward = G.v3(-0.25, 1, -0.45):normalize()
				local base = G.v3(c[1], c[2], c[3]):addScaledVector(outward, radius * 0.8)
				table.insert(tipCrest, spike(G, base, outward, 0.04 + radius * 0.25, 0.1 + radius * 0.6))
			end
			torso:add(merged(G, tipCrest, GOLD))

			-- Tail tuft: golden flames fanning out of the end of the tip.
			local e = pepperSpine(0)
			local e2 = pepperSpine(0.06)
			local endPoint = G.v3(e[1], e[2], e[3])
			local away = G.v3(e[1] - e2[1], e[2] - e2[2], e[3] - e2[3]):normalize()
			local side = cross(G, away, G.v3(0, 0, 1)):normalize()
			local tuftBase = endPoint:clone():addScaledVector(away, -0.05)
			torso:add(merged(G, {
				spike(G, tuftBase, away, 0.09, 0.34, 5),
				spike(G, tuftBase, away:clone():addScaledVector(side, 0.7), 0.07, 0.24, 5),
				spike(G, tuftBase, away:clone():addScaledVector(side, -0.7), 0.07, 0.24, 5),
			}, GOLD))

			-- Dragon head for a nozzle: the pilot flame comes out between the jaws.
			local weapon = rig.node("weapon")
			local m = MUZZLE
			local skull = G.part(G.box(0.3, 0.28, 0.26), GOLD, { flat = true })
			skull.position:set(m.x, m.y + 0.04, m.z - 0.24)
			local snout = G.part(G.box(0.22, 0.11, 0.28), GOLD, { flat = true })
			snout.position:set(m.x, m.y + 0.1, m.z - 0.01)
			snout.rotation.x = -0.12
			local jaw = G.part(G.box(0.2, 0.06, 0.24), GOLD_DARK, { flat = true })
			jaw.position:set(m.x, m.y - 0.11, m.z - 0.03)
			jaw.rotation.x = 0.3
			local eyes = merged(G, {
				G.sphere(0.065):translate(m.x - 0.1, m.y + 0.2, m.z - 0.2),
				G.sphere(0.065):translate(m.x + 0.1, m.y + 0.2, m.z - 0.2),
			}, JADE)
			local headHorns = {}
			for _, s in { -1, 1 } do
				table.insert(headHorns, spike(G, G.v3(m.x + s * 0.1, m.y + 0.15, m.z - 0.33), G.v3(s * 0.35, 0.6, -0.8), 0.05, 0.24, 5))
			end
			weapon:add(skull, snout, jaw, eyes, merged(G, headHorns, CREAM))
		end,
	},
}
