--!nocheck
-- Milho Pipoqueiro, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/corn-popper.ts).
--
-- A cocky corn cob: a tall yellow block head ribbed with rows of kernels, a red headband with its
-- ends flying, popcorn popping out of the top and green husk leaves around the neck; a green shirt,
-- striped legs, a red-and-white popcorn hopper on the back feeding a popcorn gatling with a flower
-- badge. The cob glows red and shakes as it overheats; it rolls as a giant popcorn ball in its super.
--
-- Rig contract (skins and animate use these): "body", "torso" (origin at the hips), "head" (origin at
-- the bottom of the cob), "face", "headband", "hair" (the popcorn on top), "husk", "tank", "weapon",
-- "barrels", plus the color constants below. Every part painted KERNEL glows when hot; a skin's
-- recolor of KERNEL becomes the resting color.
return function(G, P)
	local KERNEL = 0xffe14a -- kernel rows and the tip of the cob (they glow when hot)
	local KERNEL_DARK = 0xf0b400 -- the cob between the rows
	local HUSK = 0x7cc142
	local HUSK_DARK = 0x4f9a2c
	local SHIRT = 0x8bc34a
	local POPCORN = 0xfff3d6
	local POPCORN_SHADE = 0xf3d98b
	local BAND = 0xe53935 -- headband
	local BAND_DARK = 0xb71c1c -- its knot and ends
	local STRIPE_RED = 0xf44336 -- hopper and gatling
	local STRIPE_WHITE = 0xfafafa
	local STEEL = 0xb7c0cc -- barrels
	local STEEL_DARK = 0x3a3f45 -- grip, plates
	local FLOWER = 0xff7043 -- badge on the gatling
	local LEG = 0x2f3237
	local LEG_BAND = 0xf2b705
	local GLOVE = 0x8d5a3b
	local BOOT = 0x5d4037
	local SOLE = 0x3e2a22
	local BELT = 0x6b4423
	local BUCKLE = 0xd9a441
	local HOSE = 0x455a64
	local HOT = 0xff3d00

	-- Proportions (model units; 3 studs each in game). Feet on y = 0, front +Z.
	local HIP = 0.6
	local CHEST_W, CHEST_H, CHEST_D = 0.66, 0.46, 0.46
	local COB_W, COB_H, COB_D = 0.72, 1.0, 0.66
	local WEAPON_Z = 0.45

	-- Linear blend of two hex colors.
	local function lerpHex(a, b, t)
		local ar, ag, ab = bit32.rshift(a, 16) % 256, bit32.rshift(a, 8) % 256, a % 256
		local br, bg, bb = bit32.rshift(b, 16) % 256, bit32.rshift(b, 8) % 256, b % 256
		local r = math.floor(ar + (br - ar) * t + 0.5)
		local g = math.floor(ag + (bg - ag) * t + 0.5)
		local bl = math.floor(ab + (bb - ab) * t + 0.5)
		return r * 65536 + g * 256 + bl
	end

	local function box(w, h, d, color, x, y, z)
		local m = G.part(G.box(w, h, d), color, { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	-- Popcorn puff: a few chunky cubes, turned every which way.
	local function popcornPuff(size)
		local g = G.group()
		for _, b in { { 0, 0, 0, 1 }, { 0.6, 0.3, 0.1, 0.75 }, { -0.5, 0.35, -0.2, 0.7 } } do
			local x, y, z, r = b[1], b[2], b[3], b[4]
			local cube = box(size * r * 1.5, size * r * 1.4, size * r * 1.5, if r < 0.8 then POPCORN_SHADE else POPCORN, x * size, y * size, z * size)
			cube.rotation:set(x * 1.3, z * 2 + 0.4, y)
			g:add(cube)
		end
		return g
	end

	local root = G.group("corn-popper")

	local body = G.group("body")
	root:add(body)

	-- Striped legs in chunky boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local leg = P.blockLeg(HIP, 0.22, LEG, BOOT, { bootHeight = 0.22, bootWidth = 0.28, bootLength = 0.4, soleColor = SOLE, cuffColor = LEG_BAND })
		leg.position:set(side * 0.17, HIP, 0)
		body:add(leg)
		table.insert(legs, leg)
	end

	local torso = G.group("torso")
	torso.position.y = HIP
	body:add(torso)
	torso:add(box(CHEST_W, CHEST_H, CHEST_D, SHIRT, 0, CHEST_H / 2 - 0.02))
	local belt = P.belt(CHEST_W, CHEST_D, 0.1, BELT, { buckleColor = BUCKLE })
	belt.position.y = 0.04
	torso:add(belt)

	-- The cob: a darker core ribbed with rows of kernels, a rounded tip on top.
	local head = G.group("head")
	head.position.y = CHEST_H - 0.04
	torso:add(head)
	local cob = {}
	head:add(box(COB_W - 0.06, COB_H, COB_D - 0.06, KERNEL_DARK, 0, COB_H / 2))
	for row = 0, 4 do
		local m = box(COB_W, 0.15, COB_D, KERNEL, 0, 0.1 + row * 0.2)
		head:add(m)
		table.insert(cob, m)
	end
	for _, tip in { { COB_W - 0.14, 0.12, COB_D - 0.14, COB_H + 0.04 }, { COB_W - 0.34, 0.1, COB_D - 0.32, COB_H + 0.14 } } do
		local m = box(tip[1], tip[2], tip[3], KERNEL, 0, tip[4])
		head:add(m)
		table.insert(cob, m)
	end

	-- Grooves between the kernel columns: dark strips down the sides, the back and the front corners.
	for _, g in { { 1, -0.11 }, { 1, 0.11 }, { -1, -0.11 }, { -1, 0.11 } } do
		head:add(box(0.02, 0.96, 0.045, KERNEL_DARK, g[1] * (COB_W / 2 + 0.005), 0.49, g[2]))
	end
	for _, g in { { -0.12, -1 }, { 0.12, -1 }, { -0.3, 1 }, { 0.3, 1 } } do
		head:add(box(0.045, 0.96, 0.02, KERNEL_DARK, g[1], 0.49, g[2] * (COB_D / 2 + 0.005)))
	end

	local face = P.faceKit({ width = 0.34, eye = 0.17, mood = "angry", mouth = "grin", mouthY = -0.2 })
	face.position:set(0, 0.42, COB_D / 2)
	head:add(face)

	-- Red headband, knotted at the back with two ends flying.
	local headband = G.group("headband")
	headband.position.y = 0.7
	head:add(headband)
	headband:add(box(COB_W + 0.05, 0.13, COB_D + 0.05, BAND), box(0.16, 0.14, 0.1, BAND_DARK, 0.08, 0, -COB_D / 2 - 0.05))
	local tails = G.group()
	tails.position:set(0.1, 0, -COB_D / 2 - 0.08)
	headband:add(tails)
	for _, t in { { 0.25, 0.42 }, { -0.15, 0.34 } } do
		local tail = P.blockLimb(G.v3(0, 0, 0), G.v3(0.12 + t[1] * 0.4, t[1] * 0.3 - 0.06, -t[2]), 0.11, 0.035, BAND_DARK)
		tails:add(tail)
	end

	-- Husk leaves around the neck, peeling out (none in front: the face stays clear).
	local husk = G.group("husk")
	head:add(husk)
	for _, entry in { { -1.35, 0.5, HUSK }, { 1.35, 0.55, HUSK_DARK }, { 2.4, 0.45, HUSK }, { -2.45, 0.5, HUSK_DARK }, { math.pi, 0.4, HUSK } } do
		local a, tilt = entry[1], entry[2]
		local leaf = P.blockLeaf(0.2, 0.5, entry[3], 0.06)
		local yaw = G.group()
		yaw.position:set(math.sin(a) * COB_W * 0.42, -0.02, math.cos(a) * COB_D * 0.42)
		yaw.rotation.y = a
		leaf.rotation.x = tilt
		yaw:add(leaf)
		husk:add(yaw)
	end

	-- Popcorn popping out of the top.
	local hair = popcornPuff(0.12)
	hair.name = "hair"
	hair.position:set(-0.04, COB_H + 0.25, -0.04)
	head:add(hair)

	-- Popcorn hopper on the back: red and white stripes, a lid.
	local tank = G.group("tank")
	tank.position:set(0, 0.32, -0.38)
	torso:add(tank)
	for i = 0, 3 do
		tank:add(box(0.38, 0.12, 0.28, if i % 2 ~= 0 then STRIPE_WHITE else STRIPE_RED, 0, -0.18 + i * 0.12))
	end
	tank:add(box(0.3, 0.07, 0.22, STRIPE_WHITE, 0, 0.21))
	local spill = popcornPuff(0.07)
	spill.position:set(0.02, 0.29, 0)
	tank:add(spill)

	-- Popcorn gatling held at the hip, pointing forward.
	local blaster = G.group("weapon")
	blaster.position:set(0.24, 0.24, WEAPON_Z)
	torso:add(blaster)
	blaster:add(box(0.28, 0.28, 0.38, STRIPE_RED, 0, 0, 0), box(0.12, 0.18, 0.1, STEEL_DARK, 0, -0.18, -0.08))
	-- Flower badge on the outer side.
	local badge = box(0.03, 0.2, 0.2, STRIPE_WHITE, 0.155, 0.01, 0.02)
	badge:add(box(0.02, 0.12, 0.05, FLOWER, 0.015, 0, 0), box(0.02, 0.05, 0.12, FLOWER, 0.015, 0, 0))
	blaster:add(badge)
	local ammo = popcornPuff(0.07)
	ammo.position:set(0, 0.18, -0.06)
	blaster:add(ammo)
	local barrels = G.group("barrels")
	barrels.position.z = 0.2
	blaster:add(barrels)
	barrels:add(box(0.24, 0.24, 0.05, STEEL_DARK, 0, 0, 0.02), box(0.24, 0.24, 0.05, STEEL_DARK, 0, 0, 0.3))
	for _, xy in { { -0.065, -0.065 }, { 0.065, -0.065 }, { -0.065, 0.065 }, { 0.065, 0.065 } } do
		barrels:add(box(0.075, 0.075, 0.44, STEEL, xy[1], xy[2], 0.2))
	end

	-- Hose from the hopper to the gatling.
	torso:add(P.blockLimb(G.v3(0.2, 0.3, -0.38), G.v3(0.4, 0.28, 0.2), 0.06, 0.06, HOSE))

	-- Arms: green sleeves, leather gloves on the grip and under the barrels.
	local function arm(shoulder, elbow, hand)
		torso:add(P.blockLimb(shoulder, elbow, 0.16, 0.16, SHIRT))
		torso:add(P.blockLimb(elbow, hand, 0.15, 0.15, HUSK_DARK))
		local glove = P.blockHand(0.16, GLOVE)
		glove.position:copy(hand)
		torso:add(glove)
	end
	arm(G.v3(0.4, 0.4, 0), G.v3(0.44, 0.16, 0.1), G.v3(0.26, 0.08, 0.38))
	arm(G.v3(-0.4, 0.4, 0), G.v3(-0.36, 0.14, 0.22), G.v3(0.1, 0.16, 0.6))

	-- Super form: a giant popcorn ball with eyes.
	local ballForm = G.group()
	ballForm.visible = false
	root:add(ballForm)
	local ballCore = G.group()
	ballCore.position.y = 0.8
	ballForm:add(ballCore)
	ballCore:add(box(1.15, 1.15, 1.15, POPCORN), box(0.95, 1.35, 0.95, POPCORN_SHADE))
	for i = 0, 5 do
		local puff = popcornPuff(0.16)
		local a = i * 2.4
		local yv = math.cos(i * 1.3)
		puff.position:set(math.cos(a) * 0.62 * math.sqrt(1 - yv * yv), yv * 0.62, math.sin(a) * 0.62 * math.sqrt(1 - yv * yv))
		ballCore:add(puff)
	end
	local ballEyes = P.faceKit({ width = 0.36, eye = 0.2, mood = "angry", mouth = "none" })
	ballEyes.position:set(0, 0.95, 0.6)
	ballForm:add(ballEyes)

	-- The resting color is whatever the kernels are painted with when we did not paint them ourselves,
	-- so a skin's recolor becomes the new base.
	local baseColor = KERNEL
	local lastPainted = KERNEL

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge, dashing, heat = state.time, state.moving, state.attackAge, state.dashing, state.heat or 0
			body.visible = not dashing
			ballForm.visible = dashing
			if dashing then
				ballCore.rotation.x = time * 14
				ballForm.position.y = math.abs(math.sin(time * 12)) * 0.15
				return
			end

			local freq = if moving then 10 else 2.4
			local phase = math.sin(time * freq)
			body.position.y = if moving then math.abs(phase) * 0.1 else 0
			legs[1].rotation.x = if moving then phase * 0.6 else 0
			legs[2].rotation.x = if moving then -phase * 0.6 else 0
			local breathe = 1 + math.sin(time * 2.4) * 0.02
			torso.scale:set(1, breathe, 1)
			hair.rotation.y = math.sin(time * freq * 0.5) * 0.15
			tails.rotation.y = math.sin(time * freq * 0.5 + 1) * (if moving then 0.3 else 0.1)
			tails.rotation.x = if moving then -0.3 else 0

			-- Heat: the kernels glow red and the whole cob rattles.
			if cob[1].color ~= lastPainted then
				baseColor = cob[1].color
			end
			local color = lerpHex(baseColor, HOT, math.max(0, heat - 0.3) / 0.7)
			if color ~= cob[1].color then
				for _, m in cob do
					m:setColor(color)
				end
			end
			lastPainted = color
			local shake = if heat > 0.6 then (heat - 0.6) * 0.12 else 0
			torso.position.x = math.sin(time * 70) * shake
			torso.rotation.z = math.sin(time * 55) * shake

			-- Recoil on each burst, and the barrels spin while it fires.
			blaster.position.z = if attackAge < 0.15 then WEAPON_Z - (1 - attackAge / 0.15) * 0.12 else WEAPON_Z
			barrels.rotation.z = if attackAge < 0.5 then time * 25 else 0
		end,
	}
end
