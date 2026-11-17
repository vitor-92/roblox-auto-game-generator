--!nocheck
-- Port of packages/client/src/models/broccoli-tank.ts
--
-- Brócolis Tanque: a broccoli bodybuilder. Floret crown head, stalk-green brute
-- body, huge fists, steel shoulder pads and a chest plate.
return function(G, _P)
	local PALETTE = G.PALETTE

	local CROWN = 0x3f8f2f
	local CROWN_DARK = 0x2e6b22
	local STALK = 0x9bc53d
	local STALK_DARK = 0x7ea52c
	local PLATE = 0xbcaaa4
	local STEEL = 0x78909c
	local BOOT = 0x5f6368
	local BELT = 0x6d4c41
	local WHITE = 0xffffff
	local BLACK = PALETTE.outline

	local root = G.group("broccoli-tank")

	local body = G.group("body")
	root:add(body)

	-- Legs and boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local leg = G.group()
		leg.position:set(side * 0.34, 0.55, 0)
		local thigh = G.part(G.cylinder(0.17, 0.15, 0.45, 7), STALK_DARK, { flat = true })
		thigh.position.y = -0.2
		leg:add(thigh)
		local boot = G.part(G.box(0.4, 0.24, 0.52), BOOT, { flat = true })
		boot.position:set(0, -0.43, 0.06)
		leg:add(boot)
		body:add(leg)
		table.insert(legs, leg)
	end

	-- Shorts and belt.
	local shorts = G.part(G.cylinder(0.55, 0.5, 0.3, 8), BELT, { flat = true })
	shorts.name = "shorts"
	shorts.position.y = 0.62
	body:add(shorts)

	-- Torso: wide at the shoulders, faceted.
	local torso = G.group("torso")
	torso.position.y = 0.75
	body:add(torso)
	local chest = G.part(G.cylinder(0.78, 0.52, 0.95, 7), STALK, { flat = true })
	chest.position.y = 0.45
	torso:add(chest)
	local plate = G.part(G.box(0.78, 0.5, 0.08), PLATE, { flat = true })
	plate.position:set(0, 0.42, 0.62)
	plate.rotation.x = -0.18
	plate.rotation.z = 0.06 -- Hangs a bit crooked.
	torso:add(plate)
	for _, xy in { { -0.27, 0.6 }, { 0.27, 0.6 }, { -0.27, 0.24 }, { 0.27, 0.24 } } do
		local rivet = G.part(G.sphere(0.035), STEEL)
		rivet.position:set(xy[1], xy[2], 0.68)
		torso:add(rivet)
	end

	-- Shoulder pads: the left one droops (broken on purpose).
	-- TS uses a hemisphere (SphereGeometry thetaLength PI/2); Scene3 has none, so the dome
	-- is a half-height ellipsoid sitting on y = 0 with the same radius.
	for _, side in { -1, 1 } do
		local pad = G.part(G.sphere(0.34):scale(1, 0.5, 1):translate(0, 0.17, 0), STEEL, { flat = true })
		pad.position:set(side * 0.72, 0.86 + (if side < 0 then -0.07 else 0), 0)
		pad.rotation.z = side * -0.45 + (if side < 0 then 0.25 else 0)
		pad.scale:set(1, 0.8, 1.05)
		torso:add(pad)
	end

	-- Arms with giant fists.
	local arms = {}
	for _, side in { -1, 1 } do
		local arm = G.group(if side < 0 then "arm-left" else "arm-right")
		arm.position:set(side * 0.8, 0.78, 0)
		arm.rotation.z = side * 0.25
		local upper = G.part(G.cylinder(0.2, 0.17, 0.6, 7), STALK, { flat = true })
		upper.position.y = -0.3
		arm:add(upper)
		local fist = G.part(G.dodecahedron(0.34), STALK, { flat = true })
		fist.position:set(0, -0.72, 0.08)
		fist.scale:set(1, 0.9, 1.1)
		arm:add(fist)
		torso:add(arm)
		table.insert(arms, arm)
	end

	-- Face on the top of the stalk.
	local head = G.group("head")
	head.position.y = 1.32
	torso:add(head)
	local face = G.part(G.cylinder(0.42, 0.5, 0.5, 8), STALK, { flat = true })
	face.position.y = 0.12
	head:add(face)

	local function eye(x, size)
		local white = G.part(G.sphere(size), WHITE)
		white.position:set(x, 0.2, 0.4)
		white.scale.z = 0.6
		local pupil = G.part(G.sphere(size * 0.5), BLACK)
		pupil.position:set(0, -size * 0.1, size * 0.8)
		white:add(pupil)
		head:add(white)
		local brow = G.part(G.box(size * 2.3, 0.06, 0.06), BLACK)
		brow.position:set(x, 0.2 + size + 0.02, 0.44)
		brow.rotation.z = if x < 0 then -0.45 else 0.45 -- Angry V.
		head:add(brow)
	end
	eye(-0.17, 0.1)
	eye(0.17, 0.12)

	-- Gritted teeth.
	local mouth = G.part(G.box(0.42, 0.13, 0.08), WHITE)
	mouth.position:set(0, -0.02, 0.44)
	head:add(mouth)
	for i = -1, 1 do
		local gap = G.part(G.box(0.012, 0.13, 0.09), BLACK)
		gap.position:set(i * 0.1, -0.02, 0.445)
		head:add(gap)
	end

	-- Floret crown: a lumpy cluster, tilted off-center.
	local crown = G.group("crown")
	crown.position.y = 0.55
	crown.rotation.z = -0.12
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

			arms[1].rotation.x = -stride * 0.45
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
