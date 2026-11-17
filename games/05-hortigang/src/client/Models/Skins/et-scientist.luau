--!nocheck
-- Port of packages/client/src/models/skins/et-scientist.ts
-- Skins of the ET Cientista. Colors and part names come from Models/et-scientist.luau.
-- 'torso' starts at the hem of the apron, a fat bell with ten flat sides (`scientistBodyRadius`,
-- `scientistSurface`) up to the collar at 0.69. 'head' is the middle of the skull (SCIENTIST_SKULL:
-- wide and flat), with the jowls under it (SCIENTIST_JOWL, `jowlSurface`) and the brain bump on
-- top, which is where hats sit, so skins leave it alone. The goggles are two tubes turned outward
-- (SCIENTIST_GOGGLES); the eyes are inside them. 'hold' carries both arms and the cannon
-- ('weapon', pointing to +Z: SCIENTIST_CANNON); 'muzzle' flares when he fires and 'muzzle-spin'
-- spins around the cannon's axis.
--
-- The measures and helpers are copies of the model's (a model module only returns its factory).

-- Colors of the original model (SCIENTIST_COLORS).
local C = {
	head = 0x5fd3a6,
	brain = 0x7be0bb,
	lid = 0x4fc497,
	nub = 0x3fae86,
	nubTip = 0x8dfcd6,
	mouth = 0x1f5c4a,
	tooth = 0xffffff,
	rim = 0x37474f,
	strap = 0x263238,
	lens = 0xe0f7fa,
	pupil = 0x2a1b3d,
	glint = 0xfffffe,
	apron = 0xd9a21b,
	trim = 0xb07c12,
	sleeve = 0xd09a1a,
	badge = 0xfff3d6, -- PALETTE.cream
	sign = 0xec407b,
	glove = 0x4e5d66,
	cuff = 0x3f4c54,
	leg = 0x4a5560,
	boot = 0x2f3a40,
	belt = 0x5d4037,
	cork = 0x8d6e63,
	vialPink = 0xf06292,
	vialLime = 0xc6ff00,
	vialCyan = 0x4dd0e1,
	vialOrange = 0xff8a1f, -- PALETTE.carrot500
	vialViolet = 0xb388ff,
	gun = 0xcfd8dc,
	gunDark = 0x607d8b,
	ring = 0x7cfccf, -- PALETTE.alienMint
	tip = 0xec407a,
	cell = 0xf8bbd0,
}

local GOLD = 0xffb300 -- PALETTE.superGold
local CARROT = 0xff8a1f -- PALETTE.carrot500
local STEEL = 0xb0bec5 -- PALETTE.robotSteel
local TURN = math.pi * 2

----------------------------------------------------------------------------
-- Copies of the model's measures.
----------------------------------------------------------------------------
local PROFILE = {
	{ 0, 0.5 },
	{ 0.12, 0.54 },
	{ 0.32, 0.52 },
	{ 0.5, 0.44 },
	{ 0.62, 0.33 },
	{ 0.69, 0.2 },
}
local SIDES = 10
local FACE = TURN / SIDES
local FLAT = math.cos(FACE / 2)
local SCIENTIST_SKULL = { x = 0.62, y = 0.38, z = 0.47, across = 10, down = 8 }
local SCIENTIST_JOWL = { x = 0.44, y = 0.27, z = 0.38, at = { 0, -0.2, 0.05 }, across = 8, down = 6 }
local SCIENTIST_GOGGLES = {
	right = { x = 0.27, y = 0.07, z = 0.414, radius = 0.25, turn = 0.32, back = -0.14, front = 0.1 },
	left = { x = -0.29, y = 0.03, z = 0.414, radius = 0.165, turn = -0.32, back = -0.12, front = 0.09 },
}
local SCIENTIST_CANNON = { barrelFrom = 0.22, barrelTo = 0.7, tip = 0.73 }
-- The elbows, in the 'arm-left' and 'arm-right' groups (elbow minus shoulder).
local SCIENTIST_ELBOWS = {
	right = { 0.48 - 0.36, 0.3 - 0.46, 0.3 - 0.15 },
	left = { -0.46 + 0.36, 0.27 - 0.46, 0.44 - 0.15 },
}

