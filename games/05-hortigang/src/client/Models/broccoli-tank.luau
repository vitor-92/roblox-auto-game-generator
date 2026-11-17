--!nocheck
-- Brócolis Tanque, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/broccoli-tank.ts).
--
-- A broccoli bruiser: a huge floret crown over a pale-green stalk face (angry brows, open grin),
-- a wide blocky green body in a blue chest plate with a shield badge, grey shoulder pads and
-- gauntlets, cube fists, and a big leaf shield on the left arm.
--
-- Rig contract (skins and animate use these): "body", "torso", "shorts", "arm-left", "arm-right",
-- "head", "crown", "shield", plus the color constants below. The crown's florets keep the layout
-- of the original (Skins/broccoli-tank.luau computes points on them).
return function(G, P)
	local CROWN = 0x4fa83a
	local CROWN_DARK = 0x3a8a2c
	local STALK = 0x9bc53d -- face, chest, arms, fists
	local STALK_DARK = 0x7ea52c -- legs, belly
	local PLATE = 0x4a6cd4 -- blue chest plate and its shoulder straps
	local STEEL = 0xa3afbf -- shoulder pads, gauntlets
	local BOOT = 0x4e7d24
	local BELT = 0x6d4c41
	local BADGE = 0x2f4fb5
	local BADGE_RIM = 0xdfe6f0
	local SHIELD = 0x8bd33a
	local SHIELD_RIM = 0x4f9a24
	local VEIN = 0xd2f27a

	-- Proportions (model units; 3 studs each in game). Feet on y = 0, front +Z.
	local HIP = 0.62
	local TORSO_Y = 0.75 -- torso group origin (belly bottom)
	local CHEST_W, CHEST_D = 1.12, 0.72
	local NECK = 0.9 -- head group, in torso space
	local FACE_W, FACE_H, FACE_D = 0.74, 0.7, 0.62
	local FACE_Z = 0.12 -- the face block pokes forward so the crown does not hide it from above

	local root = G.group("broccoli-tank")

	local body = G.group("body")
	root:add(body)

	-- Stumpy block legs.
	local legs = {}
	for _, side in { -1, 1 } do
		local leg = P.blockLeg(HIP, 0.36, STALK_DARK, BOOT, { bootHeight = 0.26, bootWidth = 0.44, bootLength = 0.56 })
		leg.position:set(side * 0.3, HIP, 0)
		body:add(leg)
		table.insert(legs, leg)
	end

	-- Belt (the "shorts": skins swap it).
	local shorts = G.part(G.box(0.98, 0.24, 0.64), BELT, { flat = true })
	shorts.name = "shorts"
	shorts.position.y = 0.66
	local buckle = G.part(G.box(0.2, 0.17, 0.05), STEEL, { flat = true })
	buckle.position.z = 0.33
	shorts:add(buckle)
	body:add(shorts)

	-- Torso: a narrower belly under a wide chest.
	local torso = G.group("torso")
	torso.position.y = TORSO_Y
	body:add(torso)
	local belly = G.part(G.box(0.9, 0.32, 0.6), STALK_DARK, { flat = true })
	belly.position.y = 0.16
	local chest = G.part(G.box(CHEST_W, 0.6, CHEST_D), STALK, { flat = true })
	chest.position.y = 0.6
	torso:add(belly, chest)

	-- Blue chest plate with straps over the shoulders and a shield badge.
	local plate = G.part(G.box(0.84, 0.46, 0.08), PLATE, { flat = true })
	plate.position:set(0, 0.56, CHEST_D / 2 + 0.03)
	torso:add(plate)
	for _, side in { -1, 1 } do
		local strap = G.part(G.box(0.22, 0.08, CHEST_D + 0.08), PLATE, { flat = true })
		strap.position:set(side * 0.3, 0.92, 0)
		torso:add(strap)
	end
	local badge = P.shieldBadge(0.34, BADGE, BADGE_RIM, SHIELD)
	badge.position:set(0, 0.54, CHEST_D / 2 + 0.08)
	torso:add(badge)

	-- Grey shoulder pads: the left one droops (broken on purpose).
	for _, side in { -1, 1 } do
		local pad = G.part(G.box(0.44, 0.24, 0.6), STEEL, { flat = true })
		pad.position:set(side * 0.66, 0.9 + (if side < 0 then -0.04 else 0), 0)
		pad.rotation.z = side * -0.32 + (if side < 0 then 0.12 else 0)
		local rim = G.part(G.box(0.46, 0.06, 0.62), PLATE, { flat = true })
		rim.position.y = -0.1
		pad:add(rim)
		torso:add(pad)
	end

	-- Arms: thick boxes, steel gauntlets, cube fists.
	local arms = {}
	for _, side in { -1, 1 } do
		local arm = P.blockArm(0.62, 0.3, STALK, STALK, 0.42, { name = if side < 0 then "arm-left" else "arm-right", cuffColor = STEEL })
		arm.position:set(side * 0.74, 0.8, 0)
		arm.rotation.z = side * 0.22
		torso:add(arm)
		table.insert(arms, arm)
	end

	-- Leaf shield strapped to the left forearm, facing front and a little outward.
	local shield = P.leafShield(1.36, SHIELD, SHIELD_RIM, VEIN)
	shield.position:set(-0.2, -0.46, 0.4)
	shield.rotation:set(0, -0.22, 0.22)
	arms[1]:add(shield)

	-- Head: the stalk end with the face, under the floret crown.
	local head = G.group("head")
	head.position.y = NECK
	torso:add(head)
	local face = G.part(G.box(FACE_W, FACE_H, FACE_D), STALK, { flat = true })
	face.position:set(0, FACE_H / 2, FACE_Z)
	head:add(face)
	local features = P.faceKit({ width = 0.34, eye = 0.17, mood = "angry", mouth = "open", mouthY = -0.17 })
	features.position:set(0, 0.32, FACE_Z + FACE_D / 2)
	head:add(features)

	-- Floret crown: a lumpy cluster, tilted off-center, set back so the face shows from above.
	local crown = G.group("crown")
	crown.position:set(0, 0.8, -0.22)
	crown.rotation.z = -0.12
	crown.scale:setScalar(1.18)
	head:add(crown)
	local function blob(x, y, z, r, color)
		local m = G.part(G.icosahedron(r), color, { flat = true })
		m.position:set(x, y, z)
		crown:add(m)
	end
	blob(0, 0.32, 0, 0.5, CROWN)
	local ring = 6
	for i = 0, ring - 1 do
		local a = (i / ring) * math.pi * 2 + 0.3
		blob(math.cos(a) * 0.5, 0.12 + (i % 2) * 0.08, math.sin(a) * 0.45, 0.34, if i % 2 ~= 0 then CROWN_DARK else CROWN)
	end
	blob(0.18, 0.7, 0.1, 0.3, CROWN)
	blob(-0.22, 0.62, -0.12, 0.28, CROWN_DARK)

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge = state.time, state.moving, state.attackAge
			-- Heavy stomp when moving, slow breathing when idle.
			local stride = if moving then math.sin(time * 7) else 0
			body.position.y = if moving then math.abs(math.sin(time * 7)) * 0.07 else 0
			body.rotation.z = if moving then math.sin(time * 7) * 0.05 else 0
			legs[1].rotation.x = stride * 0.5
			legs[2].rotation.x = -stride * 0.5
			local breath = if moving then 1 else 1 + math.sin(time * 2) * 0.025
			torso.scale:set(breath, 1 / breath, breath)
			-- Crown jiggles behind the body (secondary motion).
			crown.rotation.x = math.sin(time * (if moving then 7 else 2) - 0.6) * (if moving then 0.1 else 0.03)

			-- The shield arm stays forward; the right arm swings and throws.
			arms[1].rotation.x = -0.25 - stride * 0.2
			arms[2].rotation.x = stride * 0.45
			-- Overhand throw with the right arm.
			if attackAge < 0.35 then
				local k = attackAge / 0.35
				arms[2].rotation.x = if k < 0.35 then -2.6 * (k / 0.35) else -2.6 + 3.2 * ((k - 0.35) / 0.65)
				torso.rotation.y = -0.25 * math.sin(k * math.pi)
			else
				torso.rotation.y = 0
			end
		end,
	}
end
