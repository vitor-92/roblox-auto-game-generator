--!nocheck
-- Cenoura Sniper, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/carrot-sniper.ts).
--
-- A chunky carrot kid: big orange block head with a leafy tuft, goggles pushed up on a brown
-- headband, angry brows and a smirk; boxy orange body in a leather harness with pouches, and a
-- lime-and-blue water-blaster sniper held at chest height.
--
-- Rig contract (skins and animate use these): "body", "torso", "head", "weapon", "goggles",
-- "headband", "bandolier", "eye-left", "eye-right", "brow", plus the color constants below.
return function(G, P)
	local PALETTE = G.PALETTE

	local ORANGE = PALETTE.carrot500 -- head
	local ORANGE_DARK = 0xf07818 -- body, arms, legs (the agent's suit)
	local LEAF = 0x5cbf3a
	local LEAF_LIGHT = 0x93e04a
	local BANDANA = 0x4a2f1f -- headband under the goggles
	local LEATHER = 0x6b4423 -- harness, belt, shoulder pads
	local POUCH = 0x9c6b43
	local BUCKLE = 0xd9a441
	local GLOVE = 0x8d5a3b
	local BOOT = 0x5d4037
	local SOLE = 0x3e2a22
	local FRAME = 0x9aa5b1 -- goggle frames
	local GUN = 0x8bd13a -- blaster body
	local GUN_DARK = 0x3a3f45 -- grip, scope
	local MUZZLE = PALETTE.teamBlue -- barrel
	local TIP = 0xf57c00 -- muzzle ring
	local SCOPE_GLASS = 0x4fc3f7

	-- Proportions (model units; the game draws them at 3 studs per unit). Feet on y = 0, front +Z.
	local HIP = 0.62
	local CHEST_BOTTOM, CHEST_TOP = 0.6, 1.12
	local CHEST_W, CHEST_D = 0.64, 0.44
	local HEAD_W, HEAD_D = 0.8, 0.72 -- head box (the chin below it is narrower)
	local HEAD_Y = CHEST_TOP -- bottom of the head
	local RIFLE_Z = 0.25

	local root = G.group("carrot-sniper")

	-- Named groups are what skins hang their extra parts on (Skins/carrot-sniper.luau).
	local body = G.group("body")
	root:add(body)

	-- Thick legs in chunky boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local leg = P.blockLeg(HIP, 0.24, ORANGE_DARK, BOOT, { bootHeight = 0.22, bootWidth = 0.3, bootLength = 0.4, soleColor = SOLE })
		leg.position:set(side * 0.17, HIP, 0)
		body:add(leg)
		table.insert(legs, leg)
	end

	-- Everything above the hips squashes and stretches together.
	local torso = G.group("torso")
	torso.rotation.z = 0.04
	body:add(torso)
	local chest = G.part(G.box(CHEST_W, CHEST_TOP - CHEST_BOTTOM, CHEST_D), ORANGE_DARK, { flat = true })
	chest.position.y = (CHEST_TOP + CHEST_BOTTOM) / 2
	torso:add(chest)

	-- Leather harness: belt with pouches, a strap across the chest, pads on the shoulders.
	local belt = P.belt(CHEST_W, CHEST_D, 0.11, LEATHER, { buckleColor = BUCKLE, pouchColor = POUCH, flapColor = LEATHER, pouches = { -0.21, 0.21 } })
	belt.position.y = 0.67
	torso:add(belt)
	local bandolier = P.blockLimb(G.v3(-0.26, 1.1, CHEST_D / 2 + 0.02), G.v3(0.27, 0.66, CHEST_D / 2 + 0.02), 0.1, 0.04, LEATHER)
	bandolier.name = "bandolier"
	local pocket = G.part(G.box(0.13, 0.12, 0.06), POUCH, { flat = true })
	pocket.position:set(0, -0.02, 0.03)
	bandolier:add(pocket)
	torso:add(bandolier)
	for _, side in { -1, 1 } do
		local pad = G.part(G.box(0.24, 0.12, CHEST_D + 0.06), LEATHER, { flat = true })
		pad.position:set(side * 0.33, CHEST_TOP + 0.01, 0)
		pad.rotation.z = -side * 0.18
		torso:add(pad)
	end

	-- Head: the carrot's top end, a wide block on a narrower chin.
	local head = G.group("head")
	head.position.y = HEAD_Y
	torso:add(head)
	local chin = G.part(G.box(HEAD_W * 0.84, 0.22, HEAD_D * 0.86), ORANGE, { flat = true })
	chin.position.y = 0.11
	local skull = G.part(G.box(HEAD_W, 0.66, HEAD_D), ORANGE, { flat = true })
	skull.position.y = 0.55
	head:add(chin, skull)

	local face = P.faceKit({ width = 0.36, eye = 0.2, mood = "angry", mouth = "smirk", mouthY = -0.2 })
	face.position:set(0, 0.46, HEAD_D / 2)
	head:add(face)

	-- Goggles pushed up on a headband across the forehead.
	local headband, goggles = P.goggles({
		width = HEAD_W,
		depth = HEAD_D,
		band = 0.13,
		lens = 0.22,
		spacing = 0.36,
		strapColor = BANDANA,
		frameColor = FRAME,
		lensColor = SCOPE_GLASS,
	})
	headband.position.y = 0.72
	goggles.position.y = 0.74
	head:add(headband, goggles)

	-- Leafy tuft: a fan of blocky leaves, the middle ones tallest.
	local stub = G.part(G.box(0.34, 0.08, 0.3), LEAF, { flat = true })
	stub.position.y = 0.9
	head:add(stub)
	local leaves = G.group("leaves")
	leaves.position.y = 0.9
	head:add(leaves)
	for _, l in {
		{ 0, 0.05, 0.62, LEAF_LIGHT },
		{ -0.32, 0.02, 0.55, LEAF },
		{ 0.34, 0.08, 0.54, LEAF },
		{ -0.62, -0.1, 0.42, LEAF_LIGHT },
		{ 0.64, -0.05, 0.42, LEAF_LIGHT },
		{ 0.08, -0.5, 0.5, LEAF },
		{ -0.12, 0.45, 0.46, LEAF },
	} do
		local leaf = P.blockLeaf(0.2, l[3], l[4], 0.09)
		leaf.rotation:set(l[2], 0, l[1])
		leaf.position.x = l[1] * -0.12
		leaves:add(leaf)
	end

	-- Water-blaster sniper: lime body, blue barrel, orange muzzle ring, dark scope. Held on the right.
	local rifle = G.group("weapon")
	rifle.position:set(0.3, 0.95, RIFLE_Z)
	torso:add(rifle)
	local stock = G.part(G.box(0.14, 0.2, 0.34), GUN, { flat = true })
	stock.position:set(0, -0.02, -0.12)
	local frame = G.part(G.box(0.2, 0.26, 0.56), GUN, { flat = true })
	frame.position.z = 0.3
	local grip = G.part(G.box(0.1, 0.18, 0.1), GUN_DARK, { flat = true })
	grip.position:set(0, -0.17, 0.12)
	grip.rotation.x = 0.3
	local tank = G.part(G.box(0.24, 0.14, 0.28), MUZZLE, { flat = true })
	tank.position:set(0, -0.15, 0.42)
	rifle:add(stock, frame, grip, tank)
	local barrel = G.part(G.cylinder(0.085, 0.085, 0.8, 8), MUZZLE)
	barrel.rotation.x = math.pi / 2
	barrel.position:set(0, 0.02, 0.95)
	local tip = G.part(G.cylinder(0.115, 0.115, 0.12, 8), TIP)
	tip.rotation.x = math.pi / 2
	tip.position:set(0, 0.02, 1.36)
	local scope = G.part(G.cylinder(0.07, 0.07, 0.34, 8), GUN_DARK)
	scope.rotation.x = math.pi / 2
	scope.position:set(0, 0.2, 0.26)
	local lens = G.part(G.cylinder(0.055, 0.055, 0.02, 8), SCOPE_GLASS)
	lens.rotation.x = math.pi / 2
	lens.position:set(0, 0.2, 0.44)
	rifle:add(barrel, tip, scope, lens)

	-- Arms: thick two-piece boxes ending in leather gloves on the grips.
	local function arm(shoulder, elbow, hand)
		torso:add(P.blockLimb(shoulder, elbow, 0.17, 0.17, ORANGE_DARK))
		torso:add(P.blockLimb(elbow, hand, 0.16, 0.16, ORANGE_DARK))
		local glove = P.blockHand(0.17, GLOVE)
		glove.position:copy(hand)
		torso:add(glove)
	end
	arm(G.v3(-0.38, 1.03, 0), G.v3(-0.24, 0.8, 0.32), G.v3(0.22, 0.86, 0.72))
	arm(G.v3(0.38, 1.03, 0), G.v3(0.5, 0.78, 0.06), G.v3(0.3, 0.8, 0.32))

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge = state.time, state.moving, state.attackAge
			-- Springy hop when moving, gentle sway when idle.
			local freq = if moving then 11 else 2.5
			local phase = math.sin(time * freq)
			body.position.y = if moving then math.abs(phase) * 0.14 else math.abs(phase) * 0.02
			local stretch = 1 + (if moving then (math.abs(phase) - 0.5) * 0.1 else phase * 0.02)
			torso.scale:set(1 / math.sqrt(stretch), stretch, 1 / math.sqrt(stretch))
			legs[1].rotation.x = if moving then phase * 0.7 else 0
			legs[2].rotation.x = if moving then -phase * 0.7 else 0
			leaves.rotation.z = math.sin(time * freq * 0.5 + 1) * (if moving then 0.18 else 0.06)
			leaves.rotation.x = math.sin(time * freq * 0.5) * (if moving then 0.12 else 0.03)

			-- Rifle kick on fire: snaps back and up, then settles.
			if attackAge < 0.3 then
				local k = 1 - attackAge / 0.3
				rifle.position.z = RIFLE_Z - k * 0.18
				rifle.rotation.x = -k * 0.35
				torso.rotation.x = -k * 0.12
			else
				rifle.position.z = RIFLE_Z
				rifle.rotation.x = if moving then math.sin(time * freq) * 0.06 else 0
				torso.rotation.x = 0
			end
		end,
	}
end