local function scientistBodyRadius(y)
	if y <= PROFILE[1][1] then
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

local function scientistSurface(G, azimuth, y, lift)
	local off = azimuth - math.floor(azimuth / FACE + 0.5) * FACE
	local r = (scientistBodyRadius(y) * FLAT) / math.cos(off) + (lift or 0)
	return G.v3(math.sin(azimuth) * r, y, math.cos(azimuth) * r)
end

local function jowlSurface(G, x, y)
	local a, b, c, at = SCIENTIST_JOWL.x, SCIENTIST_JOWL.y, SCIENTIST_JOWL.z, SCIENTIST_JOWL.at
	local dx = x - at[1]
	local dy = y - at[2]
	local dz = c * math.sqrt(math.max(0, 1 - (dx / a) ^ 2 - (dy / b) ^ 2))
	return G.v3(x, y, at[3] + dz), G.v3(dx / (a * a), dy / (b * b), dz / (c * c)):normalize()
end

----------------------------------------------------------------------------
-- Geometry helpers.
----------------------------------------------------------------------------

-- A number from 0 to 1 that looks random but is always the same for the same `i`.
local function scatter(i)
	local x = math.sin(i * 12.9898) * 43758.5453
	return x - math.floor(x)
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

-- A flat panel filling the quad a-b (bottom edge), c-d (top edge).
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

-- A cone slice between two points, as a geometry.
local function taperGeo(G, from, to, radiusFrom, radiusTo, sides)
	local dir = G.v3():subVectors(to, from)
	local len = dir:length()
	dir:normalize()
	local geo = G.cylinder(radiusTo, radiusFrom, len, sides or 5)
	geo:rotateX(math.acos(math.clamp(dir.y, -1, 1))):rotateY(math.atan2(dir.x, dir.z))
	return geo:translate((from.x + to.x) / 2, (from.y + to.y) / 2, (from.z + to.z) / 2)
end

-- A faceted lump (hair, wool): an icosahedron in three.js, a ball here.
local function lump(G, x, y, z, radius, _seed)
	return G.icosahedron(radius):translate(x, y, z)
end

-- Corner `i` (around, from the left side toward the front) and `j` (from the top down) of the
-- ellipsoid's facets, `grow` bigger.
local function corner(G, shape, i, j, grow)
	local phi = (i / shape.across) * TURN
	local theta = (j / shape.down) * math.pi
	local at = shape.at or { 0, 0, 0 }
	return G.v3(
		at[1] - math.cos(phi) * math.sin(theta) * shape.x * grow,
		at[2] + math.cos(theta) * shape.y * grow,
		at[3] + math.sin(phi) * math.sin(theta) * shape.z * grow
	)
end

-- A patch of skin sewn over the ellipsoid: the facets from corner `i0` to `i1` around and `j0` to
-- `j1` down, a little bigger than the original (flat panels, one per facet).
local function skinPatch(G, shape, i0, i1, j0, j1, grow)
	grow = grow or 1.025
	local geos = {}
	for i = i0, i1 - 1 do
		for j = j0, j1 - 1 do
			-- Bottom edge is the lower row (j + 1), top edge the upper row (j).
			table.insert(
				geos,
				quadGeo(
					G,
					corner(G, shape, i, j + 1, grow),
					corner(G, shape, i + 1, j + 1, grow),
					corner(G, shape, i, j, grow),
					corner(G, shape, i + 1, j, grow),
					0.02
				)
			)
		end
	end
	return geos
end

