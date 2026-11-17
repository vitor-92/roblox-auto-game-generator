--!nocheck
-- Tomate Kamikaze, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/tomato-kamikaze.ts).
--
-- A hot-headed tomato brawler: a huge, rounded red block head with a leafy calyx and a lit bomb
-- fuse curling out of the stalk, angry brows and a toothy grin; a short red body in a belt of
-- dynamite, and big boxing fists held up in front. After his super he is a puddle of sauce with eyes.
--
-- Rig contract (skins and animate use these): "body", "torso" (origin at the hips; squashes and
-- leans from there), "head", "face", "crown", "fuse", "belt", "arm-left", "arm-right" (fists up
-- in front), "sauce", plus the color constants below.
return function(G, P)
	local RED = 0xf2382c -- head
	local RED_DARK = 0xc62020 -- body, arms, legs
	local GLOVE = 0xe53935 -- the big fists
	local CUFF = 0x4e342e
	local LEAF = 0x5cbf3a
	local LEAF_DARK = 0x3a8a2c -- stalk, every other sepal
	local FUSE = 0x4a2f1f
	local SPARK = 0xffb300
	local SPARK_CORE = 0xfff176
	local STRAP = 0x6b4423 -- dynamite belt
	local DYNAMITE = 0xff5a3c
	local CAP = 0xfff3d6 -- ends of the sticks
	local BUCKLE = 0xd9a441
	local BOOT = 0x5d4037
	local SOLE = 0x3e2a22
	local SAUCE = 0xd32f2f
	local SAUCE_DARK = 0xb71c1c

	-- Proportions (model units; 3 studs each in game). Feet on y = 0, front +Z.
	local HIP = 0.5
	local HEAD_Y = 0.34 -- bottom of the head, in torso space (torso origin = hips)
	local HEAD_W, HEAD_H, HEAD_D = 1.0, 0.78, 0.88

	local function box(w, h, d, color, x, y, z)
		local m = G.part(G.box(w, h, d), color, { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	local root = G.group("tomato-kamikaze")

	local body = G.group("body")
	root:add(body)

	-- Short thick legs in chunky boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local leg = P.blockLeg(HIP, 0.22, RED_DARK, BOOT, { bootHeight = 0.2, bootWidth = 0.28, bootLength = 0.38, soleColor = SOLE })
		leg.position:set(side * 0.18, HIP, 0)
		body:add(leg)
		table.insert(legs, leg)
	end

	-- Everything above the hips squashes, stretches and headbutts together.
	local torso = G.group("torso")
	torso.position.y = HIP
	body:add(torso)
	torso:add(box(0.62, 0.42, 0.48, RED_DARK, 0, 0.17, 0))

	-- Dynamite belt: a leather strap with a gold buckle and two pairs of sticks on the front.
	local belt = G.group("belt")
	belt.position.y = 0.06
	torso:add(belt)
	belt:add(box(0.68, 0.11, 0.54, STRAP), box(0.12, 0.1, 0.04, BUCKLE, 0, 0, 0.28))
	for _, x in { -0.27, -0.17, 0.17, 0.27 } do
		local stick = box(0.08, 0.26, 0.08, DYNAMITE, x, 0.04, 0.29)
		stick:add(box(0.085, 0.05, 0.085, CAP, 0, 0.12, 0))
		belt:add(stick)
	end

	-- Head: a rounded red block (three boxes give it bevelled edges).
	local head = G.group("head")
	head.position.y = HEAD_Y
	torso:add(head)
	head:add(
		box(HEAD_W, HEAD_H, HEAD_D, RED, 0, HEAD_H / 2),
		box(HEAD_W + 0.1, HEAD_H - 0.22, HEAD_D - 0.1, RED, 0, HEAD_H / 2),
		box(HEAD_W - 0.18, HEAD_H + 0.1, HEAD_D - 0.14, RED, 0, HEAD_H / 2 + 0.03)
	)
	local face = P.faceKit({ width = 0.42, eye = 0.2, mood = "angry", mouth = "grin", mouthY = -0.21, browTilt = 0.4 })
	face.position:set(0, 0.43, HEAD_D / 2)
	head:add(face)

	-- Calyx: a star of flat leaves and the stalk, on top.
	local crown = G.group("crown")
	crown.position:set(0, HEAD_H + 0.07, -0.04)
	head:add(crown)
	for i = 0, 4 do
		local a = (i / 5) * math.pi * 2 + 0.3
		local leaf = P.blockLeaf(0.22, 0.44, if i % 2 ~= 0 then LEAF_DARK else LEAF, 0.07)
		leaf.rotation:set(math.cos(a) * 1.1, 0, -math.sin(a) * 1.1)
		crown:add(leaf)
	end
	crown:add(box(0.12, 0.16, 0.12, LEAF_DARK, 0, 0.06, 0))

	-- Bomb fuse curling out of the stalk, with a spark at the end.
	local fuse = G.group("fuse")
	fuse.position:set(0, 0.12, 0)
	crown:add(fuse)
	local f1, f2, f3 = G.v3(0, 0, 0), G.v3(0.1, 0.16, -0.02), G.v3(0.04, 0.32, -0.04)
	fuse:add(P.blockLimb(f1, f2, 0.05, 0.05, FUSE), P.blockLimb(f2, f3, 0.05, 0.05, FUSE))
	local spark = G.group()
	spark.position:set(0.04, 0.37, -0.04)
	spark:add(G.part(G.octahedron(0.13), SPARK, { flat = true }), G.part(G.box(0.07, 0.07, 0.07), SPARK_CORE, { flat = true }))
	fuse:add(spark)

	-- Arms up in a boxer's guard: big fists in front of the body, under the face.
	local arms = {}
	local GUARD_X, GUARD_Z = -1.25, 0.35
	for _, side in { -1, 1 } do
		local arm = P.blockArm(0.3, 0.17, RED_DARK, GLOVE, 0.3, { name = if side < 0 then "arm-left" else "arm-right", cuffColor = CUFF })
		arm.position:set(side * 0.4, 0.3, 0.02)
		arm.rotation:set(GUARD_X, 0, side * GUARD_Z)
		torso:add(arm)
		table.insert(arms, arm)
	end

	-- Sauce form: a wobbly puddle with eyes.
	local sauce = G.group("sauce")
	sauce.visible = false
	root:add(sauce)
	local puddle = G.group()
	puddle:add(box(1.7, 0.1, 1.2, SAUCE, 0, 0.05), box(1.2, 0.1, 1.7, SAUCE, 0, 0.05))
	sauce:add(puddle)
	local blobs = {}
	for i = 0, 4 do
		local a = (i / 5) * math.pi * 2 + 0.4
		local blob = box(0.42, 0.14, 0.42, if i % 2 == 0 then SAUCE else SAUCE_DARK, math.cos(a) * 0.6, 0.1, math.sin(a) * 0.55)
		blob.rotation.y = a
		sauce:add(blob)
		table.insert(blobs, blob)
	end
	local sauceEyes = G.group()
	sauceEyes.position:set(0, 0.2, 0.25)
	sauce:add(sauceEyes)
	local eyes = P.faceKit({ width = 0.3, eye = 0.15, mood = "happy", mouth = "none" })
	eyes.rotation.x = -0.5
	sauceEyes:add(eyes)

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge, dashing = state.time, state.moving, state.attackAge, state.dashing
			local isSauce = state.form == "sauce"
			body.visible = not isSauce
			sauce.visible = isSauce
			if isSauce then
				-- Puddle ripples and the eyes bob.
				puddle.scale:set(1 + math.sin(time * 5) * 0.06, 1, 1 + math.cos(time * 4) * 0.06)
				for idx, b in blobs do
					b.position.y = 0.1 + math.abs(math.sin(time * 4 + idx - 1)) * 0.06
				end
				sauceEyes.position.y = 0.2 + math.sin(time * 3) * 0.04
				return
			end

			-- Bouncy run, stretched forward while dashing.
			local freq = if moving then 13 else 3
			local phase = math.sin(time * freq)
			body.position.y = if moving then math.abs(phase) * 0.16 else 0
			local squash = if moving then 1 + (math.abs(phase) - 0.5) * 0.18 else 1 + math.sin(time * 3) * 0.03
			torso.scale:set(1 / math.sqrt(squash), squash, 1 / math.sqrt(squash))
			legs[1].rotation.x = if moving then phase * 0.8 else 0
			legs[2].rotation.x = if moving then -phase * 0.8 else 0
			-- Fists bob in the guard like a boxer's.
			arms[1].rotation.x = GUARD_X + math.sin(time * 6) * 0.15
			arms[2].rotation.x = GUARD_X + math.sin(time * 6 + 1) * 0.15
			spark.scale:setScalar(0.8 + math.abs(math.sin(time * 20)) * 0.5)
			spark.rotation.y = time * 8

			if dashing then
				torso.scale:set(0.85, 0.9, 1.35)
				torso.rotation.x = 0.4
				spark.scale:setScalar(1.6 + math.abs(math.sin(time * 30)) * 0.8)
			elseif attackAge < 0.25 then
				-- Headbutt: lean forward hard, then snap back.
				torso.rotation.x = math.sin((attackAge / 0.25) * math.pi) * 0.7
			else
				torso.rotation.x = 0
			end
		end,
	}
end
