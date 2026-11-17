--!nocheck
-- ET Abduzidor, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/et-abductor.ts).
--
-- A lime-green block alien with big dark almond eyes, angry brows, a toothy grin and two antennae
-- with glowing balls, in a purple space suit (cyan chest gem, gold bolts, orange belt) under a
-- bubble helmet. He rides a grey-and-purple flying saucer with a ring of cyan lights and a tractor
-- beam underneath, waves with one hand and points a chunky ray gun with the other. Hovers instead
-- of walking.
--
-- Rig contract (skins and animate use these): "hover", "saucer", "body", "head", "arm" (the waving
-- arm), "weapon", plus "eye-left", "eye-right", "mouth", "antenna-left", "antenna-right", "helmet",
-- "chest-gem" (gem and bolts on the chest) and the color constants below.
return function(G, P)
	local PALETTE = G.PALETTE

	local SKIN = 0xa6e84e -- head, hands
	local SKIN_DARK = 0x6fb43a -- antenna stalks
	local EYE = 0x2a1b3d
	local EYE_SHINE = 0xb39ddb
	local GLOW = 0xd2f76a -- antenna balls
	local CYAN = 0x4dd0e1 -- saucer lights, gun core
	local BEAM = PALETTE.alienMint -- tractor beam
	local SAUCER = 0xb9c2cf -- saucer disk
	local SAUCER_DARK = 0x5d4f80 -- saucer underside
	local SAUCER_TOP = 0x9b59d0 -- purple ring on top of the saucer
	local DOME = 0xb2ebf2 -- bubble helmet
	local GUN = 0xd5dbe3 -- gun metal (cap, emitter, sight)
	local GUN_BODY = 0x7d45c4 -- gun body
	local SUIT = 0x8e4fd6
	local SUIT_LIGHT = 0xdcd3ee -- collar, shoulder pads, cuffs
	local GEM = 0x5ff0f5
	local BOLT = 0xffc928
	local BELT = 0xf08c28
	local MOUTH = PALETTE.outline
	local TONGUE = 0xe5737a
	local TEETH = 0xffffff

	local root = G.group("et-abductor")

	-- Named groups are what skins hang their extra parts on (Skins/et-abductor.luau).
	local hover = G.group("hover")
	root:add(hover)

	-- Saucer: a grey disk between a dark underside and a purple ring on top, cyan lights on the rim
	-- and a faint beam underneath. It spins (the lights go around).
	local saucer = G.group("saucer")
	saucer.position.y = 0.55
	hover:add(saucer)
	local disk = G.part(G.cylinder(0.86, 0.86, 0.14, 16), SAUCER, { flat = true })
	local under = G.part(G.cylinder(0.58, 0.58, 0.14, 16), SAUCER_DARK, { flat = true })
	under.position.y = -0.12
	local top = G.part(G.cylinder(0.62, 0.62, 0.1, 16), SAUCER_TOP, { flat = true })
	top.position.y = 0.1
	saucer:add(disk, under, top)
	local lights = {}
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2
		local light = G.part(G.box(0.17, 0.09, 0.08), CYAN, { flat = true })
		light.position:set(math.cos(a) * 0.86, 0, math.sin(a) * 0.86)
		light.rotation.y = -a - math.pi / 2
		saucer:add(light)
		table.insert(lights, light)
	end
	-- TS: unlit (MeshBasicMaterial) transparent open cylinder, opacity animated.
	local beam = G.part(G.cylinder(0.35, 0.6, 0.55, 16), BEAM, { neon = true, transparency = 0.75, castShadow = false })
	beam.position.y = -0.38
	saucer:add(beam)

	-- The alien, sitting in the saucer (y 0 is the top of the purple ring).
	local alien = G.group("body")
	alien.position.y = 0.68
	hover:add(alien)
	local torso = G.part(G.box(0.5, 0.4, 0.38), SUIT, { flat = true })
	torso.position.y = 0.2
	local belt = G.part(G.box(0.54, 0.08, 0.42), BELT, { flat = true })
	belt.position.y = 0.06
	local collar = G.part(G.box(0.44, 0.08, 0.34), SUIT_LIGHT, { flat = true })
	collar.position.y = 0.42
	alien:add(torso, belt, collar)
	for _, side in { -1, 1 } do
		local pad = G.part(G.box(0.18, 0.12, 0.32), SUIT_LIGHT, { flat = true })
		pad.position:set(side * 0.3, 0.37, 0)
		pad.rotation.z = -side * 0.2
		alien:add(pad)
	end
	-- Cyan gem in a pale socket, with a gold bolt at each side.
	local chest = G.group("chest-gem")
	chest.position:set(0, 0.24, 0.19)
	alien:add(chest)
	local socket = G.part(G.box(0.2, 0.2, 0.03), SUIT_LIGHT, { flat = true })
	local gem = G.part(G.box(0.13, 0.13, 0.05), GEM, { flat = true })
	gem.position.z = 0.02
	chest:add(socket, gem)
	for _, side in { -1, 1 } do
		local bolt = G.part(G.box(0.06, 0.06, 0.03), BOLT, { flat = true })
		bolt.position:set(side * 0.17, 0.05, 0.005)
		chest:add(bolt)
	end

	-- Big block head: a wide skull with narrower top and chin slabs (a rounded cube from afar).
	local head = G.group("head")
	head.position.y = 0.74
	head.rotation.x = -0.15 -- chin up, so the face shows from the game camera
	alien:add(head)
	local skull = G.part(G.box(0.8, 0.6, 0.66), SKIN, { flat = true })
	skull.position.y = 0.04
	local cap = G.part(G.box(0.66, 0.08, 0.54), SKIN, { flat = true })
	cap.position.y = 0.38
	local chin = G.part(G.box(0.64, 0.08, 0.54), SKIN, { flat = true })
	chin.position.y = -0.3
	head:add(skull, cap, chin)

	-- Huge dark almond eyes slanting up toward the outside, under short angry brows.
	local FACE_Z = 0.33
	for _, side in { -1, 1 } do
		local e = G.part(G.box(0.25, 0.15, 0.05), EYE, { flat = true })
		e.name = if side < 0 then "eye-left" else "eye-right"
		e.position:set(side * 0.18, 0.07, FACE_Z + 0.02)
		e.rotation.z = side * 0.32
		local shine = G.part(G.box(0.06, 0.05, 0.02), EYE_SHINE, { flat = true })
		shine.position:set(-side * 0.04, 0.025, 0.03)
		e:add(shine)
		head:add(e)
		local brow = G.part(G.box(0.2, 0.05, 0.05), PALETTE.outline, { flat = true })
		brow.position:set(side * 0.16, 0.22, FACE_Z + 0.025)
		brow.rotation.z = side * 0.42
		head:add(brow)
	end
	-- Wide toothy grin with a tongue.
	local mouth = G.part(G.box(0.3, 0.13, 0.04), MOUTH, { flat = true })
	mouth.name = "mouth"
	mouth.position:set(0.02, -0.14, FACE_Z + 0.02)
	local teeth = G.part(G.box(0.25, 0.04, 0.02), TEETH, { flat = true })
	teeth.position:set(0, 0.035, 0.02)
	local tongue = G.part(G.box(0.12, 0.045, 0.02), TONGUE, { flat = true })
	tongue.position:set(0.03, -0.035, 0.02)
	mouth:add(teeth, tongue)
	head:add(mouth)

	-- Antennae with glowing balls that wobble behind the head.
	local antennae = {}
	for _, side in { -1, 1 } do
		local g = G.group(if side < 0 then "antenna-left" else "antenna-right")
		g.position:set(side * 0.17, 0.4, -0.04)
		g:add(P.blockLimb(G.v3(0, 0, 0), G.v3(side * 0.12, 0.34, 0), 0.06, 0.06, SKIN_DARK))
		local tip = G.part(G.sphere(0.09), GLOW)
		tip.position:set(side * 0.13, 0.4, 0)
		g:add(tip)
		head:add(g)
		table.insert(antennae, g)
	end

	-- Bubble helmet over the head (faint, so the face still reads from above).
	local helmet = G.part(G.sphere(0.6), DOME, { transparency = 0.85, castShadow = false })
	helmet.name = "helmet"
	helmet.position:set(0, 0.06, 0.02)
	helmet.scale:set(1, 0.92, 0.92)
	head:add(helmet)

	-- Left arm raised, waving (the group swings around the shoulder).
	local wave = G.group("arm")
	wave.position:set(-0.3, 0.34, 0)
	alien:add(wave)
	local raised = G.group()
	raised.rotation:set(-0.2, 0, -2.3)
	wave:add(raised)
	raised:add((P.blockArm(0.36, 0.14, SUIT, SKIN, 0.16, { cuffColor = SUIT_LIGHT })))

	-- Chunky ray gun held forward in the right hand: purple body, metal cap and sight, an emitter
	-- with a purple ring around a cyan core.
	local gun = G.group("weapon")
	gun.position:set(0.36, 0.3, 0.3)
	alien:add(gun)
	alien:add(P.blockLimb(G.v3(0.28, 0.34, 0), G.v3(0.36, 0.2, 0.24), 0.14, 0.14, SUIT))
	local gunBody = G.part(G.box(0.22, 0.22, 0.38), GUN_BODY, { flat = true })
	local rearCap = G.part(G.box(0.16, 0.16, 0.08), GUN, { flat = true })
	rearCap.position.z = -0.2
	local sight = G.part(G.box(0.08, 0.08, 0.16), GUN, { flat = true })
	sight.position:set(0, 0.13, -0.04)
	local emitter = G.part(G.cylinder(0.13, 0.13, 0.12, 10):rotateX(math.pi / 2), GUN, { flat = true })
	emitter.position.z = 0.22
	local ring = G.part(G.cylinder(0.15, 0.15, 0.05, 10):rotateX(math.pi / 2), GUN_BODY, { flat = true })
	ring.position.z = 0.3
	local hand = P.blockHand(0.16, SKIN)
	hand.position:set(0, -0.11, -0.06)
	gun:add(gunBody, rearCap, sight, emitter, ring, hand)
	local core = G.part(G.cylinder(0.085, 0.085, 0.06, 8):rotateX(math.pi / 2), CYAN, { neon = true })
	core.position.z = 0.32
	gun:add(core)

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge = state.time, state.moving, state.attackAge
			-- Hover bob and tilt toward the movement.
			hover.position.y = 0.12 + math.sin(time * 3) * 0.08
			hover.rotation.x = if moving then 0.18 else math.sin(time * 1.5) * 0.04
			hover.rotation.z = math.sin(time * 2.2) * 0.05
			saucer.rotation.y = time * 1.5
			for idx, l in lights do
				local i = idx - 1 -- TS forEach index (0-based)
				l.scale:setScalar(0.7 + math.abs(math.sin(time * 6 + i)) * 0.6)
			end
			beam:setTransparency(1 - (0.15 + math.abs(math.sin(time * 4)) * 0.15))
			antennae[1].rotation.z = math.sin(time * 4 - 0.5) * 0.18
			antennae[2].rotation.z = math.sin(time * 4 - 1.1) * 0.18
			wave.rotation.z = math.sin(time * 5) * 0.35
			head.rotation.y = math.sin(time * 1.3) * 0.12
			-- Gun kicks and the core flares when firing.
			local firing = attackAge < 0.2
			gun.position.z = if firing then 0.3 - (1 - attackAge / 0.2) * 0.1 else 0.3
			core.scale:setScalar(if firing then 2 - attackAge * 5 else 1)
		end,
	}
end