-- Stitches across a seam that runs through `points` on the ellipsoid: two crooked ones per stretch.
local function stitches(G, shape, points, seed)
	local at = shape.at or { 0, 0, 0 }
	local out = {}
	for k = 1, #points - 1 do
		local from, to = points[k], points[k + 1]
		local along = G.v3():subVectors(to, from):normalize()
		for _, t in { 0.25, 0.75 } do
			local p = from:clone():lerp(to, t)
			local normal = G.v3((p.x - at[1]) / shape.x ^ 2, (p.y - at[2]) / shape.y ^ 2, (p.z - at[3]) / shape.z ^ 2):normalize()
			local across = cross(G, normal, along):normalize()
			local twist = (scatter(seed + (k - 1) * 2 + t) - 0.5) * 0.7
			table.insert(
				out,
				orient(G.box(0.11, 0.03, 0.03):rotateZ(twist), across, cross(G, normal, across), normal)
					:translate(p.x + normal.x * 0.01, p.y + normal.y * 0.01, p.z + normal.z * 0.01)
			)
		end
	end
	return out
end

-- A square patch sewn on the coat at `azimuth`, `y` (the skin of the 'torso' leans back by `slope`
-- there). Turned YXZ (-slope, azimuth, tilt): the Y turn on the returned wrapper.
local function coatPatch(G, azimuth, y, slope, tilt, cloth, thread)
	local wrap = G.group()
	wrap.position:copy(scientistSurface(G, azimuth, y, 0.012))
	wrap.rotation.y = azimuth
	local g = G.group()
	g.rotation:set(-slope, 0, tilt)
	wrap:add(g)
	local threads = {}
	for _, side in { -1, 1 } do
		for _, v in { -0.045, 0.05 } do
			table.insert(threads, G.box(0.06, 0.02, 0.035):rotateZ(side * 0.2):translate(side * 0.1, v, 0.004))
		end
	end
	for _, side in { -1, 1 } do
		for _, u in { -0.05, 0.045 } do
			table.insert(threads, G.box(0.02, 0.06, 0.035):rotateZ(side * 0.25):translate(u, side * 0.09, 0.004))
		end
	end
	g:add(G.part(G.box(0.2, 0.18, 0.025), cloth, { flat = true }), G.part(G.merge(table.unpack(threads)), thread))
	return wrap
end

local function concat(...)
	local out = {}
	for _, list in { ... } do
		for _, g in list do
			table.insert(out, g)
		end
	end
	return out
end

