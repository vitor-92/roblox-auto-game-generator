--!nocheck
-- Robô Liquidificador, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/blender-bot.ts).
--
-- A kitchen robot whose head is a blender jar: a glass box full of green smoothie with an angry grin
-- on it, a red lid with a grey knob and a handle on the side. Below it, a boxy white body with red
-- shoulders, a red chest panel with a dial, chunky red arms with grey cube fists and red-and-grey
-- legs in grey boots. Spins like a blade in its super and sees stars afterwards.
--
-- Rig contract (skins and animate use these): "body", "torso", "jar", "glass", "smoothie", "blades",
-- "lid", "handle", "panel", "arm-left", "arm-right", "eye-left", "eye-right", "brow", "mouth",
-- plus the color constants below (Skins/blender-bot.luau repaints them).
return function(G, P)
	local BODY = 0xeef1f4 -- white shell: chest, forearm cuffs
	local BODY_DARK = 0xb8c2cc -- hips, neck
	local RED = 0xe53935 -- shoulders, arms, thighs
	local LID = 0xd32f2f
	local PANEL = 0xb71c1c -- chest panel behind the dial
	local DIAL = 0xfff3d6
	local KNOB = 0x3a3f45 -- dial pointer
	local LIGHT = 0xffd54f -- little lamps on the panel
	local STEEL = 0xa3afbf -- fists, knees, lid knob
	local STEEL_DARK = 0x5f6b78 -- jar base, handle
	local BOOT = 0x8a96a3
	local SOLE = 0x4a525c
	local GLASS = 0xe0f7fa
	local SMOOTHIE = 0x7fd64a
	local FOAM = 0xb5ef7a -- top of the smoothie
	local CHUNK = 0x4caf32
	local BLADE = 0xc9d1d9

	-- Proportions (model units; 3 studs each in game). Feet on y = 0, front +Z.
	local HIP = 0.6
	local CHEST_W, CHEST_H, CHEST_D = 0.86, 0.62, 0.6
	local JAR_Y = 0.7 -- jar group, in torso space
	local GLASS_W, GLASS_H, GLASS_D = 0.78, 0.9, 0.64
	local GLASS_BOTTOM = 0.16
	local LID_Y = GLASS_BOTTOM + GLASS_H + 0.07

	local root = G.group("blender-bot")

	-- Named groups are what skins hang their extra parts on (Skins/blender-bot.luau).
	local body = G.group("body")
	root:add(body)

	-- Red thighs, grey knees, grey boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local leg = P.blockLeg(HIP, 0.24, RED, BOOT, { bootHeight = 0.22, bootWidth = 0.32, bootLength = 0.42, soleColor = SOLE, cuffColor = STEEL })
		leg.position:set(side * 0.22, HIP, 0)
		body:add(leg)
		table.insert(legs, leg)
	end

	-- Boxy body. Its origin is at the hips.
	local torso = G.group("torso")
	torso.position.y = HIP
	body:add(torso)
	local hips = G.part(G.box(0.66, 0.16, 0.5), BODY_DARK, { flat = true })
	hips.position.y = 0.04
	local chest = G.part(G.box(CHEST_W, CHEST_H, CHEST_D), BODY, { flat = true })
	chest.position.y = 0.08 + CHEST_H / 2
	torso:add(hips, chest)

	-- Red chest panel with a cream dial and two little lamps.
	local panel = G.part(G.box(0.5, 0.38, 0.06), PANEL, { flat = true, name = "panel" })
	panel.position:set(0, 0.38, CHEST_D / 2 + 0.02)
	torso:add(panel)
	local dial = G.part(G.cylinder(0.12, 0.12, 0.05, 10), DIAL)
	dial.rotation.x = math.pi / 2
	dial.position:set(-0.06, -0.02, 0.04)
	local pointer = G.part(G.box(0.03, 0.1, 0.03), KNOB, { flat = true })
	pointer.position:set(0.02, 0.03, 0.035)
	pointer.rotation.z = -0.6
	dial:add(pointer)
	panel:add(dial)
	for _, xy in { { 0.16, 0.1 }, { 0.16, -0.06 } } do
		local lamp = G.part(G.box(0.08, 0.08, 0.04), LIGHT, { flat = true })
		lamp.position:set(xy[1], xy[2], 0.04)
		panel:add(lamp)
	end

	-- Red shoulder blocks.
	for _, side in { -1, 1 } do
		local pad = G.part(G.box(0.3, 0.24, 0.54), RED, { flat = true })
		pad.position:set(side * 0.5, 0.64, 0)
		torso:add(pad)
	end

	-- Chunky arms: red upper arm, white forearm cuff, grey cube fist.
	local arms = {}
	for _, side in { -1, 1 } do
		local arm = P.blockArm(0.5, 0.2, RED, STEEL, 0.27, { name = if side < 0 then "arm-left" else "arm-right", cuffColor = BODY })
		arm.position:set(side * 0.56, 0.6, 0)
		torso:add(arm)
		table.insert(arms, arm)
	end

	-- The jar: motor base, glass, smoothie with the face, lid, handle.
	local jar = G.group("jar")
	jar.position.y = JAR_Y
	torso:add(jar)
	local base = G.part(G.box(0.7, GLASS_BOTTOM, 0.6), STEEL_DARK, { flat = true })
	base.position.y = GLASS_BOTTOM / 2
	jar:add(base)

	local blades = G.group("blades")
	blades.position.y = GLASS_BOTTOM + 0.04
	jar:add(blades)
	for i = 0, 1 do
		local blade = G.part(G.box(0.5, 0.03, 0.08), BLADE, { flat = true })
		blade.rotation:set(if i == 0 then 0.25 else -0.25, i * math.pi / 2, 0)
		blades:add(blade)
	end

	-- The smoothie is solid (the face sits on it); the glass around it is see-through.
	local SMOOTHIE_H, SMOOTHIE_D = 0.64, 0.52
	local smoothie = G.part(G.box(0.7, SMOOTHIE_H, SMOOTHIE_D), SMOOTHIE, { flat = true, name = "smoothie" })
	smoothie.position.y = GLASS_BOTTOM + 0.02 + SMOOTHIE_H / 2
	jar:add(smoothie)
	local foam = G.part(G.box(0.7, 0.07, SMOOTHIE_D), FOAM, { flat = true })
	foam.position.y = SMOOTHIE_H / 2 + 0.035
	smoothie:add(foam)
	local face = P.faceKit({ width = 0.34, eye = 0.17, mood = "angry", mouth = "grin", mouthY = -0.17 })
	face.position:set(0, 0.06, SMOOTHIE_D / 2)
	smoothie:add(face)
	local chunks = {}
	for i = 0, 2 do
		local chunk = G.part(G.box(0.09, 0.09, 0.09), CHUNK, { flat = true })
		chunk.position:set((i - 1) * 0.26, 0.4, -0.12 + i * 0.05)
		jar:add(chunk)
		table.insert(chunks, chunk)
	end

	local glass = G.part(G.box(GLASS_W, GLASS_H, GLASS_D), GLASS, { glass = true, transparency = 0.7, castShadow = false, name = "glass" })
	glass.position.y = GLASS_BOTTOM + GLASS_H / 2
	jar:add(glass)
	local rim = G.part(G.box(GLASS_W + 0.04, 0.06, GLASS_D + 0.04), STEEL_DARK, { flat = true })
	rim.position.y = GLASS_BOTTOM + GLASS_H - 0.03
	jar:add(rim)

	-- Handle on the +X side.
	local handle = G.group("handle")
	handle.position:set(GLASS_W / 2, GLASS_BOTTOM + GLASS_H / 2, 0)
	jar:add(handle)
	for _, y in { 0.28, -0.24 } do
		local arm = G.part(G.box(0.16, 0.08, 0.12), STEEL_DARK, { flat = true })
		arm.position:set(0.08, y, 0)
		handle:add(arm)
	end
	local grip = G.part(G.box(0.09, 0.64, 0.13), STEEL_DARK, { flat = true })
	grip.position:set(0.17, 0.02, 0)
	handle:add(grip)

	-- Red lid, a little crooked, with a grey knob. It rattles.
	local lid = G.part(G.box(0.88, 0.14, 0.74), LID, { flat = true, name = "lid" })
	lid.position.y = LID_Y
	lid.rotation.z = 0.06
	jar:add(lid)
	local lidKnob = G.part(G.box(0.24, 0.1, 0.24), STEEL, { flat = true })
	lidKnob.position.y = 0.12
	lid:add(lidKnob)

	local stars = P.dizzyStars(0.45)
	stars.position.y = LID_Y + 0.35
	jar:add(stars)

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
			lid.position.y = LID_Y + math.abs(math.sin(time * 11)) * 0.03
			for idx, c in chunks do
				local i = idx - 1
				c.position.y = 0.3 + ((time * 0.4 + i * 0.25) % 0.4)
				c.rotation:set(time * 2 + i, time * 3, 0)
			end

			-- Arms swing as he walks.
			local swing = if moving then phase * 0.5 else math.sin(time * 2) * 0.04
			arms[1].rotation:set(-0.15 - swing, 0, -0.12)
			arms[2].rotation:set(-0.15 + swing, 0, 0.12)

			if spinning then
				-- Whole robot becomes a blade: arms straight out.
				body.rotation.y = time * 22
				blades.rotation.y = time * 40
				arms[1].rotation:set(0, 0, -1.45)
				arms[2].rotation:set(0, 0, 1.45)
				smoothie.scale:set(1.12, 0.88, 1.12)
			else
				body.rotation.y = 0
				blades.rotation.y = time * 3
				smoothie.scale:set(1, 1, 1)
				-- Slash: right arm sweeps across in front.
				if attackAge < 0.3 then
					local k = attackAge / 0.3
					arms[2].rotation:set(-1.3, 1.2 - k * 2.4, 0.3 + math.sin(k * math.pi) * 1.1)
				end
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
