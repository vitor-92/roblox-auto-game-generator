--!nocheck
-- Port of packages/client/src/models/et-scientist.ts
--
-- ET Cientista: the short, fat, grumpy scientist who wants everybody smaller than him. Same species
-- as the other two ETs, but the lowest and widest of the three: a huge head flattened sideways with
-- a two-lobed brain bump on top (no antennae, just a stub at each side), enormous round goggles
-- with the right lens much bigger than the left (and the eye behind it magnified), a frown with an
-- underbite tooth, and a mustard rubber apron (chemical protection) with thick gloves and a belt of
-- test tubes. He hugs a retro shrink cannon far too big for him: a fat body, three rings that get
-- smaller along the barrel, and a pink tip.
--
-- Named parts (skins hang on them): body, leg-left, leg-right, torso, apron, apron-hem, collar,
-- apron-bow, badge, belt, vials, hold (both arms and the cannon: it kicks as one), arm-left,
-- arm-right, weapon, cannon-body, cannon-barrel (barrel and rings), muzzle (flares when he fires),
-- cannon-tip, muzzle-spin (an empty group that spins around the cannon's axis), head, skull, brain,
-- nub-left, nub-right, goggle-left, goggle-right, goggle-rim-left, goggle-rim-right, goggle-strap,
-- eye-left, eye-right, mouth.
--
-- Scene3 approximations: the ten-sided apron is a stack of round slices at the distance of its
-- flat sides; the rings flash by repainting (node:setColor) toward white.
return function(G, P)
	local PALETTE = G.PALETTE

	-- Each logical part has its own hex, so a skin can repaint one without touching the others.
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
		badge = PALETTE.cream,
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
		vialOrange = PALETTE.carrot500,
		vialViolet = 0xb388ff,
		gun = 0xcfd8dc,
		gunDark = 0x607d8b,
		ring = PALETTE.alienMint,
		tip = 0xec407a,
		cell = 0xf8bbd0,
	}

	-- Height of the hips (the legs pivot there) and of the 'torso' group (the hem of the apron).
	local HIP = 0.3
	local BASE = 0.22

	-- The rubber apron, a fat bell: {height, radius} in the 'torso' group, hem to neck.
	local PROFILE = {
		{ 0, 0.5 },
		{ 0.12, 0.54 },
		{ 0.32, 0.52 },
		{ 0.5, 0.44 },
		{ 0.62, 0.33 },
		{ 0.69, 0.2 },
	}
	local SIDES = 10
	local FACE = (math.pi * 2) / SIDES
	local FLAT = math.cos(FACE / 2)

	-- Radius of the apron at height `y` of the 'torso' group (at its corners).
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

	-- Point on the apron (in the 'torso' group) at height `y`, `azimuth` radians around it (0 = front,
	-- positive = toward +X), `lift` away from it. The apron has ten flat sides, one of them in front.
	local function scientistSurface(azimuth, y, lift)
		local off = azimuth - math.floor(azimuth / FACE + 0.5) * FACE
		local r = (scientistBodyRadius(y) * FLAT) / math.cos(off) + (lift or 0)
		return G.v3(math.sin(azimuth) * r, y, math.cos(azimuth) * r)
	end

	-- The skull and the jowls, in the 'head' group (radii).
	local SCIENTIST_SKULL = { x = 0.62, y = 0.38, z = 0.47 }
	local SCIENTIST_JOWL = { x = 0.44, y = 0.27, z = 0.38, at = { 0, -0.2, 0.05 } }
	local HEAD_Y = 0.99
	-- Chin up: the goggles face the game camera.
	local HEAD_BACK = -0.16
	local HEAD_TILT = 0.05

	-- The goggles, in the 'head' group. The right one is much bigger.
	local SCIENTIST_GOGGLES = {
		right = { x = 0.27, y = 0.07, z = 0.414, radius = 0.25, turn = 0.32, back = -0.14, front = 0.1 },
		left = { x = -0.29, y = 0.03, z = 0.414, radius = 0.165, turn = -0.32, back = -0.12, front = 0.09 },
	}

	-- The pivot of the arms and the cannon (the 'hold' group), in the 'torso' group.
	local HOLD = G.v3(0, 0.46, 0.15)
	-- Middle of the cannon's body, in the 'torso' group.
	local CANNON_AT = G.v3(0.08, 0.3, 0.66)
	-- The cannon, in the 'weapon' group (it points to +Z).
	local SCIENTIST_CANNON = {
		barrelFrom = 0.22,
		barrelTo = 0.7,
		rings = { { 0.35, 0.22 }, { 0.48, 0.165 }, { 0.6, 0.115 } },
		tip = 0.73,
	}
	-- The arms, in the 'torso' group: shoulder, elbow and hand.
	local ARMS = {
		right = { shoulder = G.v3(0.36, 0.46, 0.15), elbow = G.v3(0.48, 0.3, 0.3), hand = G.v3(0.34, 0.2, 0.56) },
		left = { shoulder = G.v3(-0.36, 0.46, 0.15), elbow = G.v3(-0.46, 0.27, 0.44), hand = G.v3(-0.15, 0.16, 0.86) },
	}

	-- Point on the front of the jowls (in the 'head' group) at `x`, `y`, and which way the skin faces there.
	local function jowlSurface(x, y)
		local a, b, c, at = SCIENTIST_JOWL.x, SCIENTIST_JOWL.y, SCIENTIST_JOWL.z, SCIENTIST_JOWL.at
		local dx = x - at[1]
		local dy = y - at[2]
		local dz = c * math.sqrt(math.max(0, 1 - (dx / a) ^ 2 - (dy / b) ^ 2))
		return G.v3(x, y, at[3] + dz), G.v3(dx / (a * a), dy / (b * b), dz / (c * c)):normalize()
	end

	local UP = G.v3(0, 1, 0)
	local FLASH = 0xffffff

	-- A cone slice between two points, as a geometry.
	local function taperGeo(from, to, radiusFrom, radiusTo, sides)
		local dir = G.v3():subVectors(to, from)
		local len = dir:length()
		dir:normalize()
		local geo = G.cylinder(radiusTo, radiusFrom, len, sides or 6)
		geo:rotateX(math.acos(math.clamp(dir.y, -1, 1))):rotateY(math.atan2(dir.x, dir.z))
		return geo:translate((from.x + to.x) / 2, (from.y + to.y) / 2, (from.z + to.z) / 2)
	end

	-- Top cap of a sphere (SphereGeometry with thetaLength < PI/2): a flattened ball over the cap.
	local function capGeo(r, thetaLength)
		if thetaLength >= math.pi / 2 then
			return G.sphere(r)
		end
		local s, c = math.sin(thetaLength), math.cos(thetaLength)
		return G.sphere(1):scale(r * s, r * (1 - c), r * s):translate(0, r * c, 0)
	end

	-- Hex color `a` moved `t` of the way to `b`.
	local function lerpHex(a, b, t)
		local function channel(shift)
			local ca = bit32.band(bit32.rshift(a, shift), 255)
			local cb = bit32.band(bit32.rshift(b, shift), 255)
			return math.clamp(math.floor(ca + (cb - ca) * t + 0.5), 0, 255)
		end
		return channel(16) * 65536 + channel(8) * 256 + channel(0)
	end

	local root = G.group("et-scientist")

	local body = G.group("body")
	root:add(body)

	-- Tiny legs in rubber boots, poking out from under the apron.
	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.leg(HIP, 0.07, C.leg, C.boot, 1.25)
		l.name = if side < 0 then "leg-left" else "leg-right"
		l.position:set(side * 0.24, HIP, 0.2)
		body:add(l)
		table.insert(legs, l)
	end

	local torso = G.group("torso")
	torso.position.y = BASE
	body:add(torso)

	-- The apron: a fat rubber bell with a darker hem and a rolled collar.
	local apronGeos = {}
	for i = 1, #PROFILE - 1 do
		local y0, r0 = PROFILE[i][1], PROFILE[i][2]
		local y1, r1 = PROFILE[i + 1][1], PROFILE[i + 1][2]
		local n = if math.abs(r1 - r0) > 0.1 then 2 else 1
		for k = 0, n - 1 do
			local a, b = y0 + (y1 - y0) * k / n, y0 + (y1 - y0) * (k + 1) / n
			local r = scientistBodyRadius((a + b) / 2) * FLAT
			table.insert(apronGeos, G.cylinder(r, r, b - a, SIDES):translate(0, (a + b) / 2, 0))
		end
	end
	local apron = G.part(G.merge(table.unpack(apronGeos)), C.apron, { flat = true })
	apron.name = "apron"
	torso:add(apron)
	local hem = G.part(
		G.cylinder((scientistBodyRadius(0.1) + 0.014) * FLAT, (scientistBodyRadius(0) + 0.014) * FLAT, 0.1, SIDES),
		C.trim,
		{ flat = true }
	)
	hem.name = "apron-hem"
	hem.position.y = 0.05
	torso:add(hem)
	local collar = G.part(G.torus(0.25, 0.075, 6, 10):rotateX(math.pi / 2), C.trim, { flat = true })
	collar.name = "collar"
	collar.position.y = 0.655
	torso:add(collar)
	-- It ties at the back of the neck with a bow.
	local bowGeos = {}
	for _, side in { -1, 1 } do
		table.insert(bowGeos, G.sphere(0.1):scale(1.1, 0.7, 0.45):rotateZ(side * 0.35):translate(side * 0.11, 0.02, 0))
	end
	for _, side in { -1, 1 } do
		table.insert(bowGeos, G.box(0.05, 0.16, 0.03):rotateZ(side * 0.3):translate(side * 0.06, -0.1, 0))
	end
	local bow = G.part(G.merge(table.unpack(bowGeos)), C.trim, { flat = true })
	bow.name = "apron-bow"
	bow.position:set(0, 0.56, -scientistBodyRadius(0.56) - 0.03)
	bow.rotation.x = 0.5
	torso:add(bow)
	-- Danger badge on the chest (he is the danger). Turned YXZ: the Y turn on a wrapper.
	local badge = G.group("badge")
	badge.rotation:set(-0.42, 0, 0.15)
	local badgeWrap = G.group()
	badgeWrap.position:copy(scientistSurface(-FACE, 0.45, 0.012))
	badgeWrap.rotation.y = -FACE
	badgeWrap:add(badge)
	badge:add(
		G.part(G.cylinder(0.09, 0.09, 0.025, 8):rotateX(math.pi / 2), C.badge, { flat = true }),
		-- A triangle (three-sided prism) in three.js; a round plate here.
		G.part(G.cylinder(0.055, 0.055, 0.035, 3):rotateX(-math.pi / 2), C.sign)
	)
	torso:add(badgeWrap)

	-- Belt of test tubes, a little crooked. Each tube swings from its top.
	local belt = G.group("belt")
	belt.rotation.z = 0.05
	torso:add(belt)
	local band = G.part(
		G.cylinder((scientistBodyRadius(0.285) + 0.016) * FLAT, (scientistBodyRadius(0.195) + 0.016) * FLAT, 0.09, SIDES),
		C.belt,
		{ flat = true }
	)
	band.position.y = 0.24
	belt:add(band)
	local vials = G.group("vials")
	belt:add(vials)
	local vialSwings = {}
	for _, v in {
		{ -1.35, C.vialPink },
		{ -0.9, C.vialLime },
		{ 0.95, C.vialCyan },
		{ 1.4, C.vialOrange },
		{ 2.75, C.vialViolet },
	} do
		local azimuth, color = v[1], v[2]
		local mount = G.group()
		mount.position:copy(scientistSurface(azimuth, 0.3, 0.06))
		mount.rotation.y = azimuth
		local swing = G.group()
		local tube = G.part(G.capsule(0.055, 0.13), color)
		tube.position.y = -0.09
		local cork = G.part(G.cylinder(0.045, 0.04, 0.05, 6), C.cork, { flat = true })
		cork.position.y = 0.045
		swing:add(tube, cork)
		mount:add(swing)
		vials:add(mount)
		table.insert(vialSwings, swing)
	end

	-- Head: wide and flat, with jowls and a two-lobed brain bump on top (the right lobe is bigger).
	local head = G.group("head")
	head.position:set(0, HEAD_Y, 0.01)
	torso:add(head)
	local skull = G.part(
		G.merge(
			G.sphere(1):scale(SCIENTIST_SKULL.x, SCIENTIST_SKULL.y, SCIENTIST_SKULL.z),
			G.sphere(1)
				:scale(SCIENTIST_JOWL.x, SCIENTIST_JOWL.y, SCIENTIST_JOWL.z)
				:translate(SCIENTIST_JOWL.at[1], SCIENTIST_JOWL.at[2], SCIENTIST_JOWL.at[3])
		),
		C.head,
		{ flat = true }
	)
	skull.name = "skull"
	head:add(skull)
	local brain = G.part(
		G.merge(
			G.sphere(1):scale(0.22, 0.22, 0.27):translate(0.15, 0, 0),
			G.sphere(1):scale(0.18, 0.18, 0.24):rotateY(0.4):translate(-0.15, -0.01, 0)
		),
		C.brain,
		{ flat = true }
	)
	brain.name = "brain"
	brain.position:set(0, 0.3, 0.06)
	head:add(brain)

	-- No antennae: a stub at each side of the head, with a glowing tip. The left one droops.
	local nubs = {}
	for _, side in { -1, 1 } do
		local g = G.group(if side < 0 then "nub-left" else "nub-right")
		g.position:set(side * 0.55, -0.05, -0.04)
		local tipEnd = G.v3(side * 0.15, if side < 0 then -0.03 else 0.08, 0)
		g:add(G.part(taperGeo(G.v3(), tipEnd, 0.085, 0.05), C.nub, { flat = true }))
		local tip = G.part(G.sphere(0.07), C.nubTip, { flat = true })
		tip.position:copy(tipEnd):multiplyScalar(1.25)
		g:add(tip)
		head:add(g)
		table.insert(nubs, g)
	end

	-- Goggles: two rubber tubes on a strap. Behind each lens, an eye; the right one fills its huge lens.
	do
		local points = {}
		for i = 0, 16 do
			local a = (i / 16) * math.pi * 2
			table.insert(points, G.v3(math.sin(a) * 0.615, 0.09, math.cos(a) * 0.47))
		end
		local strap = G.part(
			G.merge(
				G.tube(points, 0.042),
				-- The bridge between the two lenses, and the buckle at the back.
				G.box(0.26, 0.07, 0.07):translate(-0.045, 0.055, 0.5),
				G.box(0.16, 0.12, 0.06):rotateZ(0.12):translate(0.03, 0.09, -0.485)
			),
			C.strap
		)
		strap.name = "goggle-strap"
		head:add(strap)
	end
	local pupils, lids = {}, {}
	for _, which in { "left", "right" } do
		local g = SCIENTIST_GOGGLES[which]
		local goggle = G.group("goggle-" .. which)
		goggle.position:set(g.x, g.y, g.z)
		goggle.rotation.y = g.turn
		head:add(goggle)
		local rim = G.part(G.cylinder(g.radius, g.radius * 1.04, g.front - g.back, 12):rotateX(math.pi / 2), C.rim, { flat = true })
		rim.name = "goggle-rim-" .. which
		rim.position.z = (g.front + g.back) / 2
		goggle:add(rim)
		-- The eye bulges a little out of the tube, like a fish-eye lens.
		local size = g.radius * 0.9
		local eye = G.part(G.sphere(size), C.lens)
		eye.name = "eye-" .. which
		eye.scale.z = 0.3
		eye.position.z = g.front - 0.03
		goggle:add(eye)
		local big = which == "right"
		local pupil = G.part(G.sphere(size * (if big then 0.42 else 0.4)), C.pupil)
		pupil.position:set(if big then -size * 0.12 else size * 0.15, -size * 0.08, size * 0.82)
		eye:add(pupil)
		table.insert(pupils, pupil)
		local glint = G.part(G.sphere(size * 0.13), C.glint)
		glint.position:set(pupil.position.x + size * 0.2, size * 0.16, size * 1.05)
		eye:add(glint)
		-- Grumpy lids, slanting down toward the nose: the small eye squints, the big one stares.
		local lid = G.part(capGeo(size * 1.05, math.pi * (if big then 0.27 else 0.43)), C.lid)
		lid.rotation:set(0.25, 0, if big then 0.32 else -0.4)
		eye:add(lid)
		table.insert(lids, lid)
	end

	-- A frown with one underbite tooth, pushed to the side by the big lens.
	local mouth = G.group("mouth")
	local lipsAt, lipsNormal = jowlSurface(-0.12, -0.3)
	mouth.position:copy(lipsAt):addScaledVector(lipsNormal, -0.008)
	mouth:setRotationFromUnitVectors(G.v3(0, 0, 1), lipsNormal)
	head:add(mouth)
	mouth:add(G.part(G.torus(0.13, 0.034, 4, 8, math.pi * 0.8):rotateZ(math.pi * 0.14):translate(0, -0.07, 0), C.mouth))
	local tooth = G.part(G.box(0.06, 0.08, 0.035), C.tooth, { flat = true })
	tooth.position:set(0.085, -0.035, 0.012)
	tooth.rotation.z = -0.25
	mouth:add(tooth)

	-- Both arms hug the cannon; arms and cannon kick as one, around the shoulders.
	local hold = G.group("hold")
	hold.position:copy(HOLD)
	torso:add(hold)
	for _, which in { "left", "right" } do
		local a = ARMS[which]
		local arm = G.group("arm-" .. which)
		arm.position:copy(a.shoulder):sub(HOLD)
		hold:add(arm)
		local bend = a.elbow:clone():sub(a.shoulder)
		local fist = a.hand:clone():sub(a.shoulder)
		local forearm = fist:clone():sub(bend):normalize()
		local wrist = fist:clone():addScaledVector(forearm, -0.13)
		arm:add(G.part(
			G.merge(
				taperGeo(G.v3(), bend, 0.12, 0.105),
				G.sphere(0.105):translate(bend.x, bend.y, bend.z),
				taperGeo(bend, wrist, 0.105, 0.095)
			),
			C.sleeve,
			{ flat = true }
		))
		-- Thick rubber gloves with a wide cuff.
		local cuff = G.part(G.cylinder(0.12, 0.155, 0.12, 7), C.cuff, { flat = true })
		cuff.position:copy(wrist)
		cuff:setRotationFromUnitVectors(UP, forearm)
		local glove = G.part(G.dodecahedron(0.15), C.glove, { flat = true })
		glove.position:copy(fist)
		arm:add(cuff, glove)
	end

	-- The shrink cannon, crooked in his arms.
	local cannon = G.group("weapon")
	cannon.position:copy(CANNON_AT):sub(HOLD)
	cannon.rotation:set(-0.04, 0, -0.08)
	hold:add(cannon)
	local cannonBody = G.group("cannon-body")
	cannon:add(cannonBody)
	cannonBody:add(
		G.part(G.sphere(1):scale(0.25, 0.23, 0.29), C.gun, { flat = true }),
		G.part(
			G.merge(
				-- Rear cap, a fin on top (every retro ray gun has one) and the grip.
				G.cylinder(0.15, 0.1, 0.1, 8):rotateX(math.pi / 2):translate(0, 0, -0.3),
				G.cylinder(0.18, 0.18, 0.04, 3):rotateZ(math.pi / 2):translate(0, 0.24, -0.13),
				G.box(0.09, 0.2, 0.1):rotateX(0.3):translate(0, -0.27, -0.08)
			),
			C.gunDark,
			{ flat = true }
		)
	)
	-- Energy cell: a pink bulb on top.
	local cell = G.part(G.sphere(0.085), C.cell)
	cell.position:set(0.02, 0.21, 0.1)
	cannonBody:add(cell)
	local barrel = G.group("cannon-barrel")
	cannon:add(barrel)
	local barrelFrom, barrelTo = SCIENTIST_CANNON.barrelFrom, SCIENTIST_CANNON.barrelTo
	local tube = G.part(G.cylinder(0.06, 0.075, barrelTo - barrelFrom, 8):rotateX(math.pi / 2), C.gunDark, { flat = true })
	tube.position.z = (barrelFrom + barrelTo) / 2
	barrel:add(tube)
	-- Three rings, each smaller than the one before. They flash in turn (each repainted on its own;
	-- its resting color follows whatever a skin painted it).
	local rings = {}
	for _, r in SCIENTIST_CANNON.rings do
		local z, radius = r[1], r[2]
		local ring = G.part(G.cylinder(radius * 0.78, radius, 0.065, 10):rotateX(math.pi / 2), C.ring, { flat = true })
		ring.position.z = z
		barrel:add(ring)
		table.insert(rings, { ring = ring, base = nil, painted = nil })
	end
	local muzzle = G.group("muzzle")
	muzzle.position.z = SCIENTIST_CANNON.tip
	cannon:add(muzzle)
	local tip = G.part(G.sphere(0.095), C.tip)
	tip.name = "cannon-tip"
	muzzle:add(tip)
	local muzzleSpin = G.group("muzzle-spin")
	muzzle:add(muzzleSpin)

	local function animate(state)
		local time, moving, attackAge = state.time, state.moving, state.attackAge
		-- Short, hurried little steps when moving; a grumpy huff when standing.
		local freq = if moving then 17 else 2.4
		local phase = math.sin(time * freq)
		-- Firing: the cannon kicks, the rings flash one after the other, and he nearly falls on his back.
		local firing = attackAge < 0.3
		local kick = if firing then 1 - attackAge / 0.3 else 0
		local topple = if firing then math.sin(math.pi * (attackAge / 0.3) ^ 0.6) else 0

		body.position:set(0, if moving then math.abs(phase) * 0.05 else 0, -topple * 0.05)
		body.rotation.x = -topple * 0.24
		local stretch = if moving then 1 + (math.abs(phase) - 0.5) * 0.07 else 1 + phase * 0.022
		local squeeze = 1 / math.sqrt(stretch)
		torso.scale:set(squeeze, stretch, squeeze)
		torso.rotation:set(if moving then 0.08 else 0, 0, if moving then phase * 0.09 else math.sin(time * 1.1) * 0.012)
		-- One foot stays on the ground, the other flies up.
		legs[1].rotation.x = (if moving then phase * 0.8 else 0) + topple * 0.24
		legs[2].rotation.x = (if moving then -phase * 0.8 else 0) - topple * 0.8

		head.rotation:set(
			HEAD_BACK + topple * 0.1 + (if moving then 0.05 else math.sin(time * 1.2) * 0.02),
			if moving then 0 else math.sin(time * 0.8) * 0.08,
			HEAD_TILT + (if moving then -phase * 0.06 else math.sin(time * 1.3) * 0.02)
		)
		for n, nub in nubs do
			local i = n - 1
			local side = if i == 1 then 1 else -1
			nub.rotation.z = side * (math.sin(time * freq - 1 - i) * (if moving then 0.3 else 0.07) + topple * 0.6)
		end
		-- The big eye pops and the lids fly open when the cannon goes off.
		pupils[2].scale:setScalar(1 - topple * 0.4)
		pupils[1].scale:setScalar(1 - topple * 0.2)
		lids[1].rotation.x = 0.25 - topple * 0.5
		lids[2].rotation.x = 0.25 - topple * 0.4

		-- The cannon is too heavy: it bobs late when he runs, and swings up when it kicks.
		local sway = if moving then math.sin(time * freq * 0.5 - 0.6) * 0.13 else math.sin(time * 2.4 + 1) * 0.02
		hold.rotation:set(sway - kick * 0.35 + topple * 0.15, if moving then math.sin(time * freq * 0.5) * 0.06 else 0, 0)
		hold.position:set(HOLD.x, HOLD.y, HOLD.z - kick * 0.12)
		for n, r in rings do
			local i = n - 1
			local since = attackAge - (0.02 + i * 0.045)
			local glow = if since < 0 or since > 0.14 then 0 elseif since < 0.02 then since / 0.02 else 1 - (since - 0.02) / 0.12
			r.ring.scale:set(1 + glow * 0.3, 1 + glow * 0.3, 1)
			-- Its resting color: whatever it was painted (a skin's recolor) since we last painted it.
			if r.ring.color ~= r.painted then
				r.base = r.ring.color
			end
			local color = lerpHex(r.base, FLASH, glow * 0.85)
			r.painted = color
			r.ring:setColor(color)
		end
		local flare = if attackAge < 0.18 then (1 - attackAge / 0.18) * 0.9 else 0
		muzzle.scale:setScalar(1 + flare + math.sin(time * 5) * 0.05)
		muzzleSpin.rotation.z = time * 11
		cell.scale:setScalar(1 + math.sin(time * 5 + 1) * 0.06 + kick * 0.3)

		for n, swing in vialSwings do
			local i = n - 1
			swing.rotation.x = 0.3 + math.sin(time * freq - i * 1.3) * (if moving then 0.28 else 0.03) + topple * 0.35
		end
	end

	-- Rest pose from the start: the model is complete before any `animate`.
	animate({
		time = 0,
		moving = false,
		attackAge = math.huge,
		dashing = false,
		spinning = false,
		form = "normal",
		heat = 0,
		dizzy = false,
		cloaked = false,
	})

	return { root = root, animate = animate }
end