return {
	-- Toxic waste: black hazmat rubber with neon green danger trim, green lenses, and everything
	-- that glows (the cannon's rings and tip, the test tubes) glows lime.
	["scientist-toxic"] = {
		recolor = {
			[C.apron] = 0x26292e,
			[C.trim] = 0xaeea00,
			[C.sleeve] = 0x2c3036,
			[C.badge] = 0xc6ff01,
			[C.sign] = 0x1a1a1b,
			[C.glove] = 0x8bc34a,
			[C.cuff] = 0x5d8f2c,
			[C.leg] = 0x202327,
			[C.boot] = 0x6fa33a,
			[C.belt] = 0x4a4f57,
			[C.cork] = 0x2f3338,
			[C.rim] = 0x1c1f23,
			[C.strap] = 0x9be83d,
			[C.lens] = 0xb9f6ca,
			[C.nubTip] = 0xc6ff02,
			[C.vialPink] = 0xb2ff59,
			[C.vialLime] = 0x76ff03,
			[C.vialCyan] = 0x00e676,
			[C.vialOrange] = 0xaeea01,
			[C.vialViolet] = 0x64dd17,
			[C.gun] = 0x454b53,
			[C.gunDark] = 0x1d2024,
			[C.ring] = 0xb2ff5a,
			[C.tip] = 0xc6ff00,
			[C.cell] = 0xeeff41,
		},
	},

	-- The nutty professor: brown tweed jacket with leather elbow patches, shirt cuffs and a bow tie,
	-- a huge white mustache, wild white hair at the sides, and a monocle where the giant goggles were.
	["scientist-professor"] = {
		recolor = {
			[C.apron] = 0x8a6a45,
			[C.trim] = 0x6b4f33,
			[C.sleeve] = 0x866742,
			[C.cuff] = 0xf5f5f0,
			[C.glove] = 0x5fd3a7,
			[C.leg] = 0x5d4a37,
			[C.boot] = 0x3e2c1f,
			[C.belt] = 0x4e342f,
			[C.lens] = 0xfdfdfd,
			[C.gun] = 0xd2ab57,
			[C.gunDark] = 0x6d4c41,
		},
		hide = { "goggle-rim-left", "goggle-rim-right", "goggle-strap", "mouth", "badge", "apron-bow" },
		extras = function(rig, G, P)
			local WHITE = 0xf7f7f2
			local LEATHER = 0x5d4037
			local head = rig.node("head")

			-- Without the goggles, the eyes sit on the face (one still far bigger than the other).
			rig.node("eye-left").position.z = -0.01
			rig.node("eye-right").position.z = -0.01
			-- Monocle on the big eye, with its chain hanging down to the jacket.
			local right = SCIENTIST_GOGGLES.right
			local rimRadius = right.radius * 0.95
			local monocle = G.part(G.torus(rimRadius, 0.03, 6, 16), GOLD)
			monocle.position.z = 0.04
			rig.node("goggle-right"):add(monocle)
			local hang = G.v3(right.x + rimRadius * 0.76, right.y - rimRadius * 0.7, right.z - 0.02)
			local chain = G.part(
				G.tube({ hang, G.v3(hang.x + 0.02, -0.3, 0.34), G.v3(0.36, -0.46, 0.3), G.v3(0.2, -0.5, 0.32) }, 0.014),
				GOLD
			)
			head:add(chain)

			-- Handlebar mustache over the frown, wrapping around the jowls, tips curled up.
			local lipAt, lipNormal = jowlSurface(G, -0.02, -0.25)
			local mustacheGeos = { G.sphere(0.075) }
			for _, side in { -1, 1 } do
				table.insert(
					mustacheGeos,
					G.sphere(1):scale(0.2, 0.095, 0.09):rotateZ(-side * 0.3):rotateY(side * 0.5):translate(side * 0.17, -0.03, -0.04)
				)
				table.insert(mustacheGeos, G.cone(0.06, 0.17, 5):rotateZ(-side * 0.5):translate(side * 0.36, 0.0, -0.14))
			end
			local mustache = G.part(G.merge(table.unpack(mustacheGeos)), WHITE, { flat = true })
			mustache.position:copy(lipAt):addScaledVector(lipNormal, 0.03)
			mustache:setRotationFromUnitVectors(G.v3(0, 0, 1), lipNormal)
			head:add(mustache)

			-- Wild white hair at the sides and the back of the head (never on top).
			for _, side in { -1, 1 } do
				local hair = G.part(
					G.merge(
						lump(G, side * 0.04, 0.07, 0.1, 0.15, 1 + side),
						lump(G, side * 0.08, -0.08, 0.0, 0.16, 2 + side),
						lump(G, -side * 0.04, 0.1, -0.12, 0.15, 3 + side),
						lump(G, -side * 0.12, -0.06, -0.2, 0.16, 4 + side),
						lump(G, side * 0.1, 0.02, -0.1, 0.13, 5 + side)
					),
					WHITE,
					{ flat = true }
				)
				hair.position:set(side * 0.55, 0.02, -0.2)
				head:add(hair)
			end

			-- Shirt front and a bow tie under the chin.
			local torso = rig.node("torso")
			local rows = { 0.42, 0.5, 0.62, 0.67 }
			local edges = {}
			for k, y in rows do
				local half = if k == 1 then 0.03 else 0.28
				edges[k] = { scientistSurface(G, -half, y, 0.012), scientistSurface(G, half, y, 0.012) }
			end
			local shirtGeos = {}
			for k = 1, #rows - 1 do
				table.insert(shirtGeos, quadGeo(G, edges[k][1], edges[k][2], edges[k + 1][1], edges[k + 1][2], 0.02))
			end
			torso:add(G.part(G.merge(table.unpack(shirtGeos)), 0xf5f5f1, { flat = true }))
			local bowGeos = { G.box(0.07, 0.08, 0.07) }
			for _, side in { -1, 1 } do
				table.insert(bowGeos, G.cone(0.1, 0.17, 4):rotateZ(side * (math.pi / 2)):scale(1, 1, 0.5):translate(side * 0.11, 0, 0))
			end
			local bowTie = G.part(G.merge(table.unpack(bowGeos)), CARROT, { flat = true })
			bowTie.position:set(0, 0.57, scientistBodyRadius(0.57) * 0.95 + 0.05)
			bowTie.rotation:set(-0.5, 0, 0.12)
			torso:add(bowTie)

			-- Leather patches on the elbows.
			for _, which in { "left", "right" } do
				local side = if which == "left" then -1 else 1
				local e = SCIENTIST_ELBOWS[which]
				local patch = G.part(G.sphere(0.11):scale(0.4, 1, 1.1), LEATHER, { flat = true })
				patch.position:set(e[1] + side * 0.085, e[2] - 0.01, e[3] - 0.02)
				patch.rotation.y = side * -0.3
				rig.node("arm-" .. which):add(patch)
			end
		end,
	},

	-- Dr. Frankenhorta: he sewed himself together like a lab monster. Skin in patches of two tones
	-- with stitches along the seams, bolts in the neck, electrodes at the sides of the head, a torn
	-- dark coat with sewn patches, and the cannon became a lightning coil: a metal ball throwing sparks.
	["scientist-franken"] = {
		recolor = {
			[C.head] = 0xa3cf96,
			[C.brain] = 0xb9dba8,
			[C.lid] = 0x86b381,
			[C.nub] = 0x78909c,
			[C.nubTip] = 0xfff59d,
			[C.rim] = 0x6d4c41,
			[C.strap] = 0x3e2723,
			[C.lens] = 0xfff9c4,
			[C.apron] = 0x37323f,
			[C.trim] = 0x25212b,
			[C.sleeve] = 0x3b3643,
			[C.glove] = 0x58c79b,
			[C.cuff] = 0x25212c,
			[C.leg] = 0x2b2731,
			[C.boot] = 0x1b181f,
			[C.belt] = 0x6d4c42,
			[C.gun] = 0x8a959c,
			[C.gunDark] = 0x3c444a,
			[C.cell] = 0xfff176,
		},
		hide = { "apron-hem", "apron-bow", "badge", "cannon-barrel", "cannon-tip" },
		extras = function(rig, G, P)
			local PATCH = 0x58c79b
			local THREAD = 0x23302a
			local COAT = 0x37323f
			local COPPER = 0xc77b3b
			local SPARK = 0xfff59d
			local head = rig.node("head")
			local skull = SCIENTIST_SKULL
			local jowl = SCIENTIST_JOWL

			-- Patches of another tone: the left temple, the back of the head, the right cheek.
			head:add(G.part(
				G.merge(table.unpack(concat(
					skinPatch(G, skull, 0, 2, 1, 4),
					skinPatch(G, skull, 6, 9, 2, 5),
					skinPatch(G, jowl, 2, 4, 3, 5, 1.035)
				))),
				PATCH,
				{ flat = true }
			))
			local function seam(shape, corners, grow)
				local out = {}
				for _, c in corners do
					table.insert(out, corner(G, shape, c[1], c[2], grow or 1.03))
				end
				return out
			end
			head:add(G.part(
				G.merge(table.unpack(concat(
					-- The temple: down its front edge and along the top.
					stitches(G, skull, seam(skull, { { 2, 1 }, { 2, 2 }, { 2, 3 }, { 2, 4 } }), 1),
					stitches(G, skull, seam(skull, { { 0, 4 }, { 1, 4 }, { 2, 4 } }), 11),
					-- The back of the head: its two sides and the bottom.
					stitches(G, skull, seam(skull, { { 6, 2 }, { 6, 3 }, { 6, 4 }, { 6, 5 } }), 21),
					stitches(G, skull, seam(skull, { { 9, 2 }, { 9, 3 }, { 9, 4 }, { 9, 5 } }), 31),
					stitches(G, skull, seam(skull, { { 6, 2 }, { 7, 2 }, { 8, 2 }, { 9, 2 } }), 41),
					-- The cheek: its top and its inner edge.
					stitches(G, jowl, seam(jowl, { { 2, 3 }, { 2, 4 }, { 2, 5 } }, 1.04), 51),
					stitches(G, jowl, seam(jowl, { { 2, 3 }, { 3, 3 }, { 4, 3 } }, 1.04), 61)
				))),
				THREAD
			))

			-- Bolts through the neck, one at each side under the head.
			for _, side in { -1, 1 } do
				local bolt = G.part(
					G.merge(
						G.cylinder(0.055, 0.055, 0.26, 6):rotateZ(math.pi / 2),
						G.cylinder(0.1, 0.1, 0.07, 6):rotateZ(math.pi / 2):translate(side * 0.13, 0, 0)
					),
					STEEL,
					{ flat = true }
				)
				bolt.position:set(side * 0.45, -0.34, 0.0)
				bolt.rotation.z = side * -0.12
				head:add(bolt)
			end

			-- The coat is torn at the hem, and patched. (Each rag is a flat downward point in
			-- three.js; a flat strip here.)
			local torso = rig.node("torso")
			local rags = {}
			for k = 0, 19 do
				local azimuth = (k / 20) * TURN
				local length = 0.12 + scatter(k + 3) * 0.12
				local p = scientistSurface(G, azimuth, 0.07 - length / 2, -0.012)
				table.insert(rags, G.box(0.1, length, 0.03):rotateY(azimuth):translate(p.x, p.y, p.z))
			end
			torso:add(G.part(G.merge(table.unpack(rags)), COAT, { flat = true }))
			torso:add(
				coatPatch(G, -TURN / 10, 0.45, 0.42, 0.2, 0x6b5a7e, 0xd7ccc8),
				coatPatch(G, (TURN / 10) * 4, 0.4, 0.3, -0.15, 0x5a6b5e, 0xd7ccc9)
			)

			-- Lightning coil in place of the barrel: copper windings on a dark core...
			local weapon = rig.node("weapon")
			local barrelFrom, tip = SCIENTIST_CANNON.barrelFrom, SCIENTIST_CANNON.tip
			local coilEnd = tip - 0.1
			local coilMiddle = (barrelFrom + coilEnd) / 2
			local core = G.part(G.cylinder(0.06, 0.075, coilEnd - barrelFrom, 6):rotateX(math.pi / 2), 0x3c444b, { flat = true })
			core.position.z = coilMiddle
			local windingGeos = {}
			for k = 0, 3 do
				table.insert(windingGeos, G.torus(0.115 - k * 0.006, 0.04, 5, 8):translate(0, 0, barrelFrom + 0.07 + k * 0.1 - coilMiddle))
			end
			local windings = G.part(G.merge(table.unpack(windingGeos)), COPPER, { flat = true })
			windings.position.z = coilMiddle
			weapon:add(core, windings)
			-- ...and a metal ball at the end, with sparks dancing around it (they burst out when he fires).
			local ball = G.part(G.sphere(0.19), STEEL, { flat = true })
			ball.position.z = tip
			weapon:add(ball)
			local sparkGeos = {}
			for k = 0, 2 do
				local angle = (k / 3) * TURN + 0.4
				local out = G.v3(math.cos(angle), math.sin(angle), 0)
				local side = G.v3(-out.y, out.x, 0)
				local a = out:clone():multiplyScalar(0.17)
				local b = out:clone():multiplyScalar(0.27):addScaledVector(side, 0.07):add(G.v3(0, 0, 0.05))
				local c = out:clone():multiplyScalar(0.33):addScaledVector(side, -0.05):add(G.v3(0, 0, -0.03))
				local d = out:clone():multiplyScalar(0.43):addScaledVector(side, 0.04):add(G.v3(0, 0, 0.06))
				table.insert(sparkGeos, taperGeo(G, a, b, 0.03, 0.024, 4))
				table.insert(sparkGeos, taperGeo(G, b, c, 0.024, 0.018, 4))
				table.insert(sparkGeos, taperGeo(G, c, d, 0.018, 0.006, 4))
			end
			rig.node("muzzle-spin"):add(G.part(G.merge(table.unpack(sparkGeos)), SPARK))
		end,
	},
}
