--!nocheck
-- Port of packages/client/src/models/pepper-flamer.ts
--
-- Pimenta Lança-Chamas: short, hot-headed chili standing on its bent tip. Puffed cheeks holding the
-- fire in, a crooked green stalk for a quiff, oven mitts, and a kitchen gas canister on its back
-- feeding a flamethrower nozzle with a pilot flame.
--
-- Named parts (skins hang on them): body, torso, calyx, stem, face, cheek-left, cheek-right,
-- tank, tank-valve, hose, weapon, bell, pilot, arm-left.
return function(G, P)
	local PALETTE = G.PALETTE

	-- Each logical part has its own hex, so a skin can repaint one without touching the others.
	local RED = 0xd32f2f
	local RED_DARK = 0xa31515 -- arms and legs
	local LIP = 0x8e1010
	local CHEEK = PALETTE.tomato500
	local LEAF = PALETTE.leaf500
	local LEAF_DARK = 0x2e7d32
	local TANK = 0xffc928
	local TANK_DARK = 0xd98e00
	local METAL = 0x6b7682
	local METAL_DARK = 0x3a3f45
	local RING = PALETTE.superGold
	local GLOVE = PALETTE.cream
	local CUFF = 0xe0cfa3
	local BOOT = 0x5d4037
	local FLAME = PALETTE.carrot500
	local FLAME_CORE = 0xffe082
	local MOUTH = 0x3e0d0d
	local SMOKE = 0xeceff1

	local UP = G.v3(0, 1, 0)

	----------------------------------------------------------------------------
	-- The bent chili: a Catmull-Rom spine (THREE.CatmullRomCurve3, centripetal) and a radius profile.
	----------------------------------------------------------------------------
	local SPINE = {
		G.v3(-0.8, 0.5, -0.56),
		G.v3(-0.68, 0.29, -0.52),
		G.v3(-0.41, 0.23, -0.42),
		G.v3(-0.13, 0.4, -0.22),
		G.v3(0, 0.64, -0.04),
		G.v3(0, 0.95, 0),
		G.v3(0, 1.25, 0),
		G.v3(0, 1.52, 0),
	}
	-- Where the straight part of the body starts; below it the chili bends into its tip.
	local HIP_Y = 0.64
	-- Straight part of the body, bottom to top: {height, radius}. Fat at the shoulders.
	local PROFILE = {
		{ HIP_Y, 0.33 },
		{ 0.9, 0.42 },
		{ 1.15, 0.46 },
		{ 1.3, 0.45 },
		{ 1.4, 0.37 },
		{ 1.47, 0.22 },
		{ 1.52, 0.1 },
	}

	-- Radius of the body at height `y` (in the 'torso' group; the straight part, from 0.64 up).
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
		return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2
	end

	-- CatmullRomCurve3.getPoint(t) (open curve, centripetal).
	local function curvePoint(points, t)
		local l = #points
		local p = (l - 1) * t
		local intPoint = math.floor(p)
		local weight = p - intPoint
		if weight == 0 and intPoint == l - 1 then
			intPoint = l - 2
			weight = 1
		end
		-- 0-based indices as in three.js; +1 to index the Luau array.
		local p0
		if intPoint > 0 then
			p0 = points[intPoint]
		else
			p0 = G.v3():subVectors(points[1], points[2]):add(points[1])
		end
		local p1 = points[intPoint + 1]
		local p2 = points[intPoint + 2]
		local p3
		if intPoint + 2 < l then
			p3 = points[intPoint + 3]
		else
			p3 = G.v3():subVectors(points[l], points[l - 1]):add(points[l])
		end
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
		return G.v3(
			nonuniform(p0.x, p1.x, p2.x, p3.x, dt0, dt1, dt2, weight),
			nonuniform(p0.y, p1.y, p2.y, p3.y, dt0, dt1, dt2, weight),
			nonuniform(p0.z, p1.z, p2.z, p3.z, dt0, dt1, dt2, weight)
		)
	end

	-- Curve.getPointAt(u): by arc length (200 divisions, like three.js).
	local ARC = {}
	do
		local last = curvePoint(SPINE, 0)
		local sum = 0
		ARC[1] = 0
		for p = 1, 200 do
			local current = curvePoint(SPINE, p / 200)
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
		return curvePoint(SPINE, t)
	end

	-- How far along the spine (0 = tip, 1 = top) the straight part starts.
	local HIP_AT = 1
	for i = 30, 100 do
		if spinePointAt(i / 100).y >= HIP_Y then
			HIP_AT = i / 100
			break
		end
	end

	-- The chili at `u` along its spine: center in the 'torso' group and radius.
	local function pepperSpine(u)
		local center = spinePointAt(u)
		local radius = if u < HIP_AT then pepperRadiusAt(HIP_Y) * (u / HIP_AT) ^ 0.8 else pepperRadiusAt(center.y)
		return center, radius
	end

	-- Cone slice between two points, as a geometry (its +Y turned along the segment).
	local function taperGeo(from, to, rFrom, rTo)
		local dir = G.v3():subVectors(to, from)
		local len = dir:length()
		dir:normalize()
		local geo = G.cylinder(rTo, rFrom, len, 7)
		geo:rotateX(math.acos(math.clamp(dir.y, -1, 1))):rotateY(math.atan2(dir.x, dir.z))
		return geo:translate((from.x + to.x) / 2, (from.y + to.y) / 2, (from.z + to.z) / 2)
	end

	-- The bent chili (a TubeGeometry over the spine in three.js): the bent tip is cone slices between
	-- rings along the spine with a ball at each ring so the bends stay closed; the straight part is
	-- one cone slice per step of the profile (fewer Parts).
	local function bodyGeometry()
		local geos = {}
		local TIP_RINGS = 6
		local lastCenter, lastRadius
		for i = 0, TIP_RINGS do
			local center, radius = pepperSpine(HIP_AT * i / TIP_RINGS)
			if lastCenter then
				table.insert(geos, G.segment(lastCenter, center, (lastRadius + radius) / 2))
				table.insert(geos, G.sphere(radius):translate(center.x, center.y, center.z))
			end
			lastCenter, lastRadius = center, radius
		end
		-- Where the spine crosses each height of the profile (y grows along the straight part).
		local function spineAtHeight(y)
			local lo, hi = HIP_AT, 1
			for _ = 1, 24 do
				local mid = (lo + hi) / 2
				if spinePointAt(mid).y < y then
					lo = mid
				else
					hi = mid
				end
			end
			return spinePointAt((lo + hi) / 2)
		end
		for i = 2, #PROFILE do
			local center = spineAtHeight(PROFILE[i][1])
			local radius = PROFILE[i][2]
			table.insert(geos, taperGeo(lastCenter, center, lastRadius, radius))
			lastCenter, lastRadius = center, radius
		end
		return G.merge(table.unpack(geos))
	end

	-- Where the nozzle's mouth is, in the 'weapon' group (pointing +Z).
	local PEPPER_MUZZLE = G.v3(0.13, -0.15, 0.94)

	-- Faceted cone slice between two points (the stalk).
	local function taper(from, to, radiusFrom, radiusTo, color)
		local dir = G.v3():subVectors(to, from)
		local m = G.part(G.cylinder(radiusTo, radiusFrom, dir:length(), 7), color, { flat = true })
		m.position:copy(from):addScaledVector(dir, 0.5)
		m:setRotationFromUnitVectors(UP, dir:normalize())
		return m
	end

	-- Thick oven mitt with its cuff pointing back along the arm.
	local function mitt(hand, towardElbow)
		local g = G.group()
		g.position:copy(hand)
		g:add(G.part(G.dodecahedron(0.15), GLOVE, { flat = true }))
		local cuff = G.part(G.cylinder(0.1, 0.12, 0.1, 7), CUFF, { flat = true })
		local back = towardElbow:clone():normalize()
		cuff.position:copy(back):multiplyScalar(0.14)
		cuff:setRotationFromUnitVectors(UP, back:clone():multiplyScalar(-1))
		g:add(cuff)
		return g
	end

	local root = G.group("pepper-flamer")

	local body = G.group("body")
	root:add(body)

	-- Short legs in chunky boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.leg(0.55, 0.075, RED_DARK, BOOT, 1.15)
		l.position:set(side * 0.17, 0.55, 0.05)
		body:add(l)
		table.insert(legs, l)
	end

	-- Chili body, leaning a little (broken on purpose).
	local torso = G.group("torso")
	torso.rotation.z = -0.07
	body:add(torso)
	torso:add(G.part(bodyGeometry(), RED))

	-- Green cap with short sepals.
	local calyx = G.group("calyx")
	calyx.position.y = 1.4
	torso:add(calyx)
	local cap = G.part(G.cone(0.4, 0.22, 7), LEAF, { flat = true })
	cap.position.y = 0.11
	calyx:add(cap)
	for i = 0, 4 do
		local a = ((i + 0.5) / 5) * math.pi * 2
		local sepal = G.part(G.cone(0.09, 0.2, 4):translate(0, 0.1, 0), if i % 2 == 1 then LEAF_DARK else LEAF, { flat = true })
		sepal.position:set(math.sin(a) * 0.3, 0.05, math.cos(a) * 0.3)
		sepal:setRotationFromUnitVectors(UP, G.v3(math.sin(a) * 0.8, -0.6, math.cos(a) * 0.8):normalize())
		calyx:add(sepal)
	end

	-- Crooked stalk flopped to one side: the quiff.
	local stem = G.group("stem")
	stem.position.y = 1.56
	torso:add(stem)
	local stemBend = G.v3(0.03, 0.11, 0.02)
	local stemEnd = G.v3(0.27, 0.16, 0.07)
	stem:add(taper(G.v3(0, -0.03, 0), stemBend, 0.1, 0.075, LEAF_DARK))
	local knuckle = G.part(G.dodecahedron(0.08), LEAF_DARK, { flat = true })
	knuckle.position:copy(stemBend)
	stem:add(knuckle)
	stem:add(taper(stemBend, stemEnd, 0.07, 0.08, LEAF))

	-- Face: big angry eyes, thick brows, puffed cheeks holding the fire in, a pursed mouth leaking smoke.
	local face = G.group("face")
	torso:add(face)
	local function surfaceZ(x, y)
		return math.sqrt(math.max(0, pepperRadiusAt(y) ^ 2 - x * x))
	end
	local leftEye = P.eye(0.15, { pupilScale = 0.42 })
	leftEye.position:set(-0.19, 1.15, surfaceZ(0.19, 1.15) - 0.03)
	local rightEye = P.eye(0.175, { pupilScale = 0.4 })
	rightEye.position:set(0.2, 1.17, surfaceZ(0.2, 1.17) - 0.03)
	face:add(leftEye, rightEye)
	local leftBrow = P.brow(0.27, -0.45)
	leftBrow.scale.y = 1.6
	leftBrow.position:set(-0.17, 1.29, 0.47)
	leftBrow.rotation.y = -0.3
	local rightBrow = P.brow(0.3, 0.5)
	rightBrow.scale.y = 1.6
	rightBrow.position:set(0.18, 1.33, 0.47)
	rightBrow.rotation.y = 0.3
	face:add(leftBrow, rightBrow)
	local cheeks = {}
	for _, side in { -1, 1 } do
		local cheek = G.part(G.sphere(0.16), CHEEK, { flat = true })
		cheek.name = if side < 0 then "cheek-left" else "cheek-right"
		cheek.position:set(side * 0.3, 0.9, 0.27)
		face:add(cheek)
		table.insert(cheeks, cheek)
	end
	local lips = G.part(G.torus(0.06, 0.035, 5, 8), LIP)
	lips.position:set(0.02, 0.83, surfaceZ(0.02, 0.83) + 0.01)
	face:add(lips)
	local mouth = G.part(G.sphere(0.06), MOUTH)
	mouth.scale.z = 0.4
	mouth.position:copy(lips.position)
	face:add(mouth)
	local mouthPos = lips.position:clone()
	local puffs = {}
	for _ = 1, 3 do
		local puff = G.part(G.dodecahedron(0.05), SMOKE, { flat = true })
		face:add(puff)
		table.insert(puffs, puff)
	end

	-- Kitchen gas canister strapped on the back, hanging crooked.
	local tank = G.group("tank")
	tank.position:set(0.03, 0.99, -0.64)
	tank.rotation.z = 0.14
	torso:add(tank)
	tank:add(G.part(G.cylinder(0.24, 0.24, 0.5, 10), TANK, { flat = true }))
	-- Half-sphere dome: Scene3 has no sphere segments, so a whole ball (its lower half is inside the canister).
	local dome = G.part(G.sphere(0.24), TANK, { flat = true })
	dome.scale.y = 0.6
	dome.position.y = 0.25
	tank:add(dome)
	local foot = G.part(G.cylinder(0.21, 0.21, 0.08, 10), TANK_DARK, { flat = true })
	foot.position.y = -0.28
	tank:add(foot)
	local stripe = G.part(G.cylinder(0.248, 0.248, 0.09, 10), TANK_DARK, { flat = true })
	stripe.position.y = 0.03
	tank:add(stripe)
	local valve = G.group("tank-valve")
	valve.position.y = 0.39
	tank:add(valve)
	local collar = G.part(G.cylinder(0.12, 0.13, 0.12, 8), METAL, { flat = true })
	collar.position.y = 0.04
	valve:add(collar)
	local knob = G.part(G.cylinder(0.06, 0.06, 0.1, 6), FLAME, { flat = true })
	knob.position.y = 0.09
	valve:add(knob)
	for _, side in { -1, 1 } do
		torso:add(P.limb(G.v3(side * 0.22, 1.3, -0.34), G.v3(side * 0.15, 1.18, -0.62), 0.03, BOOT))
	end

	-- Flamethrower nozzle on the right arm; the whole arm pivots at the shoulder when it kicks.
	local weapon = G.group("weapon")
	local SHOULDER = G.v3(0.41, 0.95, 0.1)
	weapon.position:copy(SHOULDER)
	torso:add(weapon)
	local hand = G.v3(0.13, -0.17, 0.36)
	weapon:add(P.limb(G.v3(0, 0, 0), hand, 0.05, RED_DARK))
	weapon:add(mitt(hand, hand:clone():multiplyScalar(-1)))
	local barrel = G.part(G.cylinder(0.06, 0.06, 0.58, 8), METAL)
	barrel.rotation.x = math.pi / 2
	barrel.position:set(hand.x, hand.y + 0.02, hand.z + 0.11)
	weapon:add(barrel)
	local tail = G.v3(hand.x, hand.y + 0.02, hand.z - 0.18)
	local plug = G.part(G.sphere(0.08), METAL_DARK, { flat = true })
	plug.position:copy(tail)
	weapon:add(plug)
	local bell = G.group("bell")
	bell.position:set(PEPPER_MUZZLE.x, PEPPER_MUZZLE.y, PEPPER_MUZZLE.z - 0.1)
	weapon:add(bell)
	local horn = G.part(G.cylinder(0.16, 0.07, 0.22, 8), METAL_DARK, { flat = true })
	horn.rotation.x = math.pi / 2
	bell:add(horn)
	local rim = G.part(G.torus(0.16, 0.03, 5, 10), RING)
	rim.position.z = 0.11
	bell:add(rim)
	local pilot = G.group("pilot")
	pilot.position:copy(PEPPER_MUZZLE)
	weapon:add(pilot)
	local flame = G.part(G.cone(0.1, 0.26, 5):translate(0, 0.11, 0), FLAME, { flat = true })
	flame.rotation.x = math.pi / 2 - 0.35
	pilot:add(flame)
	local core = G.part(G.cone(0.05, 0.32, 4):translate(0, 0.15, 0), FLAME_CORE, { flat = true })
	core.rotation.x = math.pi / 2 - 0.35
	pilot:add(core)

	-- Hose sagging from the canister around the right side; the last stretch moves with the nozzle.
	local hose = G.group("hose")
	torso:add(hose)
	local hosePath = { G.v3(0.2, 0.76, -0.7), G.v3(0.5, 0.52, -0.46), G.v3(0.7, 0.5, -0.02) }
	hose:add(P.limb(hosePath[1], hosePath[2], 0.04, METAL_DARK), P.limb(hosePath[2], hosePath[3], 0.04, METAL_DARK))
	local elbow = G.part(G.sphere(0.05), METAL_DARK)
	elbow.position:copy(hosePath[2])
	hose:add(elbow)
	local hoseEnd = P.limb(hosePath[3]:clone():sub(SHOULDER), tail, 0.04, METAL_DARK)
	hoseEnd.name = "hose-end"
	weapon:add(hoseEnd)

	-- Left arm: a fist in a mitt, shaking.
	local armLeft = G.group("arm-left")
	armLeft.position:set(-0.41, 0.95, 0.08)
	torso:add(armLeft)
	local fist = G.v3(-0.27, 0.27, 0.14)
	armLeft:add(P.limb(G.v3(0, 0, 0), fist, 0.05, RED_DARK))
	armLeft:add(mitt(fist, fist:clone():multiplyScalar(-1)))

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge = state.time, state.moving, state.attackAge

			-- Short hops when moving; breathing when standing.
			local freq = if moving then 12 else 2.6
			local phase = math.sin(time * freq)
			body.position.y = if moving then math.abs(phase) * 0.13 else 0
			local stretch = if moving then 1 + (math.abs(phase) - 0.5) * 0.14 else 1 + phase * 0.025
			local squeeze = 1 / math.sqrt(stretch)
			torso.scale:set(squeeze, stretch, squeeze)
			legs[1].rotation.x = if moving then phase * 0.8 else 0
			legs[2].rotation.x = if moving then -phase * 0.8 else 0

			-- Secondary parts lag behind: the stalk, the canister.
			stem.rotation.z = math.sin(time * freq * 0.5 + 1) * (if moving then 0.32 else 0.09)
			stem.rotation.x = math.sin(time * freq * 0.5) * (if moving then 0.22 else 0.05)
			tank.rotation.x = if moving then -math.cos(time * freq) * 0.07 else 0
			armLeft.rotation.z = math.sin(time * (if moving then 12 else 7)) * (if moving then 0.25 else 0.12)

			-- Smoke leaking from the mouth: each puff rises, swells and vanishes.
			for n, puff in puffs do
				local i = n - 1
				local u = (time * 0.6 + i / 3 + 0.15) % 1
				puff.position:set(
					mouthPos.x - 0.14 * u + math.sin(u * 6 + i) * 0.02,
					mouthPos.y + 0.02 + u * 0.34,
					mouthPos.z + 0.08 + u * 0.14
				)
				puff.scale:setScalar(math.sin(u * math.pi) * (0.6 + u * 0.9))
				puff.rotation:set(u * 2, u * 3 + i, 0)
			end

			local firing = attackAge < 0.25
			local kick = if firing then 1 - attackAge / 0.25 else 0
			-- Cheeks pulse while holding the fire in, and deflate when it goes out.
			local puffed = if firing then 1 - kick * 0.3 else 1 + math.sin(time * 5) * (if moving then 0.05 else 0.11)
			cheeks[1].scale:setScalar(puffed)
			cheeks[2].scale:setScalar(
				if firing then puffed else 1 + math.sin(time * 5 + 0.9) * (if moving then 0.05 else 0.11)
			)

			-- The nozzle kicks back and up, and the pilot flame flares.
			weapon.position.z = 0.1 - kick * 0.12
			weapon.rotation.x = if firing then -kick * 0.28 elseif moving then phase * 0.07 else 0
			torso.rotation.x = -kick * 0.14
			local flicker = 1 + math.sin(time * 19) * 0.12 + math.sin(time * 31 + 2) * 0.08
			pilot.scale:set(1 + kick * 1.3, 1 + kick * 1.3, flicker + kick * 2.2)
			pilot.rotation.z = time * 9
		end,
	}
end
