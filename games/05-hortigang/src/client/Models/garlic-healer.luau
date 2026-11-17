--!nocheck
-- Alho Curandeiro, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/garlic-healer.ts).
--
-- The kind healer everybody wants around and nobody wants too close: a wide white garlic-bulb
-- block head with clove grooves, a pointed straw tip with a dry curl, happy closed eyes, rosy cheeks
-- and a gap-toothed open smile; a blue scarf, a white tunic with a satchel of cloves marked with a
-- green cross, green boots, a leafy healing staff in the left hand and a clove ready to throw in
-- the right. Paper skin peels off the back of the head. His super is his breath: a green cloud
-- all around him ('aura', shown while `spinning`).
--
-- Rig contract (skins and animate use these): "body", "torso" (origin at the hips), "head" (origin
-- at the bottom of the bulb), "bulb", "grooves", "neck", "stem", "peel", "peel-flap", "face",
-- "eye-left", "eye-right", "brow-left", "brow-right", "cheek-left", "cheek-right", "mouth", "scarf",
-- "strap", "bag-mount", "bag" (it swings), "bag-flap", "bag-patch", "bag-cross", "bag-cloves",
-- "arm-left", "staff", "arm-right", "clove", "leg-left", "leg-right", "aura", plus the color
-- constants below.
return function(G, P)
	local BULB = 0xfaf3e0
	local GROOVE = 0xe6d3a3
	local NECK = 0xd9c48f
	local TUFT = 0xb0935a
	local PEEL = 0xb39ddb
	local PEEL_DARK = 0x9a82cc
	local TUNIC = 0xf7f1e3
	local ARM = 0xf2ead6
	local LEG = 0xe8dfc8
	local GLOVE = 0xece3cc
	local CUFF = 0x8bc34a
	local BOOT = 0x6cbf3f
	local SOLE = 0x3e7d2a
	local EYE = 0x2b1d14 -- closed happy eyes
	local BROW = 0x8a6a4a
	local CHEEK = 0xf4a6a0
	local MOUTH = 0x4a1f1a
	local TOOTH = 0xfffdf5
	local TONGUE = 0xf07a80
	local SCARF = 0x2f6fd6
	local SCARF_DARK = 0x2458b8
	local BAG = 0xece4cf
	local BAG_FLAP = 0xd8ccae
	local STRAP = 0x6b4a2b
	local BUCKLE = 0xd9a441
	local PATCH = 0xfffaf0
	local CROSS = 0x4caf50 -- PALETTE.leaf500
	local CLOVE = 0xf5f0e1
	local CLOVE_TIP = 0xd7ccc8
	local CLOVE_STREAK = 0xb9a4df
	local STAFF = 0x8d5a3b
	local ORB = 0x7cdb4a
	local ORB_LIGHT = 0xc5f07a
	local BREATH = 0xd4e157
	local BREATH_LIGHT = 0xe6ee9c
	local BREATH_PUFF = 0xdce775

	-- Radius of the breath aura, the same as the super's radius in the sim (kits.ts).
	local BREATH_RADIUS = 3.2

	-- Proportions (model units; 3 studs each in game). Feet on y = 0, front +Z.
	local HIP = 0.42
	local LEAN = 0.05
	local HEAD_Y = 0.38 -- bottom of the bulb, in torso space (torso origin = hips)
	local BULB_W, BULB_D = 1.0, 0.88
	local FACE_Y = 0.36
	local FRONT = BULB_D / 2

	local function box(w, h, d, color, x, y, z)
		local m = G.part(G.box(w, h, d), color, { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	-- A garlic clove standing up, like the ones he throws.
	local function clove(size, streak)
		local g = G.group()
		g:add(box(0.15 * size, 0.2 * size, 0.13 * size, CLOVE), box(0.07 * size, 0.09 * size, 0.07 * size, CLOVE_TIP, 0, 0.14 * size, 0))
		if streak ~= false then
			g:add(box(0.02, 0.15 * size, 0.08 * size, CLOVE_STREAK, 0.075 * size, 0, 0))
		end
		return g
	end

	-- Glove with a green cuff, centered on the hand.
	local function mitt(at)
		local g = G.group()
		g.position:copy(at)
		g:add(P.blockHand(0.17, GLOVE), box(0.19, 0.07, 0.19, CUFF, 0, -0.09, 0))
		return g
	end

	local root = G.group("garlic-healer")

	local body = G.group("body")
	root:add(body)

	-- Short legs in green boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local leg = P.blockLeg(HIP, 0.22, LEG, BOOT, { name = if side < 0 then "leg-left" else "leg-right", bootHeight = 0.2, bootWidth = 0.28, bootLength = 0.38, soleColor = SOLE })
		leg.position:set(side * 0.18, HIP, 0.02)
		body:add(leg)
		table.insert(legs, leg)
	end

	-- Torso, leaning a little (broken on purpose).
	local torso = G.group("torso")
	torso.position.y = HIP
	torso.rotation.z = LEAN
	body:add(torso)
	torso:add(box(0.64, 0.42, 0.46, TUNIC, 0, 0.18))

	-- Belt, and the satchel strap over the right shoulder.
	torso:add(box(0.68, 0.09, 0.5, STRAP, 0, 0.03), box(0.1, 0.08, 0.04, BUCKLE, 0.08, 0.03, 0.26))
	local strap = P.blockLimb(G.v3(0.24, 0.4, 0.245), G.v3(-0.24, 0.06, 0.245), 0.08, 0.03, STRAP)
	strap.name = "strap"
	torso:add(strap)

	-- Satchel on the left hip with a green cross, cloves poking out.
	local bagMount = G.group("bag-mount")
	bagMount.position:set(-0.3, 0.1, 0.2)
	bagMount.rotation.y = -0.5
	torso:add(bagMount)
	local bagSwing = G.group("bag")
	bagMount:add(bagSwing)
	bagSwing:add(box(0.3, 0.26, 0.16, BAG, 0, -0.14, 0))
	local bagFlap = box(0.32, 0.09, 0.04, BAG_FLAP, 0, -0.04, 0.085)
	bagFlap.name = "bag-flap"
	local patch = box(0.15, 0.15, 0.02, PATCH, 0, -0.16, 0.085)
	patch.name = "bag-patch"
	local cross = G.group("bag-cross")
	cross.position:set(0, -0.16, 0.1)
	cross:add(box(0.11, 0.035, 0.02, CROSS), box(0.035, 0.11, 0.02, CROSS))
	bagSwing:add(bagFlap, patch, cross)
	local bagCloves = G.group("bag-cloves")
	bagSwing:add(bagCloves)
	for _, c in { { -0.08, 0.02, 0.3 }, { 0.06, 0.04, -0.25 } } do
		local cl = clove(0.8, false)
		cl.position:set(c[1], c[2], 0)
		cl.rotation.z = c[3]
		bagCloves:add(cl)
	end

	-- Blue scarf around the neck, its corner hanging on the chest.
	local scarf = G.group("scarf")
	scarf.position.y = 0.4
	torso:add(scarf)
	scarf:add(box(0.66, 0.1, 0.52, SCARF))
	local corner = box(0.24, 0.24, 0.04, SCARF, 0.04, -0.08, 0.26)
	corner.rotation.z = math.pi / 4
	scarf:add(corner, box(0.1, 0.09, 0.08, SCARF_DARK, 0.18, -0.01, 0.26))

	-- Head: the bulb, a wide block that narrows to a pointed straw tip.
	local head = G.group("head")
	head.position.y = HEAD_Y
	torso:add(head)
	local bulb = G.group("bulb")
	head:add(bulb)
	bulb:add(
		box(BULB_W - 0.16, 0.1, BULB_D - 0.16, BULB, 0, 0.03),
		box(BULB_W, 0.6, BULB_D, BULB, 0, 0.36),
		box(BULB_W + 0.1, 0.4, BULB_D - 0.12, BULB, 0, 0.36),
		box(BULB_W - 0.18, 0.16, BULB_D - 0.16, BULB, 0, 0.72),
		box(BULB_W - 0.48, 0.12, BULB_D - 0.44, BULB, 0, 0.86)
	)
	-- Grooves between the cloves, a shade darker, down the front corners, the sides and the back.
	local grooves = G.group("grooves")
	head:add(grooves)
	for _, x in { -0.34, 0.34, -0.14, 0.14 } do
		local z = if math.abs(x) > 0.3 then FRONT + 0.005 else -FRONT - 0.005
		grooves:add(box(0.04, 0.5, 0.02, GROOVE, x, 0.34, z))
	end
	for _, side in { -1, 1 } do
		grooves:add(box(0.02, 0.38, 0.04, GROOVE, side * (BULB_W / 2 + 0.055), 0.36, 0.1))
	end

	-- Dry straw neck and the curl on top that wobbles.
	local neck = box(0.24, 0.14, 0.22, NECK, 0, 0.98, 0)
	neck.name = "neck"
	head:add(neck)
	local stem = G.group("stem")
	stem.position.y = 1.05
	head:add(stem)
	local k1, k2, k3 = G.v3(0, 0, 0), G.v3(0.04, 0.14, 0), G.v3(0.16, 0.2, 0.03)
	stem:add(P.blockLimb(k1, k2, 0.1, 0.1, TUFT), P.blockLimb(k2, k3, 0.07, 0.07, TUFT), P.blockLimb(k1, G.v3(-0.12, 0.1, 0.04), 0.04, 0.04, NECK))

	-- Paper skin: a lilac patch stuck on the back, and two strips of it peeling off.
	local peel = G.group("peel")
	head:add(peel)
	peel:add(box(0.34, 0.3, 0.02, PEEL, -0.18, 0.4, -FRONT - 0.01))
	local flapBase = G.group("peel-flap")
	flapBase.position:set(-0.24, 0.54, -FRONT - 0.02)
	flapBase.rotation.y = math.pi + 0.3
	peel:add(flapBase)
	local flap = G.group()
	flap:add(box(0.2, 0.22, 0.02, PEEL, 0, 0.11, 0))
	local flapTip = G.group()
	flapTip.position.y = 0.22
	flapTip:add(box(0.14, 0.16, 0.02, PEEL_DARK, 0, 0.08, 0))
	flap:add(flapTip)
	flapBase:add(flap)
	local smallBase = G.group()
	smallBase.position:set(0.12, 0.62, -FRONT - 0.02)
	smallBase.rotation.y = math.pi - 0.3
	peel:add(smallBase)
	local smallFlap = G.group()
	smallFlap:add(box(0.12, 0.2, 0.02, PEEL_DARK, 0, 0.1, 0))
	smallBase:add(smallFlap)

	-- Face: happy closed eyes (^ ^), little raised brows, rosy cheeks, a gap-toothed open smile.
	local face = G.group("face")
	face.position:set(0, FACE_Y, FRONT)
	head:add(face)
	local eyes = {}
	for _, side in { -1, 1 } do
		local eye = G.group(if side < 0 then "eye-left" else "eye-right")
		eye.position:set(side * 0.19, 0.05, 0.02)
		for _, half in { -1, 1 } do
			local stroke = box(0.14, 0.055, 0.04, EYE, half * 0.052, 0, 0)
			stroke.rotation.z = -half * 0.6
			eye:add(stroke)
		end
		face:add(eye)
		table.insert(eyes, eye)
	end
	local brows = {}
	for _, side in { -1, 1 } do
		local brow = box(0.13, 0.035, 0.03, BROW, side * 0.2, 0.17, 0.02)
		brow.name = if side < 0 then "brow-left" else "brow-right"
		brow.rotation.z = -side * 0.2
		face:add(brow)
		table.insert(brows, brow)
	end
	local cheeks = {}
	for _, side in { -1, 1 } do
		local cheek = box(0.13, 0.07, 0.02, CHEEK, side * 0.31, -0.06, 0.01)
		cheek.name = if side < 0 then "cheek-left" else "cheek-right"
		face:add(cheek)
		table.insert(cheeks, cheek)
	end
	-- The smile hangs from its top edge, so it opens downward when he breathes out.
	local mouth = G.group("mouth")
	mouth.position:set(0.01, -0.07, 0.02)
	face:add(mouth)
	mouth:add(
		box(0.24, 0.13, 0.03, MOUTH, 0, -0.065, 0),
		box(0.07, 0.05, 0.02, TOOTH, -0.045, -0.025, 0.02),
		box(0.07, 0.06, 0.02, TOOTH, 0.045, -0.03, 0.02),
		box(0.12, 0.04, 0.02, TONGUE, 0.02, -0.105, 0.02)
	)

	-- Right arm: a clove held up, ready to throw. The whole arm pivots at the shoulder.
	local armRight = G.group("arm-right")
	armRight.position:set(0.38, 0.32, 0)
	torso:add(armRight)
	local handRight = G.v3(0.2, 0.18, 0.16)
	armRight:add(P.blockLimb(G.v3(0, 0, 0), handRight, 0.15, 0.15, ARM), mitt(handRight))
	local held = clove(1.1)
	held.name = "clove"
	held.position:set(handRight.x + 0.02, handRight.y + 0.2, handRight.z + 0.02)
	held.rotation:set(0.2, 0, -0.35)
	armRight:add(held)

	-- Left arm: holding the healing staff, a leafy green charm on top.
	local armLeft = G.group("arm-left")
	armLeft.position:set(-0.38, 0.32, 0)
	torso:add(armLeft)
	local handLeft = G.v3(-0.16, -0.16, 0.2)
	armLeft:add(P.blockLimb(G.v3(0, 0, 0), handLeft, 0.15, 0.15, ARM), mitt(handLeft))
	local staff = G.group("staff")
	staff.position:copy(handLeft)
	armLeft:add(staff)
	staff:add(box(0.07, 1.1, 0.07, STAFF, 0, 0.12, 0), box(0.11, 0.06, 0.11, BUCKLE, 0, 0.66, 0))
	local orb = box(0.2, 0.2, 0.08, ORB, 0, 0.84, 0)
	orb.rotation.z = math.pi / 4
	local leaf = box(0.06, 0.16, 0.03, ORB_LIGHT, 0, 0.84, 0.05)
	leaf.rotation.z = -0.3
	staff:add(orb, leaf)

	-- Garlic breath (the super): a low green cloud on the ground, as wide as the super reaches, and
	-- puffs drifting out of him. See-through. Hidden, and shrunk to nothing, until he breathes out.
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
		local puff = G.part(G.box(1.4, 1.4, 1.4), BREATH_PUFF, { transparency = 1 - 0.42, castShadow = false })
		aura:add(puff)
		table.insert(puffs, puff)
	end

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge, spinning = state.time, state.moving, state.attackAge, state.spinning

			-- Waddle when moving; breathing when standing.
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

			-- Secondary parts lag behind: the curl, the peeling paper, the satchel.
			stem.rotation.z = math.sin(time * freq - 1) * (if moving then 0.4 else 0.1)
			stem.rotation.x = math.sin(time * freq * 0.5) * (if moving then 0.25 else 0.05)
			local flutter = if spinning
				then math.sin(time * 17) * 0.3
				else math.sin(time * freq - 1.3) * (if moving then 0.32 else 0.05)
			flap.rotation.x = 0.6 + flutter
			flapTip.rotation.x = 0.6 + flutter * 1.4
			smallFlap.rotation.x = 0.45 - flutter * 0.8
			bagSwing.rotation.z = math.sin(time * freq - 0.9) * (if moving then 0.22 else 0.04)
			bagSwing.rotation.x = if moving then -math.abs(math.cos(time * freq)) * 0.18 else 0
			armLeft.rotation.z = if spinning then -0.5 else math.sin(time * freq + 0.6) * (if moving then 0.2 else 0.05)
			armLeft.rotation.x = if moving then -phase * 0.25 else 0

			-- Overhand throw: the arm starts up and back, and whips forward and down. The clove leaves
			-- the hand, and he pulls another one a moment later.
			local throwing = attackAge < 0.25
			if spinning then
				armRight.rotation:set(0, 0, 0.5)
			elseif throwing then
				local u = attackAge / 0.25
				armRight.rotation:set(-0.9 + u * 2.1, 0, 1.0 - u * 0.9)
			else
				armRight.rotation:set(if moving then phase * 0.2 else 0, 0, math.sin(time * freq + 2) * (if moving then 0.12 else 0.05))
			end
			held.visible = attackAge >= 0.4
			held.scale:setScalar(math.min(1, math.max(0.01, (attackAge - 0.4) / 0.12)))
			torso.rotation.x = if spinning then -0.14 elseif throwing then math.sin((attackAge / 0.25) * math.pi) * 0.16 else 0

			-- Breath: mouth wide open, eyes squeezed with the effort, cheeks puffed.
			mouth.scale:set(if spinning then 1.15 else 1, if spinning then 1.7 + math.sin(time * 14) * 0.15 else 1, 1)
			eyes[1].scale.y = if spinning then 0.5 else 1
			eyes[2].scale.y = if spinning then 0.5 else 1
			brows[1].position.y = 0.17 - (if spinning then 0.05 else 0)
			brows[2].position.y = 0.17 - (if spinning then 0.05 else 0)
			local puffed = if spinning then 1.5 + math.sin(time * 14) * 0.15 else 1
			cheeks[1].scale:setScalar(puffed)
			cheeks[2].scale:setScalar(puffed)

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
					puff.position:set(math.sin(angle) * reach, 0.3 + math.sin(u * math.pi) * 0.45 + size * 0.3, math.cos(angle) * reach)
					puff.scale:set(size, size * 0.8, size)
					puff.rotation:set(0.4, time * 1.3 + i, 0.3)
				end
			end
		end,
	}
end
