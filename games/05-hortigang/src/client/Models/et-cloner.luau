--!nocheck
-- Port of packages/client/src/models/et-cloner.ts
--
-- ET Clonador: a lanky mad scientist of the same species as the ET Abduzidor, in love with himself.
-- He stands on thin legs (the other one rides a saucer), with a huge wide head, a quiff with twin
-- antennae in a V, half-shut smug eyes and a crooked smirk; a short lab coat with a popped collar,
-- purple rubber gloves and boots; a crooked cloning tank on his back with a mini clone of himself
-- floating in it; and a pistol with two barrels (his two rays come out of it). The super leaves a
-- decoy drawn with this same model, so nothing here tells the original from the copy.
--
-- Named parts (skins hang on them): body, leg-left, leg-right, torso, coat, coat-front (shirt and
-- buttons), collar, neck, head, eye-left, eye-right, mouth, quiff, antenna-left, antenna-right,
-- arm-left, arm-right, weapon, strap, tank (it sways), tank-glass (see-through glass), tank-float
-- (bobs inside the glass), mini-clone, and scan: an empty group in the root that sweeps up and down
-- the body (the Hologram skin hangs its scan ring on it).
return function(G, P)
	local PALETTE = G.PALETTE

	-- Each logical part has its own hex, so a skin can repaint one without touching the others.
	local C = {
		head = 0x5fd3a6,
		lid = 0x4fc497,
		neck = 0x58c99d,
		leg = 0x55c59a,
		crest = 0x3fae86,
		glow = PALETTE.alienMint,
		eye = 0x2a1b3d,
		eyeShine = 0xb39ddb,
		mouth = 0x1f5c4a,
		tooth = 0xffffff,
		coat = 0xf4f7f5,
		collar = 0xdde6e2,
		shirt = 0x8e6cc4,
		button = 0x5e35b1,
		glove = 0x7e57c2,
		boot = 0x6a48ad,
		gun = 0xcfd8dc,
		gunDark = 0x607d8b,
		muzzle = 0x4dd0e1,
		vial = 0x69f0ae,
		tankCap = 0x78909c,
		tankMount = 0x546e7a,
		glass = 0x1fb57c,
		glassShine = 0xe8fff6,
		bubble = 0xd5fff0,
		mini = 0xa5f7d2,
		miniEye = 0x2a1b3e,
	}

	-- Everything but the 'scan' group is built a little bigger and shrunk by this.
	local SIZE = 0.93
	-- Height of the hips: the 'torso' group sits there, and everything above is measured from it.
	local HIP = 0.66
	-- The lab coat, in the 'torso' group: a cone slice from the hem up to the shoulders.
	local CLONER_COAT = { bottom = -0.06, top = 0.58, radiusBottom = 0.36, radiusTop = 0.2 }
	-- Radius of the coat at height `y` of the 'torso' group (its corners; the flat sides are 5% closer).
	local function clonerCoatRadius(y)
		local t = (y - CLONER_COAT.bottom) / (CLONER_COAT.top - CLONER_COAT.bottom)
		return CLONER_COAT.radiusBottom + (CLONER_COAT.radiusTop - CLONER_COAT.radiusBottom) * math.min(1, math.max(0, t))
	end
	local COAT_SIDES = 10
	local FLAT = math.cos(math.pi / COAT_SIDES)
	-- Distance from the middle to the flat front of the coat at height `y`.
	local function coatFront(y)
		return clonerCoatRadius(y) * FLAT
	end

	-- The skull, in the 'head' group: an egg lying on its side (radii), its middle a little above the group's.
	local CLONER_SKULL = { x = 0.52, y = 0.42, z = 0.46, lift = 0.08 }
	local HEAD_Y = 1.22
	local HEAD_TILT = -0.06
	-- Chin up: he looks down his nose at everybody (and the face shows from the game camera).
	local HEAD_BACK = -0.16
	-- The cloning tank, in the 'tank' group: the glass tube's radius and its ends.
	local CLONER_TANK = { radius = 0.27, bottom = -0.44, top = 0.3 }
	local TANK_TILT = 0.68

	-- A cone slice between two points, as a geometry (to merge several into one mesh).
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

	-- Popped collar: a cone slice open at the front (flat panels: Scene3 has no open cylinders).
	local function collarGeometry()
		local gap = 2.0
		local height = 0.2
		local geos = {}
		local n = 9
		for i = 0, n - 1 do
			local a0 = gap / 2 + (math.pi * 2 - gap) * i / n
			local a1 = gap / 2 + (math.pi * 2 - gap) * (i + 1) / n
			local mid = (a0 + a1) / 2
			local rb, rt = 0.215, 0.285
			local rm = (rb + rt) / 2
			local width = 2 * rm * math.sin((a1 - a0) / 2) * 1.12
			local slant = math.sqrt(height * height + (rt - rb) ^ 2)
			local tilt = math.atan2(rt - rb, height)
			table.insert(geos, G.box(width, slant, 0.025):rotateX(tilt):translate(0, 0, rm):rotateY(mid))
		end
		return G.merge(table.unpack(geos))
	end

	local root = G.group("et-cloner")

	local body = G.group("body")
	body.scale:setScalar(SIZE)
	root:add(body)

	-- Thin legs in rubber boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.leg(HIP, 0.05, C.leg, C.boot, 0.95)
		l.name = if side < 0 then "leg-left" else "leg-right"
		l.position:set(side * 0.14, HIP, 0)
		body:add(l)
		table.insert(legs, l)
	end

	local torso = G.group("torso")
	torso.position.y = HIP
	body:add(torso)

	-- Short lab coat, wider at the hem (ten flat sides in three.js; round here, at the flat sides' distance).
	local coatHeight = CLONER_COAT.top - CLONER_COAT.bottom
	local coat = G.part(
		G.cylinder(CLONER_COAT.radiusTop * FLAT, CLONER_COAT.radiusBottom * FLAT, coatHeight, COAT_SIDES),
		C.coat,
		{ flat = true }
	)
	coat.name = "coat"
	coat.position.y = (CLONER_COAT.top + CLONER_COAT.bottom) / 2
	torso:add(coat)
	-- Purple shirt showing in the V of the coat, and three buttons that missed the middle.
	local coatFrontParts = G.group("coat-front")
	torso:add(coatFrontParts)
	local slope = math.atan2(CLONER_COAT.radiusBottom - CLONER_COAT.radiusTop, coatHeight)
	local shirt = G.part(G.cylinder(0.115, 0.01, 0.24, 3):rotateY(math.pi), C.shirt, { flat = true })
	shirt.position:set(0, 0.47, coatFront(0.47) - 0.045)
	shirt.rotation.x = -slope
	shirt.scale.z = 0.5
	coatFrontParts:add(shirt)
	local buttonGeos = {}
	for i, y in { 0.28, 0.14, 0.0 } do
		table.insert(buttonGeos, G.sphere(0.038):translate(0.035 + (i - 1) * 0.012, y, coatFront(y) + 0.005))
	end
	coatFrontParts:add(G.part(G.merge(table.unpack(buttonGeos)), C.button, { flat = true }))

	-- Thin neck inside a popped collar (he thinks it looks great).
	local neck = G.part(G.cylinder(0.065, 0.075, 0.34, 6), C.neck)
	neck.name = "neck"
	neck.position.y = 0.68
	torso:add(neck)
	local collar = G.part(collarGeometry(), C.collar, { flat = true })
	collar.name = "collar"
	collar.position.y = 0.63
	collar.rotation.x = -0.1
	torso:add(collar)

	-- Head: a wide skull over a small pointed jaw, tilted (he is posing).
	local head = G.group("head")
	head.position.y = HEAD_Y
	torso:add(head)
	local skull = G.part(
		G.merge(
			G.sphere(1):scale(CLONER_SKULL.x, CLONER_SKULL.y, CLONER_SKULL.z):translate(0, CLONER_SKULL.lift, 0),
			G.sphere(0.25):scale(1, 1.05, 0.95):translate(0, -0.3, 0.05)
		),
		C.head,
		{ flat = true }
	)
	head:add(skull)

	-- Huge dark almond eyes, like his cousin's, but half shut: the left lid hangs lower.
	local eyes = {}
	for _, side in { -1, 1 } do
		local e = G.part(G.sphere(0.19), C.eye)
		e.name = if side < 0 then "eye-left" else "eye-right"
		e.scale:set(1.22, 0.9, 0.45)
		e.rotation.z = side * -0.38
		e.position:set(side * 0.215, -0.01, 0.365)
		local shut = if side < 0 then 0.36 else 0.24
		local lid = G.part(capGeo(0.19 * 1.07, math.pi * shut), C.lid)
		lid.rotation.x = -0.1
		e:add(lid)
		local shine = G.part(G.sphere(0.035), C.eyeShine)
		shine.scale:set(1 / 1.22, 1 / 0.9, 1 / 0.45)
		shine.position:set(side * -0.05, -0.08, 0.165)
		e:add(shine)
		head:add(e)
		table.insert(eyes, e)
	end
	-- Crooked smirk with one gleaming tooth.
	local mouth = G.group("mouth")
	mouth.position:set(0.04, -0.33, 0.29)
	mouth.rotation:set(0.25, 0, 0.3)
	head:add(mouth)
	mouth:add(G.part(G.torus(0.1, 0.022, 4, 8, math.pi * 0.8):rotateZ(math.pi * 1.1), C.mouth))
	local tooth = G.part(G.box(0.05, 0.05, 0.03), C.tooth, { flat = true })
	tooth.position:set(0.075, -0.045, 0.015)
	tooth.rotation.z = 0.5
	mouth:add(tooth)

	-- Quiff: a tuft on top of the skull with twin antennae in a V, each ending in a crystal. Both are
	-- exactly alike. They stay shrunk to nothing until the first `animate`.
	local skullTop = CLONER_SKULL.lift + CLONER_SKULL.y
	local quiff = G.part(G.cone(0.16, 0.26, 6), C.crest, { flat = true })
	quiff.name = "quiff"
	quiff.position:set(0, skullTop + 0.03, -0.02)
	head:add(quiff)
	local antennae = {}
	for _, side in { -1, 1 } do
		local g = G.group(if side < 0 then "antenna-left" else "antenna-right")
		g.position:set(side * 0.05, skullTop + 0.02, -0.04)
		local bend = G.v3(side * 0.14, 0.2, -0.05)
		local tipEnd = G.v3(side * 0.34, 0.33, -0.11)
		g:add(G.part(G.merge(taperGeo(G.v3(), bend, 0.05, 0.04), taperGeo(bend, tipEnd, 0.04, 0.028)), C.crest, { flat = true }))
		local tip = G.part(G.octahedron(0.1), C.glow, { flat = true })
		tip.scale:set(0.85, 1.3, 0.85)
		tip.position:set(side * 0.38, 0.4, -0.12)
		tip.rotation.z = side * -0.5
		g:add(tip)
		g.scale:setScalar(0.001)
		head:add(g)
		table.insert(antennae, g)
	end

	-- Cloning tank on the back, crooked: a glass tube between two steel caps, with a mini clone of
	-- himself floating in the green liquid.
	local tank = G.group("tank")
	tank.position:set(-0.38, 0.64, -0.46)
	tank.rotation:set(-0.12, 0, TANK_TILT)
	torso:add(tank)
	-- It hangs from a strap across the chest, over the left shoulder.
	local strap = G.part(G.torus(0.3, 0.032, 5, 16):rotateX(math.pi / 2), C.tankMount)
	strap.name = "strap"
	strap.position:set(0.03, 0.3, -0.02)
	strap.rotation.z = -0.62
	strap.scale.z = 0.95
	torso:add(strap)
	local tankRadius, tankBottom, tankTop = CLONER_TANK.radius, CLONER_TANK.bottom, CLONER_TANK.top
	local caps = G.part(
		G.merge(
			G.cylinder(tankRadius + 0.035, tankRadius - 0.03, 0.15, 10):translate(0, tankBottom - 0.06, 0),
			G.torus(tankRadius + 0.005, 0.03, 5, 10):rotateX(math.pi / 2):translate(0, tankTop, 0)
		),
		C.tankCap,
		{ flat = true }
	)
	tank:add(caps)
	local valve = G.part(G.sphere(0.07), C.vial)
	valve.position.y = tankTop + tankRadius + 0.03
	tank:add(valve)
	local float = G.group("tank-float")
	tank:add(float)
	local mini = G.group("mini-clone")
	float:add(mini)
	mini:add(
		G.part(
			G.merge(
				G.sphere(0.16):scale(1.15, 0.95, 1):translate(0, 0.08, 0),
				G.capsule(0.055, 0.1):translate(0, -0.15, 0)
			),
			C.mini,
			{ flat = true }
		),
		G.part(
			G.merge(
				G.sphere(0.075):scale(1.2, 0.85, 0.5):rotateZ(0.38):translate(-0.08, 0.07, 0.135),
				G.sphere(0.075):scale(1.2, 0.85, 0.5):rotateZ(-0.38):translate(0.08, 0.07, 0.135)
			),
			C.miniEye
		),
		G.part(
			G.merge(
				taperGeo(G.v3(-0.02, 0.2, 0), G.v3(-0.11, 0.31, -0.02), 0.02, 0.013, 4),
				taperGeo(G.v3(0.02, 0.2, 0), G.v3(0.11, 0.31, -0.02), 0.02, 0.013, 4)
			),
			C.crest
		)
	)
	local bubbles = {}
	for i = 0, 2 do
		local bubble = G.part(G.sphere(0.03 + i * 0.008), C.bubble)
		tank:add(bubble)
		table.insert(bubbles, bubble)
	end
	-- The glass: see-through (the model's own material in three.js, opacity 0.45). The round top is a
	-- whole ball here (its lower half inside the tube).
	local glass = G.part(
		G.merge(
			G.cylinder(tankRadius, tankRadius, tankTop - tankBottom, 10):translate(0, (tankTop + tankBottom) / 2, 0),
			G.sphere(tankRadius):translate(0, tankTop, 0)
		),
		C.glass,
		{ glass = true, transparency = 1 - 0.45, castShadow = false }
	)
	glass.name = "tank-glass"
	tank:add(glass)
	local shine = G.part(G.box(0.035, (tankTop - tankBottom) * 0.7, 0.012), C.glassShine)
	shine.position:set(-math.sin(0.9) * (tankRadius - 0.005), (tankTop + tankBottom) / 2, -math.cos(0.9) * (tankRadius - 0.005))
	shine.rotation.y = 0.9
	tank:add(shine)

	-- Right arm: holds the two-barreled pistol forward. The whole arm pivots at the shoulder.
	local shoulderY = 0.46
	local shoulderX = clonerCoatRadius(shoulderY) - 0.02
	local function sleeve(points)
		local geos = {}
		for i = 2, #points do
			table.insert(geos, taperGeo(points[i - 1], points[i], 0.075, 0.068, 6))
		end
		return G.part(G.merge(table.unpack(geos)), C.coat, { flat = true })
	end
	local function glove(hand)
		local g = G.part(G.dodecahedron(0.115), C.glove, { flat = true })
		g.position:copy(hand)
		return g
	end
	local armRight = G.group("arm-right")
	armRight.position:set(shoulderX, shoulderY, 0)
	torso:add(armRight)
	local handRight = G.v3(0.13, -0.2, 0.4)
	armRight:add(sleeve({ G.v3(), G.v3(0.12, -0.24, 0.06), handRight:clone():add(G.v3(0, 0, -0.08)) }), glove(handRight))

	local gun = G.group("weapon")
	gun.position:copy(handRight):add(G.v3(0, 0.1, 0.1))
	gun.scale:setScalar(1.15)
	armRight:add(gun)
	local BARREL_X = 0.085
	gun:add(G.part(
		G.merge(
			G.box(0.3, 0.15, 0.26),
			G.cylinder(0.06, 0.06, 0.46, 8):rotateX(math.pi / 2):translate(-BARREL_X, 0, 0.3),
			G.cylinder(0.06, 0.06, 0.46, 8):rotateX(math.pi / 2):translate(BARREL_X, 0, 0.3)
		),
		C.gun,
		{ flat = true }
	))
	gun:add(G.part(
		G.merge(
			G.cylinder(0.08, 0.08, 0.07, 8):rotateX(math.pi / 2):translate(-BARREL_X, 0, 0.5),
			G.cylinder(0.08, 0.08, 0.07, 8):rotateX(math.pi / 2):translate(BARREL_X, 0, 0.5),
			G.box(0.09, 0.2, 0.1):rotateX(0.3):translate(0, -0.15, -0.06)
		),
		C.gunDark,
		{ flat = true }
	))
	local vial = G.part(G.sphere(0.085), C.vial)
	vial.position:set(0, 0.1, -0.02)
	gun:add(vial)
	-- The glowing mouths of the two barrels: they flare when he fires.
	local muzzles = {}
	for _, side in { -1, 1 } do
		local m = G.part(G.sphere(0.055), C.muzzle)
		m.position:set(side * BARREL_X, 0, 0.54)
		gun:add(m)
		table.insert(muzzles, m)
	end

	-- Left arm: hand on the hip. It flies open ("ta-da!") when he fires or leaves a clone.
	local armLeft = G.group("arm-left")
	armLeft.position:set(-shoulderX, shoulderY, 0)
	torso:add(armLeft)
	local handLeft = G.v3(-0.1, -0.4, 0.13)
	armLeft:add(sleeve({ G.v3(), G.v3(-0.27, -0.2, -0.05), handLeft:clone():add(G.v3(-0.05, 0.03, -0.03)) }), glove(handLeft))

	local scan = G.group("scan")
	root:add(scan)

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge = state.time, state.moving, state.attackAge
			for _, antenna in antennae do
				antenna.scale:setScalar(1)
			end

			-- Quick little run when moving; a slow, pleased sway when standing.
			local freq = if moving then 12 else 2.2
			local phase = math.sin(time * freq)
			body.position.y = if moving then math.abs(phase) * 0.1 else 0
			local stretch = if moving then 1 + (math.abs(phase) - 0.5) * 0.08 else 1 + phase * 0.015
			local squeeze = 1 / math.sqrt(stretch)
			torso.scale:set(squeeze, stretch, squeeze)
			legs[1].rotation.x = if moving then phase * 0.9 else 0
			legs[2].rotation.x = if moving then -phase * 0.9 else 0

			-- Firing (or leaving a clone): the pistol kicks, he leans back and shows off.
			local firing = attackAge < 0.3
			local kick = if firing then 1 - attackAge / 0.3 else 0
			local pose = if firing then math.min(1, attackAge / 0.05) * math.min(1, (0.3 - attackAge) / 0.1) else 0
			-- He leans into the run with his hips back, so that the head (and the hat) stays over the feet.
			local lean = (if moving then 0.15 else 0) - kick * 0.12
			torso.rotation.x = lean
			torso.position.z = -lean * 0.8
			torso.rotation.z = if moving then phase * 0.05 else math.sin(time * 1.1) * 0.015
			head.rotation:set(
				HEAD_BACK - (if moving then 0.1 else 0) - pose * 0.14,
				if moving then 0 else math.sin(time * 0.9) * 0.1,
				HEAD_TILT + math.sin(time * 1.3) * 0.03 - pose * 0.08
			)

			-- The twin antennae move as one (mirrored), lagging behind the head.
			local lag = math.sin(time * freq - 1) * (if moving then 0.22 else 0.05) - (if moving then 0.25 else 0) + kick * 0.45
			local spread = math.sin(time * freq * 0.5) * (if moving then 0.1 else 0.05)
			antennae[1].rotation:set(lag, 0, spread)
			antennae[2].rotation:set(lag, 0, -spread)

			-- The tank sways late, and the mini clone bobs in it.
			tank.rotation.z = TANK_TILT + math.sin(time * freq - 0.8) * (if moving then 0.09 else 0.012)
			tank.rotation.x = -0.12 + (if moving then math.sin(time * freq - 1.2) * 0.06 else 0) + kick * 0.1
			float.position.y = 0.04 + math.sin(time * 1.7) * 0.12 + (if moving then math.sin(time * freq - 1.5) * 0.05 else 0)
			float.rotation:set(math.sin(time * 1.1) * 0.15, 3.9 + time * 0.7, math.sin(time * 0.8) * 0.12)
			for n, bubble in bubbles do
				local i = n - 1
				local u = (time * 0.4 + i / #bubbles) % 1
				local angle = i * 2.1 + time * 1.3
				bubble.position:set(
					math.sin(angle) * 0.18,
					CLONER_TANK.bottom + 0.06 + u * (CLONER_TANK.top - CLONER_TANK.bottom + 0.05),
					math.cos(angle) * 0.18
				)
			end

			armRight.position.z = -kick * 0.12
			armRight.rotation:set(-kick * 0.45 + (if moving then phase * 0.06 else math.sin(time * 2.2 + 1) * 0.02), 0, 0)
			local flare = if attackAge < 0.16 then 1 + (1 - attackAge / 0.16) * 2.4 else 1
			muzzles[1].scale:setScalar(flare)
			muzzles[2].scale:setScalar(flare)
			armLeft.rotation:set(
				if moving and not firing then -phase * 0.25 else 0,
				0,
				-pose * 1.05 + (if moving then 0 else math.sin(time * 2.2) * 0.02)
			)

			-- Eyes open wide for a moment when he fires.
			eyes[1].scale.y = 0.9 + kick * 0.1
			eyes[2].scale.y = 0.9 + kick * 0.1

			scan.position.y = 0.5 + (0.5 - 0.5 * math.cos(time * 2.4)) * 1.8
		end,
	}
end
