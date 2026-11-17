--!nocheck
-- Port of packages/client/src/models/blender-bot.ts
--
-- Robô Liquidificador: a patched-up robot whose head is a blender jar full of
-- smoothie. Rusty box body, bolts, crooked plates, mismatched eyes and pincer
-- hands. Spins like a blade in its super and sees stars afterwards.
return function(G, P)
	local PALETTE = G.PALETTE

	local RUST = 0x8d6e63
	local RUST_DARK = 0x6d4c41
	local PLATE = 0xbcaaa4
	local STEEL = PALETTE.robotSteel
	local STEEL_DARK = 0x78909c
	local LID = 0x9e2a2a
	local SMOOTHIE = 0xe5737a
	local PANEL = 0x26a69a
	local KNOB = 0xd32f2f
	local EYE_YELLOW = 0xffd54f
	local BOOT = 0x4e342e

	local root = G.group("blender-bot")

	-- Named groups are what skins hang their extra parts on (Skins/blender-bot.luau).
	local body = G.group("body")
	root:add(body)

	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.leg(0.6, 0.09, RUST_DARK, BOOT, 1.2)
		l.position:set(side * 0.24, 0.6, 0)
		body:add(l)
		table.insert(legs, l)
	end

	-- Box body with patches and bolts.
	local torso = G.group("torso")
	torso.position.y = 0.6
	body:add(torso)
	local box = G.part(G.box(0.85, 0.85, 0.6), RUST, { flat = true })
	box.position.y = 0.45
	torso:add(box)
	local patch = G.part(G.box(0.3, 0.25, 0.03), PLATE, { flat = true })
	patch.position:set(0.24, 0.2, 0.31)
	patch.rotation.z = 0.25 -- Crooked patch.
	torso:add(patch)
	local sidePatch = G.part(G.box(0.03, 0.3, 0.3), PLATE, { flat = true })
	sidePatch.position:set(-0.44, 0.55, 0.05)
	sidePatch.rotation.x = -0.2
	torso:add(sidePatch)
	for _, xy in { { -0.36, 0.82 }, { 0.36, 0.82 }, { -0.36, 0.08 }, { 0.36, 0.08 }, { 0.12, 0.28 } } do
		local bolt = G.part(G.cylinder(0.035, 0.035, 0.04, 6), STEEL)
		bolt.rotation.x = math.pi / 2
		bolt.position:set(xy[1], xy[2], 0.31)
		torso:add(bolt)
	end

	-- Face on the body: one huge eye, one small, metal teeth.
	local bigEye = P.eye(0.15, { iris = EYE_YELLOW, pupilScale = 0.45 })
	bigEye.position:set(-0.18, 0.66, 0.3)
	torso:add(bigEye)
	local bigRing = G.part(G.torus(0.16, 0.03, 6, 14), KNOB)
	bigRing.position:set(-0.18, 0.66, 0.33)
	torso:add(bigRing)
	local smallEye = P.eye(0.1, { iris = EYE_YELLOW })
	smallEye.position:set(0.18, 0.7, 0.3)
	torso:add(smallEye)
	local mouth = P.teeth(0.4, 0.12, 5)
	mouth.position:set(0, 0.42, 0.31)
	torso:add(mouth)

	-- Control panel with a big knob on the belly.
	local panel = G.part(G.box(0.34, 0.16, 0.04), PANEL, { flat = true })
	panel.position:set(-0.12, 0.17, 0.31)
	torso:add(panel)
	local knob = G.part(G.cylinder(0.06, 0.06, 0.05, 10), KNOB)
	knob.rotation.x = math.pi / 2
	knob.position:set(-0.12, 0.17, 0.35)
	torso:add(knob)

	-- Blender jar head: blades, smoothie, glass, lid.
	local jar = G.group("jar")
	jar.position.y = 0.9
	torso:add(jar)
	local base = G.part(G.cylinder(0.34, 0.38, 0.14, 10), STEEL_DARK, { flat = true })
	base.position.y = 0.07
	jar:add(base)
	local blades = G.group("blades")
	blades.position.y = 0.2
	jar:add(blades)
	for i = 0, 2 do
		local blade = G.part(G.box(0.5, 0.02, 0.07), STEEL)
		blade.rotation.y = (i / 3) * math.pi
		blade.rotation.x = if i % 2 ~= 0 then 0.3 else -0.3
		blades:add(blade)
	end
	local smoothie = G.part(G.cylinder(0.33, 0.27, 0.45, 12), SMOOTHIE)
	smoothie.position.y = 0.38
	jar:add(smoothie)
	local chunks = {}
	for i = 0, 3 do
		local chunk = G.part(G.box(0.1, 0.1, 0.1), 0xc62828, { flat = true })
		chunk.position:set(math.cos(i * 1.7) * 0.15, 0.35 + i * 0.06, math.sin(i * 1.7) * 0.15)
		jar:add(chunk)
		table.insert(chunks, chunk)
	end
	-- TS: transparent (opacity 0.3) open-ended glass cylinder.
	local glass = G.part(G.cylinder(0.42, 0.3, 0.8, 12), 0xe0f7fa, { glass = true, transparency = 0.7, castShadow = false })
	glass.name = "glass"
	glass.position.y = 0.52
	jar:add(glass)
	local glassRim = G.part(G.torus(0.42, 0.025, 6, 20), 0xb0bec5)
	glassRim.rotation.x = math.pi / 2
	glassRim.position.y = 0.92
	jar:add(glassRim)
	local lid = G.part(G.cylinder(0.4, 0.43, 0.1, 12), LID, { flat = true })
	lid.position.y = 0.97
	lid.rotation.z = 0.08 -- Not quite closed.
	jar:add(lid)
	local lidKnob = G.part(G.cylinder(0.08, 0.1, 0.1, 8), LID)
	lidKnob.position.y = 1.07
	jar:add(lidKnob)
	local stars = P.dizzyStars(0.45)
	stars.position.y = 1.25
	jar:add(stars)

	-- Pipe arms with pincer claws.
	local arms = {}
	for _, side in { -1, 1 } do
		local arm = G.group(if side < 0 then "arm-left" else "arm-right")
		arm.position:set(side * 0.46, 0.72, 0)
		arm:add(P.limb(G.v3(0, 0, 0), G.v3(side * 0.25, -0.35, 0.15), 0.06, RUST_DARK))
		local joint = G.part(G.sphere(0.08), STEEL_DARK)
		joint.position:set(side * 0.25, -0.35, 0.15)
		arm:add(joint)
		arm:add(P.limb(G.v3(side * 0.25, -0.35, 0.15), G.v3(side * 0.3, -0.55, 0.4), 0.05, RUST_DARK))
		for _, s in { -1, 1 } do
			local claw = G.part(G.box(0.07, 0.07, 0.28), STEEL, { flat = true })
			claw.position:set(side * 0.3 + s * 0.06, -0.55, 0.5)
			claw.rotation.y = s * 0.35
			arm:add(claw)
		end
		torso:add(arm)
		table.insert(arms, arm)
	end

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge, spinning, dizzy = state.time, state.moving, state.attackAge, state.spinning, state.dizzy
			local freq = if moving then 9 else 2
			local phase = math.sin(time * freq)
			body.position.y = if moving then math.abs(phase) * 0.08 else 0
			legs[1].rotation.x = if moving then phase * 0.55 else 0
			legs[2].rotation.x = if moving then -phase * 0.55 else 0
			-- Clunky robot sway; lid rattles.
			torso.rotation.z = math.sin(time * freq * 0.5) * (if moving then 0.06 else 0.02)
			lid.position.y = 0.97 + math.abs(math.sin(time * 11)) * 0.03
			for idx, c in chunks do
				local i = idx - 1 -- TS forEach index (0-based)
				c.position.y = 0.32 + ((time * 0.4 + i * 0.25) % 0.4)
				c.rotation:set(time * 2 + i, time * 3, 0)
			end

			if spinning then
				-- Whole robot becomes a blade.
				body.rotation.y = time * 22
				blades.rotation.y = time * 40
				arms[1].rotation.z = 1.2
				arms[2].rotation.z = -1.2
				smoothie.scale:set(1.15, 0.85, 1.15)
			else
				body.rotation.y = 0
				blades.rotation.y = time * 3
				smoothie.scale:set(1, 1, 1)
				-- Slash: right arm sweeps across.
				local k = if attackAge < 0.3 then attackAge / 0.3 else 1
				arms[2].rotation.z = if attackAge < 0.3 then -0.3 + math.sin(k * math.pi) * -1.1 else 0
				arms[2].rotation.y = if attackAge < 0.3 then 1.2 - k * 2.4 else 0
				arms[1].rotation.z = 0
			end

			stars.visible = dizzy
			if dizzy then
				stars.rotation.y = time * 6
				body.rotation.z = math.sin(time * 7) * 0.15
			elseif not spinning then
				body.rotation.z = 0
			end
		end,
	}
end
