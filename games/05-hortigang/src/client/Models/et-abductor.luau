--!nocheck
-- Port of packages/client/src/models/et-abductor.ts
--
-- ET Abduzidor: a grinning mint alien with huge dark eyes and glowing antennae,
-- riding a small flying saucer and waving a ray gun. Hovers instead of walking.
return function(G, P)
	local PALETTE = G.PALETTE

	local SKIN = 0x5fd3a6
	local SKIN_DARK = 0x3fae86
	local EYE = 0x2a1b3d
	local EYE_SHINE = 0xb39ddb
	local GLOW = PALETTE.alienMint
	local CYAN = 0x4dd0e1
	local SAUCER = 0x78909c
	local SAUCER_DARK = 0x546e7a
	local DOME = 0xb2ebf2
	local GUN = 0xcfd8dc

	-- Open-ended CylinderGeometry/ConeGeometry stand-in: a ring of thin panels following the
	-- slant, in `rings` bands so the panels stay close to the surface. Panels touch at their
	-- wider edge and overlap toward the narrow one.
	local function funnel(rTop, rBottom, h, segments, rings, color, options)
		local g = G.group()
		for ring = 0, rings - 1 do
			local t0, t1 = ring / rings, (ring + 1) / rings
			local rb = rBottom + (rTop - rBottom) * t0
			local rt = rBottom + (rTop - rBottom) * t1
			local y0 = -h / 2 + h * t0
			local y1 = -h / 2 + h * t1
			local hh = y1 - y0
			local slant = math.sqrt(hh * hh + (rt - rb) * (rt - rb))
			local tilt = math.atan2(rt - rb, hh)
			local width = 2 * math.max(rt, rb) * math.tan(math.pi / segments)
			for i = 0, segments - 1 do
				local theta = (i + 0.5) / segments * math.pi * 2
				local geo = G.box(width, slant, 0.02):rotateX(tilt):translate(0, (y0 + y1) / 2, (rt + rb) / 2):rotateY(theta)
				local panel = G.part(geo, color, options)
				g:add(panel)
			end
		end
		return g
	end

	local root = G.group("et-abductor")

	-- Named groups are what skins hang their extra parts on (Skins/et-abductor.luau).
	local hover = G.group("hover")
	root:add(hover)

	-- Saucer with a ring of lights and a faint beam underneath.
	local saucer = G.group("saucer")
	saucer.position.y = 0.55
	hover:add(saucer)
	local disk = G.part(G.cylinder(0.85, 0.55, 0.22, 16), SAUCER, { flat = true })
	saucer:add(disk)
	local rim = G.part(G.torus(0.82, 0.07, 6, 24), SAUCER_DARK)
	rim.rotation.x = math.pi / 2
	saucer:add(rim)
	local lights = {}
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2
		local light = G.part(G.sphere(0.06), CYAN)
		light.position:set(math.cos(a) * 0.84, 0, math.sin(a) * 0.84)
		saucer:add(light)
		table.insert(lights, light)
	end
	-- TS: unlit (MeshBasicMaterial) transparent open cylinder, opacity animated.
	local beam = G.part(G.cylinder(0.35, 0.6, 0.55, 16), GLOW, { neon = true, transparency = 0.75, castShadow = false })
	beam.position.y = -0.38
	saucer:add(beam)

	-- Body sitting in the saucer.
	local alien = G.group("body")
	alien.position.y = 0.66
	hover:add(alien)
	local torso = G.part(G.capsule(0.2, 0.25), SKIN)
	torso.position.y = 0.2
	alien:add(torso)

	-- Big head: tall egg shape.
	local head = G.group("head")
	head.position.y = 0.78
	alien:add(head)
	local skull = G.part(G.sphere(0.42), SKIN)
	skull.scale:set(1, 1.12, 0.92)
	head:add(skull)

	-- Huge almond eyes, tilted outward.
	for _, side in { -1, 1 } do
		local e = G.part(G.sphere(0.15), EYE)
		e.scale:set(1.25, 0.8, 0.5)
		e.rotation.z = side * -0.45
		e.position:set(side * 0.18, 0.05, 0.34)
		head:add(e)
		local shine = G.part(G.sphere(0.035), EYE_SHINE)
		shine.position:set(side * 0.13, 0.1, 0.42)
		head:add(shine)
	end
	-- Wide toothy grin.
	local grin = P.teeth(0.3, 0.07, 5)
	grin.position:set(0, -0.2, 0.37)
	grin.rotation.x = -0.25
	head:add(grin)

	-- Antennae with glowing tips that wobble behind the head.
	local antennae = {}
	for _, side in { -1, 1 } do
		local g = G.group()
		g.position:set(side * 0.15, 0.4, 0)
		g:add(P.limb(G.v3(0, 0, 0), G.v3(side * 0.18, 0.45, 0), 0.025, SKIN_DARK))
		local tip = G.part(G.sphere(0.08), GLOW)
		tip.position:set(side * 0.18, 0.48, 0)
		g:add(tip)
		head:add(g)
		table.insert(antennae, g)
	end

	-- Glass dome over the cockpit (transparent). TS: upper hemisphere of radius 0.62; Scene3 has
	-- no partial spheres, so it is an ellipsoid standing on y = 0 that reaches the same apex.
	local dome = G.part(G.sphere(0.62):scale(1, 0.5, 1):translate(0, 0.31, 0), DOME, { glass = true, transparency = 0.82, castShadow = false })
	dome.position.y = 0.66
	dome.scale.y = 0.55
	hover:add(dome)

	-- Arms: one waving, one holding the ray gun forward.
	local wave = G.group("arm")
	wave.position:set(-0.2, 0.32, 0)
	alien:add(wave)
	wave:add(P.limb(G.v3(0, 0, 0), G.v3(-0.35, 0.35, 0.1), 0.04, SKIN))
	local hand = G.part(G.sphere(0.07), SKIN)
	hand.position:set(-0.37, 0.38, 0.1)
	wave:add(hand)
	for _, a in { -0.5, 0, 0.5 } do
		wave:add(P.limb(G.v3(-0.37, 0.38, 0.1), G.v3(-0.37 + math.sin(a) * 0.14, 0.38 + math.cos(a) * 0.14, 0.1), 0.018, SKIN))
	end

	local gun = G.group("weapon")
	gun.position:set(0.3, 0.3, 0.3)
	alien:add(gun)
	alien:add(P.limb(G.v3(0.18, 0.3, 0), G.v3(0.3, 0.3, 0.25), 0.04, SKIN))
	local gunBody = G.part(G.cylinder(0.06, 0.08, 0.35, 8), GUN)
	gunBody.rotation.x = math.pi / 2
	gun:add(gunBody)
	-- TS: open-ended cone (the core shows inside it), built from panels.
	local emitter = funnel(0, 0.13, 0.14, 8, 2, GUN)
	emitter.rotation.x = -math.pi / 2
	emitter.position.z = 0.22
	gun:add(emitter)
	local core = G.part(G.sphere(0.06), CYAN)
	core.position.z = 0.22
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
