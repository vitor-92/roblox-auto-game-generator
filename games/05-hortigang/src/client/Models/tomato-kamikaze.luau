--!nocheck
-- Port of packages/client/src/models/tomato-kamikaze.ts
--
-- Tomate Kamikaze: angry round tomato with a lit bomb fuse on its head, a belt
-- of dynamite and a big shouting mouth. After its super it becomes a puddle of
-- sauce with eyes.
return function(G, P)
	local PALETTE = G.PALETTE

	local RED = 0xe53935
	local RED_DARK = 0xb71c1c
	local LEAF = PALETTE.leaf500
	local LEAF_DARK = 0x2e7d32
	local FUSE = 0x5d4037
	local SPARK = PALETTE.superGold
	local DYNAMITE = 0xc62828
	local BUCKLE = PALETTE.superGold
	local BOOT = 0x5d4037
	local TONGUE = 0xff8a80
	local MOUTH = 0x3e0d0d
	local SAUCE = 0xd32f2f

	local BODY_Y = 0.95
	local BODY_R = 0.58

	local root = G.group("tomato-kamikaze")

	-- Named groups are what skins hang their extra parts on (Skins/tomato-kamikaze.luau).
	local body = G.group("body")
	root:add(body)

	-- Legs.
	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.leg(0.5, 0.07, RED_DARK, BOOT)
		l.position:set(side * 0.2, 0.5, 0)
		body:add(l)
		table.insert(legs, l)
	end

	-- Round body, slightly squashed and lumpy.
	local torso = G.group("torso")
	torso.position.y = BODY_Y
	body:add(torso)
	local ball = G.part(G.sphere(BODY_R), RED)
	ball.scale:set(1.05, 0.92, 1)
	torso:add(ball)
	local lump = G.part(G.sphere(BODY_R * 0.5), RED)
	lump.position:set(-0.3, 0.22, -0.18)
	torso:add(lump)

	-- Calyx star and stem on top.
	local crown = G.group("crown")
	crown.position.y = BODY_R * 0.88
	torso:add(crown)
	for i = 0, 4 do
		local leaf = G.part(G.cone(0.09, 0.42, 4):translate(0, 0.21, 0), if i % 2 ~= 0 then LEAF_DARK else LEAF, { flat = true })
		local a = (i / 5) * math.pi * 2
		leaf.rotation:set(math.sin(a) * 1.25, 0, -math.cos(a) * 1.25)
		crown:add(leaf)
	end
	local stem = G.part(G.cylinder(0.05, 0.06, 0.16, 6), LEAF_DARK)
	stem.position.y = 0.08
	crown:add(stem)

	-- Bomb fuse with a spark, curling out of the stem.
	local fuse = G.group()
	fuse.position:set(0.05, 0.15, 0)
	crown:add(fuse)
	fuse:add(P.limb(G.v3(0, 0, 0), G.v3(0.12, 0.25, 0.02), 0.025, FUSE))
	fuse:add(P.limb(G.v3(0.12, 0.25, 0.02), G.v3(0.05, 0.42, 0.05), 0.025, FUSE))
	local spark = G.part(G.octahedron(0.12), SPARK, { flat = true })
	spark.position:set(0.05, 0.47, 0.05)
	fuse:add(spark)

	-- Face: angry eyes, big open mouth with tongue and teeth.
	local face = G.group("face")
	face.position.z = BODY_R * 0.86
	torso:add(face)
	local leftEye = P.eye(0.13)
	leftEye.position:set(-0.19, 0.16, 0)
	face:add(leftEye)
	local rightEye = P.eye(0.15)
	rightEye.position:set(0.19, 0.17, 0)
	face:add(rightEye)
	local lb = P.brow(0.26, -0.5)
	lb.position:set(-0.19, 0.33, 0.08)
	face:add(lb)
	local rb = P.brow(0.28, 0.5)
	rb.position:set(0.19, 0.35, 0.08)
	face:add(rb)
	-- TS: lower hemisphere (SphereGeometry thetaStart PI/2, thetaLength PI/2). Scene3 has no
	-- partial spheres: a half-height ellipsoid below y = 0 stands in for the bowl.
	local mouth = G.part(G.sphere(0.2):scale(1, 0.5, 1):translate(0, -0.1, 0), MOUTH)
	mouth.rotation.x = math.pi / 2 + 0.25
	mouth.scale:set(1.3, 1, 0.7)
	mouth.position:set(0, -0.14, 0.02)
	face:add(mouth)
	local topTeeth = P.teeth(0.36, 0.07, 4)
	topTeeth.position:set(0, -0.08, 0.1)
	face:add(topTeeth)
	local tongue = G.part(G.sphere(0.1), TONGUE)
	tongue.scale:set(1, 0.5, 1.3)
	tongue.position:set(0.04, -0.27, 0.12)
	face:add(tongue)

	-- Dynamite belt with a gold buckle.
	local belt = G.group("belt")
	belt.position.y = -0.3
	torso:add(belt)
	local strap = G.part(G.torus(BODY_R * 0.92, 0.04, 6, 20), 0x6d4c41)
	strap.rotation.x = math.pi / 2
	belt:add(strap)
	-- Sticks lie along the belt (horizontal), in pairs on each hip.
	for _, entry in { { -0.75, 0.05 }, { -0.75, -0.08 }, { 0.75, 0.05 }, { 0.75, -0.08 } } do
		local a, dy = entry[1], entry[2]
		local stick = G.part(G.cylinder(0.05, 0.05, 0.24, 8), DYNAMITE)
		stick.position:set(math.sin(a) * BODY_R * 0.98, dy, math.cos(a) * BODY_R * 0.98)
		stick.rotation:set(0, a, math.pi / 2)
		belt:add(stick)
		local tip = G.part(G.cylinder(0.052, 0.052, 0.03, 8), 0xfff3d6)
		tip.position:copy(stick.position):add(G.v3(math.cos(a) * 0.12, 0, -math.sin(a) * 0.12))
		tip.rotation:copy(stick.rotation)
		belt:add(tip)
	end
	local buckle = G.part(G.box(0.18, 0.14, 0.05), BUCKLE, { flat = true })
	buckle.position:set(0, 0, BODY_R * 0.97)
	belt:add(buckle)

	-- Arms with fists pumped up.
	local arms = {}
	for _, side in { -1, 1 } do
		local arm = G.group(if side < 0 then "arm-left" else "arm-right")
		arm.position:set(side * BODY_R * 0.9, 0.02, 0)
		arm:add(P.limb(G.v3(0, 0, 0), G.v3(side * 0.28, 0.3, 0.05), 0.05, RED_DARK))
		local fist = G.part(G.dodecahedron(0.12), RED_DARK, { flat = true })
		fist.position:set(side * 0.3, 0.36, 0.05)
		arm:add(fist)
		torso:add(arm)
		table.insert(arms, arm)
	end

	-- Sauce form: a wobbly puddle with eyes.
	local sauce = G.group("sauce")
	sauce.visible = false
	root:add(sauce)
	local puddle = G.part(G.cylinder(0.85, 0.95, 0.12, 16), SAUCE)
	puddle.position.y = 0.06
	sauce:add(puddle)
	local blobs = {}
	for i = 0, 4 do
		local a = (i / 5) * math.pi * 2 + 0.4
		local blob = G.part(G.sphere(0.28), SAUCE)
		blob.scale.y = 0.4
		blob.position:set(math.cos(a) * 0.6, 0.1, math.sin(a) * 0.55)
		sauce:add(blob)
		table.insert(blobs, blob)
	end
	local sauceEyes = G.group()
	sauceEyes.position:set(0, 0.2, 0.25)
	sauce:add(sauceEyes)
	local se1 = P.eye(0.11)
	se1.position.x = -0.13
	local se2 = P.eye(0.09)
	se2.position.x = 0.13
	sauceEyes:add(se1, se2)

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
					local i = idx - 1 -- TS forEach index (0-based)
					b.position.y = 0.1 + math.abs(math.sin(time * 4 + i)) * 0.06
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
			arms[1].rotation.z = math.sin(time * 6) * 0.2
			arms[2].rotation.z = -math.sin(time * 6 + 1) * 0.2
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
