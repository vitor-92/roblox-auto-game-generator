--!nocheck
-- Port of packages/client/src/models/carrot-sniper.ts
--
-- Cenoura Sniper: lanky upside-down carrot on stick legs, red bandana, one
-- squinting eye, toothy grin and a rifle far too long for it.
return function(G, _P)
	local PALETTE = G.PALETTE

	local ORANGE = PALETTE.carrot500
	local ORANGE_DARK = 0xd96a0a
	local LEAF = PALETTE.leaf500
	local LEAF_DARK = 0x2e7d32
	local BANDANA = 0xd32f2f
	local GLOVE = 0x8d5a3b
	local BOOT = 0x5d4037
	local KNEE = 0x78909c
	local GUN = 0x6b7682
	local GUN_DARK = 0x3a3f45
	local SCOPE_GLASS = 0x4fc3f7
	local WHITE = 0xffffff
	local EYE_YELLOW = 0xffd54f
	local BLACK = PALETTE.outline

	-- Body cone: tip at BODY_BOTTOM, widest (BODY_RADIUS) at BODY_TOP.
	local BODY_BOTTOM = 0.78
	local BODY_TOP = 2.05
	local BODY_RADIUS = 0.42
	-- Surface radius of the carrot body at height y (for placing face parts).
	local function bodyRadiusAt(y)
		return (BODY_RADIUS * (y - BODY_BOTTOM)) / (BODY_TOP - BODY_BOTTOM)
	end

	local root = G.group("carrot-sniper")

	-- Named groups are what skins hang their extra parts on (Skins/carrot-sniper.luau).
	local body = G.group("body")
	root:add(body)

	-- Stick legs with knee pads and boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local leg = G.group()
		leg.position:set(side * 0.13, 0.86, 0)
		local shin = G.part(G.cylinder(0.05, 0.05, 0.72, 6), ORANGE_DARK)
		shin.position.y = -0.38
		leg:add(shin)
		local knee = G.part(G.sphere(0.075), KNEE)
		knee.position:set(0, -0.36, 0.03)
		leg:add(knee)
		local boot = G.part(G.box(0.2, 0.16, 0.32), BOOT, { flat = true })
		boot.position:set(0, -0.78, 0.06)
		leg:add(boot)
		body:add(leg)
		table.insert(legs, leg)
	end

	-- Carrot body with ridges, slightly tilted (broken on purpose).
	local torso = G.group("torso")
	torso.rotation.z = 0.08
	body:add(torso)
	local cone = G.part(G.cone(BODY_RADIUS, BODY_TOP - BODY_BOTTOM, 10), ORANGE)
	cone.rotation.x = math.pi
	cone.position.y = (BODY_TOP + BODY_BOTTOM) / 2
	torso:add(cone)
	for _, y in { 1.2, 1.45 } do
		local ridge = G.part(G.torus(bodyRadiusAt(y) + 0.005, 0.02, 5, 14), ORANGE_DARK)
		ridge.rotation.x = math.pi / 2
		ridge.position.y = y
		torso:add(ridge)
	end

	-- Red bandana with two tails flapping behind.
	local bandana = G.part(G.cylinder(BODY_RADIUS + 0.02, bodyRadiusAt(1.85) + 0.03, 0.16, 12), BANDANA)
	bandana.position.y = 1.94
	torso:add(bandana)
	local tails = {}
	for _, side in { -1, 1 } do
		local tail = G.part(G.box(0.1, 0.32, 0.03):translate(0, -0.16, 0), BANDANA)
		tail.position:set(side * 0.08, 1.92, -0.42)
		tail.rotation.z = side * 0.35
		torso:add(tail)
		table.insert(tails, tail)
	end

	-- Leafy hair: big clumps, one flopped over.
	local leaves = G.group()
	leaves.position.y = BODY_TOP
	torso:add(leaves)
	local function leaf(angleZ, angleX, length, color)
		local m = G.part(G.cone(0.11, length, 5):translate(0, length / 2, 0), color, { flat = true })
		m.rotation:set(angleX, 0, angleZ)
		leaves:add(m)
	end
	leaf(0, 0.1, 0.75, LEAF)
	leaf(-0.45, -0.15, 0.65, LEAF_DARK)
	leaf(0.5, 0.2, 0.62, LEAF)
	leaf(0.2, -0.45, 0.55, LEAF_DARK)
	leaf(-1.4, 0.3, 0.5, LEAF) -- The droopy one.

	-- Face: one wide eye, one squinting yellow eye under a heavy brow.
	local function faceZ(y)
		return bodyRadiusAt(y) - 0.02
	end
	local bigEye = G.part(G.sphere(0.13), WHITE)
	bigEye.position:set(-0.13, 1.72, faceZ(1.72))
	bigEye.scale.z = 0.7
	local bigPupil = G.part(G.sphere(0.06), BLACK)
	bigPupil.position:set(0.02, 0, 0.11)
	bigEye:add(bigPupil)
	bigEye.name = "eye-left"
	torso:add(bigEye)

	local squint = G.part(G.sphere(0.1), EYE_YELLOW)
	squint.position:set(0.15, 1.7, faceZ(1.7))
	squint.scale:set(1, 0.55, 0.7)
	local squintPupil = G.part(G.sphere(0.045), BLACK)
	squintPupil.position:set(-0.01, 0, 0.09)
	squint:add(squintPupil)
	squint.name = "eye-right"
	torso:add(squint)
	local brow = G.part(G.box(0.22, 0.05, 0.05), BLACK)
	brow.position:set(0.15, 1.8, faceZ(1.8) + 0.02)
	brow.rotation.z = 0.3
	brow.name = "brow"
	torso:add(brow)

	-- Toothy grin, wider on one side.
	local grin = G.part(G.box(0.3, 0.09, 0.06), WHITE)
	grin.position:set(0.02, 1.5, faceZ(1.5))
	grin.rotation.z = -0.12
	torso:add(grin)
	for _, x in { -0.06, 0.04, 0.12 } do
		local gap = G.part(G.box(0.01, 0.09, 0.07), BLACK)
		gap.position:set(x, 1.5 - x * 0.12, faceZ(1.5) + 0.005)
		torso:add(gap)
	end

	-- Rifle: long gray barrel, blue scope, blue muzzle. Held at chest height on the right.
	local rifle = G.group("weapon")
	rifle.position:set(0.32, 1.32, 0.2)
	torso:add(rifle)
	local stock = G.part(G.box(0.12, 0.18, 0.5), GUN_DARK, { flat = true })
	stock.position.z = -0.05
	rifle:add(stock)
	local barrel = G.part(G.cylinder(0.04, 0.04, 1.55, 8), GUN)
	barrel.rotation.x = math.pi / 2
	barrel.position.z = 0.95
	rifle:add(barrel)
	local muzzle = G.part(G.cylinder(0.07, 0.06, 0.14, 8), PALETTE.teamBlue)
	muzzle.rotation.x = math.pi / 2
	muzzle.position.z = 1.72
	rifle:add(muzzle)
	local scope = G.part(G.cylinder(0.055, 0.055, 0.42, 8), GUN_DARK)
	scope.rotation.x = math.pi / 2
	scope.position:set(0, 0.14, 0.22)
	rifle:add(scope)
	local lens = G.part(G.cylinder(0.05, 0.05, 0.02, 8), SCOPE_GLASS)
	lens.rotation.x = math.pi / 2
	lens.position:set(0, 0.14, 0.44)
	rifle:add(lens)

	-- Arms: thin sticks ending in big gloves that grab the rifle.
	local function arm(shoulder, hand)
		local dir = G.v3():subVectors(hand, shoulder)
		local stick = G.part(G.cylinder(0.035, 0.035, dir:length(), 6), ORANGE_DARK)
		stick.position:copy(shoulder):addScaledVector(dir, 0.5)
		stick:setRotationFromUnitVectors(G.v3(0, 1, 0), dir:normalize())
		torso:add(stick)
		local glove = G.part(G.dodecahedron(0.09), GLOVE, { flat = true })
		glove.position:copy(hand)
		torso:add(glove)
	end
	arm(G.v3(-0.28, 1.42, 0.05), G.v3(0.22, 1.3, 0.48))
	arm(G.v3(0.3, 1.45, 0), G.v3(0.36, 1.28, 0.05))

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge = state.time, state.moving, state.attackAge
			-- Springy hop when moving, gentle sway when idle.
			local freq = if moving then 11 else 2.5
			local phase = math.sin(time * freq)
			body.position.y = if moving then math.abs(phase) * 0.14 else math.abs(phase) * 0.02
			local stretch = 1 + (if moving then (math.abs(phase) - 0.5) * 0.12 else phase * 0.02)
			torso.scale:set(1 / math.sqrt(stretch), stretch, 1 / math.sqrt(stretch))
			legs[1].rotation.x = if moving then phase * 0.7 else 0
			legs[2].rotation.x = if moving then -phase * 0.7 else 0
			leaves.rotation.z = math.sin(time * freq * 0.5 + 1) * (if moving then 0.22 else 0.07)
			leaves.rotation.x = math.sin(time * freq * 0.5) * (if moving then 0.12 else 0.03)
			for i, tail in tails do
				local idx = i - 1 -- TS entries() index (0-based)
				tail.rotation.x = 0.4 + math.sin(time * (if moving then 14 else 4) + idx) * (if moving then 0.5 else 0.15)
			end

			-- Rifle kick on fire: snaps back and up, then settles.
			if attackAge < 0.3 then
				local k = 1 - attackAge / 0.3
				rifle.position.z = 0.2 - k * 0.18
				rifle.rotation.x = -k * 0.35
				torso.rotation.x = -k * 0.12
			else
				rifle.position.z = 0.2
				rifle.rotation.x = if moving then math.sin(time * freq) * 0.06 else 0
				torso.rotation.x = 0
			end
		end,
	}
end
