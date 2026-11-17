--!nocheck
-- Port of packages/client/src/models/garlic-healer.ts
--
-- Alho Curandeiro: a fat, low head of garlic, the kind healer everybody wants around and nobody
-- wants too close. Cloves marked all around, a dry straw neck with a crooked stalk, paper skin
-- peeling off one side, one droopy eye and a gap-toothed grin. He carries a cloth satchel full of
-- garlic cloves, with a green cross, and holds one clove ready to throw. His super is his breath:
-- a green cloud all around him ('aura', shown while `spinning`).
--
-- Named parts (skins hang on them): body, torso, bulb, grooves, neck, stem, peel, peel-flap, face,
-- eye-left, eye-right, brow-left, brow-right, cheek-left, cheek-right, mouth, strap, bag-mount, bag
-- (it swings), bag-flap, bag-patch, bag-cross, bag-cloves, arm-left, arm-right, clove, leg-left,
-- leg-right, aura.
--
-- Scene3 approximations: the faceted bulb is a stack of round cone slices (the cloves read through
-- the darker grooves drawn on it); `garlicRadiusAt` never goes inside that stack, so whatever sits
-- on the skin (face, strap, clothes of the skins) stays visible.
return function(G, P)
	local PALETTE = G.PALETTE

	-- Each logical part has its own hex, so a skin can repaint one without touching the others.
	local BULB = PALETTE.cream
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
	local TOOTH = 0xfffdf5
	local BAG = 0x9c7446
	local BAG_FLAP = 0x7a5530
	local STRAP = 0x6b4a2b
	local PATCH = 0xf7ecd0
	local CROSS = PALETTE.leaf500
	local CLOVE = 0xf5f0e1
	local CLOVE_TIP = 0xd7ccc8
	local CLOVE_STREAK = 0xb9a4df
	local BREATH = 0xd4e157
	local BREATH_LIGHT = 0xe6ee9c
	local BREATH_PUFF = 0xdce775

	-- Where the satchel hangs: azimuth around the bulb (the left hip, toward the front).
	local GARLIC_BAG_AZIMUTH = -0.84
	-- Radius of the breath aura, the same as the super's radius in the sim (kits.ts).
	local BREATH_RADIUS = 3.2

	-- The bulb, bottom to top: {height, radius} in the 'torso' group (feet at 0). Fat and low, thin at the neck.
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
	local TURN = math.pi * 2
	-- Azimuths of the grooves between the six cloves (0 = front, positive = toward +X).
	local GROOVES = {}
	for i, degrees in { 40, 95, 150, 210, 265, 320 } do
		GROOVES[i] = (degrees * math.pi) / 180
	end
	local UP = G.v3(0, 1, 0)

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

	-- The faceted bulb is drawn as a stack of round slices: one per step of the profile, two where
	-- the radius changes a lot. {bottom, top, radius} each.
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
	-- Radius of the drawn stack at height `y`.
	local function bulbRadius(y)
		for _, s in STACK do
			if y <= s[2] then
				return s[3]
			end
		end
		return STACK[#STACK][3]
	end

	-- How far across its clove an azimuth is: 0 and 1 at the grooves, 0.5 in the middle.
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

	-- Radius of the bulb at height `y`, `azimuth` radians around it: the cloves bulge and the grooves
	-- sink; the bulb is a little lopsided. (Never inside the round stack that is drawn.)
	local function garlicRadiusAt(y, azimuth)
		azimuth = azimuth or 0
		local bulge = math.sin(math.pi * acrossClove(azimuth)) ^ 0.55
		local lopsided = 1 + 0.04 * math.sin(azimuth + 2.1) + 0.025 * math.sin(2 * azimuth + 0.5)
		local r = profileRadius(y) * (1 - depthAt(y) * (1 - bulge)) * lopsided
		return math.max(r, bulbRadius(y))
	end

	-- Point on the skin of the bulb (in the 'torso' group), `lift` away from it.
	local function garlicSurface(azimuth, y, lift)
		local r = garlicRadiusAt(y, azimuth) + (lift or 0)
		return G.v3(math.sin(azimuth) * r, y, math.cos(azimuth) * r)
	end

	-- Azimuth of the point of the skin that is `x` to the side of the middle, at height `y` (front half).
	local function azimuthAt(x, y)
		local azimuth = 0
		for _ = 1, 4 do
			azimuth = math.asin(math.clamp(x / garlicRadiusAt(y, azimuth), -1, 1))
		end
		return azimuth
	end

	-- Height of the satchel strap where it passes at `azimuth`.
	local function garlicStrapHeight(azimuth)
		return 0.9 + 0.36 * math.cos(azimuth - 2.36)
	end

	-- Three's rotation.set(x, y, z, 'YXZ'): Scene3 nodes turn in XYZ order, so the Y turn goes on a
	-- wrapper group (returned; position it instead of the node).
	local function yxz(node, x, y, z)
		local wrap = G.group()
		wrap.rotation.y = y
		node.rotation:set(x, 0, z)
		wrap:add(node)
		return wrap
	end

	-- Faceted cone slice between two points (the dry stalk).
	local function taper(from, to, radiusFrom, radiusTo, color)
		local dir = G.v3():subVectors(to, from)
		local m = G.part(G.cylinder(radiusTo, radiusFrom, dir:length(), 6), color, { flat = true })
		m.position:copy(from):addScaledVector(dir, 0.5)
		m:setRotationFromUnitVectors(UP, dir:normalize())
		return m
	end

	-- A garlic clove standing up, like the ones he throws.
	local function clove(size, streak)
		local g = G.group()
		local flesh = G.part(G.sphere(0.2 * size), CLOVE, { flat = true })
		flesh.scale:set(0.8, 1.25, 0.65)
		local tip = G.part(G.cone(0.07 * size, 0.16 * size, 5), CLOVE_TIP)
		tip.position.y = 0.27 * size
		g:add(flesh, tip)
		if streak ~= false then
			local line = G.part(G.box(0.03 * size, 0.3 * size, 0.14 * size), CLOVE_STREAK)
			line.position.x = 0.1 * size
			g:add(line)
		end
		return g
	end

	-- Thin arm ending in a gardening glove; the cuff points back along the arm.
	local function arm(hand)
		local g = G.group()
		g:add(P.limb(G.v3(0, 0, 0), hand, 0.045, ARM))
		local glove = G.part(G.dodecahedron(0.14), GLOVE, { flat = true })
		glove.position:copy(hand)
		local back = hand:clone():normalize():multiplyScalar(-1)
		local cuff = G.part(G.cylinder(0.085, 0.105, 0.09, 7), CUFF, { flat = true })
		cuff.position:copy(hand):addScaledVector(back, 0.14)
		cuff:setRotationFromUnitVectors(UP, back:clone():multiplyScalar(-1))
		g:add(glove, cuff)
		return g
	end

	-- A strip of paper skin, thin and pointed, hinged at its base (y = 0) and standing along +Y.
	local function paper(width, length, color)
		return G.part(G.sphere(1):translate(0, 0.85, 0):scale(width / 2, length / 1.85, 0.022), color, { flat = true })
	end

	-- Points of a line on the skin at `azimuth`, from `bottom` to `top`, `lift` above it.
	local function seam(azimuth, heights, lift)
		local points = {}
		for _, y in heights do
			table.insert(points, garlicSurface(azimuth, y, lift))
		end
		return points
	end

	local root = G.group("garlic-healer")

	local body = G.group("body")
	root:add(body)

	-- Short legs in little boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.leg(0.4, 0.07, LEG, BOOT, 1.1)
		l.name = if side < 0 then "leg-left" else "leg-right"
		l.position:set(side * 0.25, 0.4, 0.02)
		body:add(l)
		table.insert(legs, l)
	end

	-- The head of garlic, leaning a little (broken on purpose).
	local LEAN = 0.05
	local torso = G.group("torso")
	torso.rotation.z = LEAN
	body:add(torso)
	local bulbGeos = {}
	for _, s in STACK do
		table.insert(bulbGeos, G.cylinder(s[3], s[3], s[2] - s[1], 12):translate(0, (s[1] + s[2]) / 2, 0))
	end
	local bulb = G.part(G.merge(table.unpack(bulbGeos)), BULB, { flat = true })
	bulb.name = "bulb"
	torso:add(bulb)
	-- The grooves between the cloves, drawn a shade darker so the cloves read from far away.
	local grooveGeos = {}
	for _, groove in GROOVES do
		table.insert(grooveGeos, G.tube(seam(groove, { 0.42, 0.7, 1.0, 1.3, 1.55 }, 0.006), 0.03))
	end
	local grooves = G.part(G.merge(table.unpack(grooveGeos)), GROOVE)
	grooves.name = "grooves"
	torso:add(grooves)

	-- Dry straw neck, cut short, and the crooked stalk that wobbles.
	local neck = G.part(G.cylinder(0.19, 0.27, 0.24, 7), NECK, { flat = true })
	neck.name = "neck"
	neck.position:set(0, 1.67, 0)
	neck.rotation.z = -0.07
	torso:add(neck)
	local stem = G.group("stem")
	stem.position:set(0.01, 1.77, 0)
	torso:add(stem)
	local stemBend = G.v3(0.04, 0.09, 0.01)
	stem:add(taper(G.v3(0, -0.03, 0), stemBend, 0.12, 0.085, TUFT))
	stem:add(taper(stemBend, G.v3(0.2, 0.13, 0.05), 0.08, 0.055, TUFT))
	stem:add(taper(G.v3(-0.05, -0.02, 0.03), G.v3(-0.15, 0.1, 0.07), 0.035, 0.012, NECK))

	-- Paper skin: a lilac patch still stuck to one clove at the back, and two strips of it peeling off.
	local peel = G.group("peel")
	torso:add(peel)
	local PEEL_AT = (GROOVES[4] + GROOVES[5]) / 2 - TURN
	do
		-- The patch (a sheet over the clove in three.js): flat panels between points of the skin.
		local from, to = GROOVES[4] - TURN, GROOVES[5] - TURN
		local ys = { 0.48, 0.74, 0.94, 1.0 }
		local azimuths = { from, (from + to) / 2, to }
		local geos = {}
		for i = 1, #ys - 1 do
			for j = 1, #azimuths - 1 do
				local a = garlicSurface(azimuths[j], ys[i], 0.012)
				local b = garlicSurface(azimuths[j + 1], ys[i], 0.012)
				local c = garlicSurface(azimuths[j], ys[i + 1], 0.012)
				local d = garlicSurface(azimuths[j + 1], ys[i + 1], 0.012)
				local mid = G.v3((a.x + b.x + c.x + d.x) / 4, (a.y + b.y + c.y + d.y) / 4, (a.z + b.z + c.z + d.z) / 4)
				local w = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2) * 1.1
				local h = math.sqrt((c.x - a.x) ^ 2 + (c.y - a.y) ^ 2 + (c.z - a.z) ^ 2) * 1.05
				local tilt = math.atan2(math.sqrt(c.x * c.x + c.z * c.z) - math.sqrt(a.x * a.x + a.z * a.z), c.y - a.y)
				local azimuth = (azimuths[j] + azimuths[j + 1]) / 2
				table.insert(geos, G.box(w, h, 0.02):rotateX(tilt):rotateY(azimuth):translate(mid.x, mid.y, mid.z))
			end
		end
		peel:add(G.part(G.merge(table.unpack(geos)), PEEL, { flat = true }))
	end
	local flapBase = G.group("peel-flap")
	flapBase.position:copy(garlicSurface(PEEL_AT, 0.98, 0.01))
	flapBase.rotation.y = PEEL_AT
	peel:add(flapBase)
	local flap = G.group()
	flap:add(paper(0.36, 0.4, PEEL))
	local flapTip = G.group()
	flapTip.position.y = 0.36
	flapTip:add(paper(0.26, 0.34, PEEL_DARK))
	flap:add(flapTip)
	flapBase:add(flap)
	local smallBase = G.group()
	smallBase.position:copy(garlicSurface(PEEL_AT + 0.75, 1.2, 0.005))
	smallBase.rotation.y = PEEL_AT + 0.75
	peel:add(smallBase)
	local smallFlap = G.group()
	smallFlap:add(paper(0.2, 0.34, PEEL_DARK))
	smallBase:add(smallFlap)

	-- Face on the front clove: big gentle eyes (one droopy), bushy brows, rosy cheeks, a gap-toothed grin.
	local face = G.group("face")
	torso:add(face)
	local function onFace(x, y, lift)
		local azimuth = azimuthAt(x, y)
		return garlicSurface(azimuth, y, lift), azimuth
	end
	local eyes = {}
	for _, e in { { "eye-left", -0.21, 1.1, 0.15 }, { "eye-right", 0.23, 1.14, 0.18 } } do
		local name, x, y, size = e[1], e[2], e[3], e[4]
		local white = P.eye(size, { pupilScale = 0.52 })
		white.name = name
		local at, azimuth = onFace(x, y, -0.04)
		local wrap = yxz(white, -0.28, azimuth * 0.7, 0)
		wrap.position:copy(at)
		local glint = G.part(G.sphere(size * 0.16), 0xffffff)
		glint.position:set(size * 0.2, size * 0.2, size * 1.2)
		white:add(glint)
		face:add(wrap)
		table.insert(eyes, white)
	end
	-- The left eyelid hangs half shut (a spherical cap in three.js: a flattened ball over the top of the eye).
	do
		local r = 0.15 * 1.1
		local theta = math.pi * 0.45
		local lid = G.part(G.sphere(1):scale(r * math.sin(theta), r * (1 - math.cos(theta)), r * math.sin(theta)):translate(0, r * math.cos(theta), 0), LID)
		lid.rotation:set(0.55, 0, 0.3)
		eyes[1]:add(lid)
	end
	local browWraps = {}
	for _, e in { { "brow-left", -0.22, 1.31, 0.3, 0.2 }, { "brow-right", 0.24, 1.38, 0.34, -0.12 } } do
		local name, x, y, width, tilt = e[1], e[2], e[3], e[4], e[5]
		local b = G.part(G.box(width, 0.085, 0.08), BROW, { flat = true })
		b.name = name
		local at, azimuth = onFace(x, y, 0.03)
		local wrap = yxz(b, -0.5, azimuth * 0.8, tilt)
		wrap.position:copy(at)
		face:add(wrap)
		table.insert(browWraps, wrap)
	end
	local cheeks = {}
	for _, side in { -1, 1 } do
		local cheek = G.part(G.sphere(0.11), CHEEK, { flat = true })
		cheek.name = if side < 0 then "cheek-left" else "cheek-right"
		local at, azimuth = onFace(side * 0.38, 0.93, 0)
		cheek.position:copy(at)
		cheek.rotation.y = azimuth
		cheek.scale:set(1.1, 0.8, 0.35)
		face:add(cheek)
		table.insert(cheeks, cheek)
	end
	-- The grin is a "D" lying down: flat on top, round below. It opens wide when he breathes out.
	local mouth = G.group("mouth")
	local MOUTH_Y = 0.97
	mouth.position:set(0.01, MOUTH_Y, garlicRadiusAt(MOUTH_Y - 0.08) - 0.035)
	mouth.rotation.z = 0.06
	face:add(mouth)
	local MOUTH_R = 0.23
	-- Lower half of a ball with a flat lid in three.js: a ball squashed into the lower half here.
	local cavity = G.part(G.sphere(1):scale(MOUTH_R, MOUTH_R / 2, MOUTH_R):translate(0, -MOUTH_R / 2, 0), MOUTH)
	cavity.scale:set(1, 0.85, 0.32)
	mouth:add(cavity)
	-- Two big front teeth with a gap, and a lonely one below.
	local topTeeth = {}
	for i, x in { -0.075, 0.075 } do
		local second = i == 2
		local tooth = G.part(G.box(0.105, if second then 0.085 else 0.07, 0.05), TOOTH, { flat = true })
		tooth.position:set(x, -(if second then 0.0425 else 0.035), 0.055)
		mouth:add(tooth)
		table.insert(topTeeth, tooth)
	end
	local lowTooth = G.part(G.box(0.075, 0.06, 0.045), TOOTH, { flat = true })
	mouth:add(lowTooth)

	-- Satchel strap: over the right shoulder, under the chin, down to the left hip.
	do
		local points = {}
		local N = 16
		for i = 0, N do
			local azimuth = (i / N) * math.pi * 2
			table.insert(points, garlicSurface(azimuth, garlicStrapHeight(azimuth), 0.02))
		end
		local strap = G.part(G.tube(points, 0.032), STRAP)
		strap.name = "strap"
		torso:add(strap)
	end

	-- Cloth satchel on the left hip, overflowing with cloves; a green cross on a patch.
	local bagMount = G.group("bag-mount")
	bagMount.position:copy(garlicSurface(GARLIC_BAG_AZIMUTH, garlicStrapHeight(GARLIC_BAG_AZIMUTH) + 0.14, 0.1))
	bagMount.rotation.y = GARLIC_BAG_AZIMUTH
	torso:add(bagMount)
	-- The satchel hangs from its top edge (its origin) and swings from there.
	local bagSwing = G.group("bag")
	bagMount:add(bagSwing)
	local sack = G.part(G.box(0.46, 0.38, 0.26), BAG, { flat = true })
	sack.position.y = -0.19
	local bagFlap = G.part(G.box(0.5, 0.13, 0.05), BAG_FLAP, { flat = true })
	bagFlap.name = "bag-flap"
	bagFlap.position:set(0, -0.05, 0.13)
	local patch = G.part(G.cylinder(0.115, 0.115, 0.03, 8), PATCH, { flat = true })
	patch.name = "bag-patch"
	patch.rotation.x = math.pi / 2
	patch.position:set(0, -0.24, 0.135)
	local cross = G.part(G.merge(G.box(0.16, 0.055, 0.03), G.box(0.055, 0.16, 0.03)), CROSS)
	cross.name = "bag-cross"
	cross.position:set(0, -0.24, 0.155)
	bagSwing:add(sack, bagFlap, patch, cross)
	local bagCloves = G.group("bag-cloves")
	bagSwing:add(bagCloves)
	for _, c in { { -0.13, 0.04, 0.02, 0.35 }, { 0.02, 0.08, -0.02, -0.1 }, { 0.15, 0.03, 0.03, -0.4 } } do
		local cl = clove(0.8, false)
		cl.position:set(c[1], c[2], c[3])
		cl.rotation.z = c[4]
		bagCloves:add(cl)
	end

	-- Right arm: a clove held up, ready to throw. The whole arm pivots at the shoulder.
	local shoulderY = 1.02
	local armRight = G.group("arm-right")
	armRight.position:copy(garlicSurface(GROOVES[2], shoulderY, -0.03))
	torso:add(armRight)
	local handRight = G.v3(0.27, 0.2, 0.16)
	armRight:add(arm(handRight))
	local held = clove(0.95)
	held.name = "clove"
	held.position:set(handRight.x + 0.03, handRight.y + 0.2, handRight.z + 0.02)
	held.rotation:set(0.2, 0, -0.35)
	armRight:add(held)

	-- Left arm: hanging open, friendly.
	local armLeft = G.group("arm-left")
	armLeft.position:copy(garlicSurface(GROOVES[5] - TURN, shoulderY, -0.03))
	torso:add(armLeft)
	armLeft:add(arm(G.v3(-0.3, -0.04, 0.14)))

	-- Garlic breath (the super): a low green cloud on the ground, as wide as the super reaches, and
	-- puffs drifting out of him. See-through (the model's own materials in three.js). Hidden, and
	-- shrunk to nothing, until he breathes out.
	local aura = G.group("aura")
	aura.visible = false
	aura.scale:setScalar(0.001)
	root:add(aura)
	local fog = G.part(G.circle(BREATH_RADIUS):rotateX(-math.pi / 2), BREATH, { transparency = 1 - 0.26, castShadow = false })
	fog.position.y = 0.07
	local rim = G.part(G.ring(BREATH_RADIUS - 0.16, BREATH_RADIUS, 40):rotateX(-math.pi / 2), BREATH_LIGHT, { transparency = 1 - 0.55, castShadow = false })
	rim.position.y = 0.09
	aura:add(fog, rim)
	local puffs = {}
	for _ = 1, 9 do
		local puff = G.part(G.icosahedron(1), BREATH_PUFF, { transparency = 1 - 0.42, castShadow = false })
		aura:add(puff)
		table.insert(puffs, puff)
	end

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge, spinning = state.time, state.moving, state.attackAge, state.spinning

			-- Fat waddle when moving; breathing when standing.
			local freq = if moving then 9 else 2.2
			local phase = math.sin(time * freq)
			body.position.y = if moving then math.abs(phase) * 0.08 else 0
			local stretch = if spinning
				then 1.04 + math.sin(time * 14) * 0.03
				elseif moving then 1 + (math.abs(phase) - 0.5) * 0.1
				else 1 + phase * 0.028
			local squeeze = 1 / math.sqrt(stretch)
			torso.scale:set(squeeze, stretch, squeeze)
			torso.rotation.z = LEAN + (if moving then phase * 0.13 else math.sin(time * 1.1) * 0.015)
			legs[1].rotation.x = if moving then phase * 0.7 else 0
			legs[2].rotation.x = if moving then -phase * 0.7 else 0

			-- Secondary parts lag behind: the stalk, the peeling paper, the satchel.
			stem.rotation.z = math.sin(time * freq - 1) * (if moving then 0.4 else 0.1)
			stem.rotation.x = math.sin(time * freq * 0.5) * (if moving then 0.25 else 0.05)
			local flutter = if spinning
				then math.sin(time * 17) * 0.3
				else math.sin(time * freq - 1.3) * (if moving then 0.32 else 0.05)
			flap.rotation.x = 1.0 + flutter
			flapTip.rotation.x = 0.9 + flutter * 1.4
			smallFlap.rotation.x = 0.75 - flutter * 0.8
			bagSwing.rotation.z = math.sin(time * freq - 0.9) * (if moving then 0.22 else 0.04)
			bagSwing.rotation.x = if moving then -math.abs(math.cos(time * freq)) * 0.18 else 0
			armLeft.rotation.z = if spinning then -0.5 else math.sin(time * freq + 0.6) * (if moving then 0.3 else 0.06)
			armLeft.rotation.x = if moving then -phase * 0.35 else 0

			-- Overhand throw: the arm starts up and back, and whips forward and down. The clove leaves
			-- the hand, and he pulls another one a moment later.
			local throwing = attackAge < 0.25
			if spinning then
				armRight.rotation:set(0, 0, 0.5)
			elseif throwing then
				local u = attackAge / 0.25
				armRight.rotation:set(-0.9 + u * 2.1, 0, 1.0 - u * 0.9)
			else
				armRight.rotation:set(
					if moving then phase * 0.2 else 0,
					0,
					math.sin(time * freq + 2) * (if moving then 0.12 else 0.05)
				)
			end
			held.visible = attackAge >= 0.4
			held.scale:setScalar(math.min(1, math.max(0.01, (attackAge - 0.4) / 0.12)))
			torso.rotation.x = if spinning
				then -0.14
				elseif throwing then math.sin((attackAge / 0.25) * math.pi) * 0.16
				else 0

			-- Breath: mouth wide open, eyes squeezed shut with the effort, cheeks puffed.
			local open = if spinning then 1.55 + math.sin(time * 14) * 0.12 else 0.85
			cavity.scale:set(if spinning then 0.9 else 1, open, 0.32)
			lowTooth.position:set(0.1, -MOUTH_R * open * 0.78, 0.045)
			topTeeth[1].position.z = 0.055
			topTeeth[2].position.z = 0.055
			eyes[1].scale.y = if spinning then 0.45 else 1
			eyes[2].scale.y = if spinning then 0.5 else 1
			-- The brows turn on wrappers (YXZ order), so the wrappers carry their positions.
			browWraps[1].position.y = 1.31 - (if spinning then 0.07 else 0)
			browWraps[2].position.y = 1.38 - (if spinning then 0.08 else 0)
			local puffed = if spinning then 1.5 + math.sin(time * 14) * 0.15 else 1
			cheeks[1].scale:set(1.1 * puffed, 0.8 * puffed, 0.35 * puffed)
			cheeks[2].scale:set(1.1 * puffed, 0.8 * puffed, 0.35 * puffed)

			aura.visible = spinning
			aura.scale:setScalar(if spinning then 1 else 0.001)
			if spinning then
				local pulse = 1 + math.sin(time * 6) * 0.025
				fog.scale:set(pulse, 1, pulse)
				rim.rotation.y = time * 0.6
				fog:setTransparency(1 - (0.24 + math.sin(time * 6) * 0.05))
				-- Each puff drifts from him to the edge of the cloud, swelling and then thinning out.
				for n, puff in puffs do
					local i = n - 1
					local u = (time * 0.45 + i / #puffs) % 1
					local angle = i * 2.4 + time * 0.9
					local reach = 0.7 + u * (BREATH_RADIUS - 1.0)
					local size = (0.22 + math.sin(u * math.pi) * 0.42) * (1 + math.sin(time * 7 + i) * 0.08)
					puff.position:set(
						math.sin(angle) * reach,
						0.3 + math.sin(u * math.pi) * 0.45 + size * 0.3,
						math.cos(angle) * reach
					)
					puff.scale:set(size, size * 0.8, size)
					puff.rotation.y = time * 1.3 + i
				end
			end
		end,
	}
end
