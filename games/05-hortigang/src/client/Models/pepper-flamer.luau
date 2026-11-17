--!nocheck
-- Pimenta Lança-Chamas, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/pepper-flamer.ts).
--
-- A hot-headed bell pepper trooper: a lobed red block head with a curly green stalk, angry brows,
-- a grin and puffed cheeks holding the fire in; a stocky red body in dark leather armor, a yellow
-- fuel tank on the back feeding a flamethrower held on the right arm, with a pilot flame. The left
-- fist shakes.
--
-- Rig contract (skins and animate use these): "body", "torso" (origin at the hips), "head" (origin at
-- the bottom of the head), "calyx", "stem", "face", "cheek-left", "cheek-right", "tank", "tank-valve",
-- "hose", "hose-end", "weapon" (the right arm, pivoting at the shoulder), "bell", "pilot",
-- "arm-left", plus the color constants below.
return function(G, P)
	local RED = 0xe8261f -- head
	local RED_DARK = 0xb71c1c -- body, arms, legs
	local ARMOR = 0x5d3a2a -- leather plates
	local CHEEK = 0xff6b5a
	local LEAF = 0x5cbf3a
	local LEAF_DARK = 0x3a8a2c
	local TANK = 0xffc928
	local TANK_DARK = 0xe8541e
	local METAL = 0x9aa5b1
	local METAL_DARK = 0x3a3f45
	local RING = 0xf57c00
	local GUN = 0xc62828
	local EMBLEM = 0xffb300
	local GLOVE = 0x4e342e
	local CUFF = 0x8d5a3b
	local BOOT = 0x3e2a22
	local STRAP = 0x6b4423
	local FLAME = 0xff8a1f
	local FLAME_CORE = 0xffe082
	local SMOKE = 0xeceff1

	-- Proportions (model units; 3 studs each in game). Feet on y = 0, front +Z.
	local HIP = 0.5
	local HEAD_Y = 0.4 -- bottom of the head, in torso space (torso origin = hips)
	local HEAD_H = 0.66
	local FACE_Z = 0.44 -- front of the head's front lobe
	local SHOULDER = G.v3(0.4, 0.3, 0.06)
	local MUZZLE = G.v3(-0.1, -0.15, 0.92) -- in the weapon group

	local function box(w, h, d, color, x, y, z)
		local m = G.part(G.box(w, h, d), color, { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	local function mitt(at)
		local g = G.group()
		g.position:copy(at)
		g:add(P.blockHand(0.19, GLOVE), box(0.2, 0.08, 0.2, CUFF, 0, -0.1, 0))
		return g
	end

	local root = G.group("pepper-flamer")

	local body = G.group("body")
	root:add(body)

	local legs = {}
	for _, side in { -1, 1 } do
		local leg = P.blockLeg(HIP, 0.22, RED_DARK, BOOT, { bootHeight = 0.2, bootWidth = 0.28, bootLength = 0.38, cuffColor = ARMOR })
		leg.position:set(side * 0.17, HIP, 0.03)
		body:add(leg)
		table.insert(legs, leg)
	end

	-- Torso, leaning a little (broken on purpose).
	local torso = G.group("torso")
	torso.position.y = HIP
	torso.rotation.z = -0.05
	body:add(torso)
	torso:add(box(0.64, 0.44, 0.46, RED_DARK, 0, 0.2))
	-- Leather armor: a chest plate, a belt with a buckle, shoulder pads.
	torso:add(box(0.48, 0.26, 0.06, ARMOR, 0, 0.24, 0.24), box(0.68, 0.1, 0.5, ARMOR, 0, 0.02), box(0.12, 0.09, 0.04, EMBLEM, 0, 0.02, 0.26))
	for _, side in { -1, 1 } do
		local pad = box(0.24, 0.12, 0.5, ARMOR, side * 0.34, 0.42)
		pad.rotation.z = -side * 0.2
		torso:add(pad)
	end

	-- Head: a lobed bell pepper (two crossing blocks and a narrower bottom); the face is on the front lobe.
	local head = G.group("head")
	head.position.y = HEAD_Y
	torso:add(head)
	head:add(
		box(0.94, HEAD_H - 0.08, 0.62, RED, 0, HEAD_H / 2 + 0.02),
		box(0.62, HEAD_H - 0.04, FACE_Z * 2, RED, 0, HEAD_H / 2 + 0.02),
		box(0.8, HEAD_H, 0.76, RED, 0, HEAD_H / 2),
		box(0.6, 0.1, 0.56, RED, 0, 0.02)
	)
	local face = P.faceKit({ width = 0.34, eye = 0.17, mood = "angry", mouth = "grin", mouthY = -0.19, browTilt = 0.42 })
	face.position:set(0, 0.36, FACE_Z)
	head:add(face)
	local mouthPos = G.v3(0, 0.36 - 0.19, FACE_Z)
	-- Puffed cheeks holding the fire in, on the side lobes.
	local cheeks = {}
	for _, side in { -1, 1 } do
		local cheek = box(0.15, 0.12, 0.05, CHEEK, side * 0.4, 0.2, 0.33)
		cheek.name = if side < 0 then "cheek-left" else "cheek-right"
		head:add(cheek)
		table.insert(cheeks, cheek)
	end

	-- Green cap with drooping sepals.
	local calyx = G.group("calyx")
	calyx.position.y = HEAD_H
	head:add(calyx)
	calyx:add(box(0.46, 0.08, 0.44, LEAF))
	for i = 0, 3 do
		local a = (i + 0.5) / 4 * math.pi * 2
		local sepal = G.group()
		sepal.rotation.y = a
		local blade = box(0.12, 0.05, 0.24, if i % 2 == 1 then LEAF_DARK else LEAF, 0, -0.02, 0.26)
		blade.rotation.x = 0.35
		sepal:add(blade)
		calyx:add(sepal)
	end

	-- Thick curly stalk: the quiff.
	local stem = G.group("stem")
	stem.position.y = HEAD_H + 0.04
	head:add(stem)
	local s1, s2, s3 = G.v3(0, 0, 0), G.v3(0.02, 0.18, -0.02), G.v3(0.17, 0.27, 0.02)
	stem:add(P.blockLimb(s1, s2, 0.13, 0.13, LEAF_DARK), P.blockLimb(s2, s3, 0.11, 0.11, LEAF))
	local knuckle = box(0.14, 0.12, 0.14, LEAF_DARK)
	knuckle.position:copy(s2)
	stem:add(knuckle)

	-- Smoke leaking from the grin.
	local puffs = {}
	for _ = 1, 3 do
		local puff = box(0.08, 0.08, 0.08, SMOKE)
		head:add(puff)
		table.insert(puffs, puff)
	end

	-- Fuel tank strapped on the back.
	local tank = G.group("tank")
	tank.position:set(0.02, 0.44, -0.42)
	tank.rotation.z = 0.08
	torso:add(tank)
	tank:add(
		box(0.4, 0.58, 0.32, TANK),
		box(0.42, 0.11, 0.34, TANK_DARK, 0, 0.1),
		box(0.42, 0.06, 0.34, TANK_DARK, 0, -0.22),
		box(0.3, 0.06, 0.24, TANK, 0, 0.32)
	)
	local valve = G.group("tank-valve")
	valve.position.y = 0.35
	tank:add(valve)
	valve:add(box(0.14, 0.1, 0.14, METAL, 0, 0.05), box(0.08, 0.06, 0.08, FLAME, 0, 0.13))
	for _, side in { -1, 1 } do
		torso:add(P.blockLimb(G.v3(side * 0.2, 0.46, -0.2), G.v3(side * 0.17, 0.3, -0.27), 0.07, 0.03, STRAP))
	end

	-- Flamethrower on the right arm; the whole arm pivots at the shoulder when it kicks.
	local weapon = G.group("weapon")
	weapon.position:copy(SHOULDER)
	torso:add(weapon)
	local hand = G.v3(-0.04, -0.22, 0.26)
	weapon:add(P.blockLimb(G.v3(0, 0, 0), hand, 0.17, 0.17, RED_DARK))
	weapon:add(mitt(hand))
	-- Gun: red body with a fire badge, dark barrel with orange rings.
	weapon:add(box(0.24, 0.26, 0.42, GUN, MUZZLE.x, MUZZLE.y + 0.02, 0.36))
	for _, side in { -1, 1 } do
		local badge = box(0.02, 0.13, 0.13, EMBLEM, MUZZLE.x + side * 0.125, MUZZLE.y + 0.03, 0.38)
		badge:add(box(0.02, 0.07, 0.05, FLAME, side * 0.008, -0.01, 0))
		weapon:add(badge)
	end
	weapon:add(box(0.12, 0.12, 0.42, METAL_DARK, MUZZLE.x, MUZZLE.y, 0.66), box(0.16, 0.16, 0.05, RING, MUZZLE.x, MUZZLE.y, 0.62))
	local plug = box(0.14, 0.14, 0.08, METAL, MUZZLE.x, MUZZLE.y + 0.02, 0.12)
	weapon:add(plug)
	local bell = G.group("bell")
	bell.position:set(MUZZLE.x, MUZZLE.y, MUZZLE.z - 0.09)
	weapon:add(bell)
	bell:add(box(0.2, 0.2, 0.14, METAL_DARK), box(0.24, 0.24, 0.05, RING, 0, 0, 0.07))
	local pilot = G.group("pilot")
	pilot.position:copy(MUZZLE)
	weapon:add(pilot)
	local flame = G.part(G.octahedron(0.14), FLAME, { flat = true })
	flame.position.z = 0.06
	local core = G.part(G.octahedron(0.08), FLAME_CORE, { flat = true })
	core.position.z = 0.08
	pilot:add(flame, core)

	-- Hose from the tank around the right side; the last stretch moves with the gun.
	local hose = G.group("hose")
	torso:add(hose)
	local h1, h2, h3 = G.v3(0.22, 0.24, -0.46), G.v3(0.46, 0.1, -0.26), G.v3(0.5, 0.08, 0.02)
	hose:add(P.blockLimb(h1, h2, 0.07, 0.07, METAL_DARK), P.blockLimb(h2, h3, 0.07, 0.07, METAL_DARK))
	local hoseEnd = P.blockLimb(h3:clone():sub(SHOULDER), G.v3(MUZZLE.x, MUZZLE.y + 0.02, 0.1), 0.07, 0.07, METAL_DARK)
	hoseEnd.name = "hose-end"
	weapon:add(hoseEnd)

	-- Left arm: a fist in a glove, shaking.
	local armLeft = G.group("arm-left")
	armLeft.position:set(-0.4, 0.3, 0.04)
	torso:add(armLeft)
	local fist = G.v3(-0.2, 0.2, 0.16)
	armLeft:add(P.blockLimb(G.v3(0, 0, 0), fist, 0.17, 0.17, RED_DARK))
	local leftMitt = mitt(fist)
	leftMitt.rotation.z = -0.6
	armLeft:add(leftMitt)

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

			-- Secondary parts lag behind: the stalk, the tank.
			stem.rotation.z = math.sin(time * freq * 0.5 + 1) * (if moving then 0.32 else 0.09)
			stem.rotation.x = math.sin(time * freq * 0.5) * (if moving then 0.22 else 0.05)
			tank.rotation.x = if moving then -math.cos(time * freq) * 0.07 else 0
			armLeft.rotation.z = math.sin(time * (if moving then 12 else 7)) * (if moving then 0.25 else 0.12)

			-- Smoke leaking from the mouth: each puff rises, swells and vanishes.
			for n, puff in puffs do
				local i = n - 1
				local u = (time * 0.6 + i / 3 + 0.15) % 1
				puff.position:set(
					mouthPos.x + 0.2 + 0.3 * u + math.sin(u * 6 + i) * 0.02,
					mouthPos.y + u * 0.22,
					mouthPos.z + 0.08 + u * 0.14
				)
				puff.scale:setScalar(math.max(0.01, math.sin(u * math.pi) * (0.6 + u * 0.9)))
				puff.rotation:set(u * 2, u * 3 + i, 0)
			end

			local firing = attackAge < 0.25
			local kick = if firing then 1 - attackAge / 0.25 else 0
			-- Cheeks pulse while holding the fire in, and deflate when it goes out.
			local puffed = if firing then 1 - kick * 0.3 else 1 + math.sin(time * 5) * (if moving then 0.08 else 0.18)
			cheeks[1].scale:setScalar(puffed)
			cheeks[2].scale:setScalar(if firing then puffed else 1 + math.sin(time * 5 + 0.9) * (if moving then 0.08 else 0.18))

			-- The gun kicks back and up, and the pilot flame flares.
			weapon.position.z = SHOULDER.z - kick * 0.12
			weapon.rotation.x = if firing then -kick * 0.28 elseif moving then phase * 0.07 else 0
			torso.rotation.x = -kick * 0.14
			local flicker = 1 + math.sin(time * 19) * 0.12 + math.sin(time * 31 + 2) * 0.08
			pilot.scale:set(1 + kick * 1.3, 1 + kick * 1.3, flicker + kick * 2.2)
			pilot.rotation.z = time * 9
		end,
	}
end
