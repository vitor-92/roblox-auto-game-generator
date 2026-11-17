--!nocheck
-- Port of packages/client/src/models/corn-popper.ts
--
-- Milho Pipoqueiro: a corn cob in pilot goggles with popcorn hair, a striped
-- popcorn-bucket blaster and a canister on its back. Glows red and shakes as it
-- overheats; rolls as a giant popcorn ball during its super.
return function(G, P)
	local KERNEL = 0xffc928
	local KERNEL_DARK = 0xe0a800
	local HUSK = 0x7cb342
	local HUSK_DARK = 0x558b2f
	local POPCORN = 0xfff3d6
	local POPCORN_SHADE = 0xf3d98b
	local GOGGLE = 0x8d5a3b
	local LENS = 0x4dd0e1
	local STRIPE_RED = 0xe53935
	local STRIPE_WHITE = 0xfafafa
	local BARREL = 0x6d4c41
	local BOOT = 0x5d4037
	local GLOVE = 0x8d5a3b
	local HOT = 0xff3d00

	local COB_BOTTOM = 0.75
	local COB_HEIGHT = 1.35
	local COB_R = 0.4

	-- Linear blend of two hex colors (THREE.Color.lerp in sRGB-ish space).
	local function lerpHex(a, b, t)
		local ar, ag, ab = bit32.rshift(a, 16) % 256, bit32.rshift(a, 8) % 256, a % 256
		local br, bg, bb = bit32.rshift(b, 16) % 256, bit32.rshift(b, 8) % 256, b % 256
		local r = math.floor(ar + (br - ar) * t + 0.5)
		local g = math.floor(ag + (bg - ag) * t + 0.5)
		local bl = math.floor(ab + (bb - ab) * t + 0.5)
		return r * 65536 + g * 256 + bl
	end

	-- Popcorn puff: a small cluster of lumpy blobs.
	local function popcornPuff(size)
		local g = G.group()
		for _, b in { { 0, 0, 0, 1 }, { 0.6, 0.3, 0.1, 0.75 }, { -0.5, 0.35, -0.2, 0.7 }, { 0.1, 0.65, -0.3, 0.65 } } do
			local x, y, z, r = b[1], b[2], b[3], b[4]
			local blob = G.part(G.icosahedron(size * r), if r < 0.8 then POPCORN_SHADE else POPCORN, { flat = true })
			blob.position:set(x * size, y * size, z * size)
			g:add(blob)
		end
		return g
	end

	local root = G.group("corn-popper")

	-- Named parts are what skins hang their extra parts on, or hide (Skins/corn-popper.luau).
	local body = G.group("body")
	root:add(body)

	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.leg(0.78, 0.08, HUSK_DARK, BOOT, 1.15)
		l.position:set(side * 0.18, 0.78, 0)
		body:add(l)
		table.insert(legs, l)
	end

	local torso = G.group("torso")
	torso.position.y = COB_BOTTOM
	body:add(torso)

	-- Cob: kernels as boxes on a cylinder. The core and its dome get repainted when hot.
	local core = G.part(G.cylinder(COB_R * 0.92, COB_R * 0.8, COB_HEIGHT, 12), KERNEL)
	core.position.y = COB_HEIGHT / 2
	torso:add(core)
	-- TS: upper hemisphere. A full sphere works here: its lower half sinks into the core.
	local top = G.part(G.sphere(COB_R * 0.92), KERNEL)
	top.position.y = COB_HEIGHT
	torso:add(top)
	local rows = 9
	local perRow = 12
	local kernelGeos = {}
	for r = 0, rows - 1 do
		local y = 0.12 + (r / (rows - 1)) * (COB_HEIGHT - 0.2)
		local radius = COB_R * (0.8 + 0.12 * (y / COB_HEIGHT)) + 0.01
		for k = 0, perRow - 1 do
			local a = ((k + (r % 2) * 0.5) / perRow) * math.pi * 2
			table.insert(kernelGeos, G.box(0.11, 0.12, 0.06):rotateY(a):translate(math.sin(a) * radius, y, math.cos(a) * radius))
		end
	end
	local kernels = G.part(G.merge(table.unpack(kernelGeos)), KERNEL_DARK)
	torso:add(kernels)

	-- Husk leaves peeling off the bottom.
	for _, entry in { { -0.9, 0.5 }, { 0.9, 0.55 }, { 2.6, 0.4 }, { -2.5, 0.45 } } do
		local a, tilt = entry[1], entry[2]
		local husk = G.part(G.cone(0.2, 1.0, 4):translate(0, 0.5, 0), if a > 0 then HUSK else HUSK_DARK, { flat = true })
		husk.scale.z = 0.35
		husk.position:set(math.sin(a) * COB_R * 0.8, 0.1, math.cos(a) * COB_R * 0.8)
		husk.rotation:set(math.cos(a) * tilt, 0, -math.sin(a) * tilt)
		torso:add(husk)
	end

	-- Popcorn hair.
	local hair = popcornPuff(0.24)
	hair.name = "hair"
	hair.position:set(-0.05, COB_HEIGHT + 0.32, 0)
	torso:add(hair)

	-- Face: goggles on the forehead strap, one squinting eye, toothy grin.
	local face = G.group("face")
	face.position:set(0, 0.85, COB_R * 0.95)
	torso:add(face)
	local strap = G.part(G.torus(COB_R * 1.0, 0.04, 6, 20), GOGGLE)
	strap.name = "goggle-strap"
	strap.rotation.x = math.pi / 2
	strap.position:set(0, 0.28, -COB_R * 0.95)
	face:add(strap)
	for _, side in { -1, 1 } do
		local rim = G.part(G.torus(0.1, 0.035, 6, 14), GOGGLE)
		rim.name = if side < 0 then "goggle-rim-left" else "goggle-rim-right"
		rim.position:set(side * 0.13, 0.3, 0.06)
		face:add(rim)
		local lens = G.part(G.circle(0.09), LENS)
		lens.name = if side < 0 then "goggle-lens-left" else "goggle-lens-right"
		lens.position:set(side * 0.13, 0.3, 0.07)
		face:add(lens)
	end
	local le = P.eye(0.09)
	le.name = "eye-left"
	le.position:set(-0.12, 0.08, 0.02)
	face:add(le)
	local re = P.eye(0.09, { squint = true })
	re.name = "eye-right"
	re.position:set(0.12, 0.08, 0.02)
	face:add(re)
	local lb = P.brow(0.18, -0.4)
	lb.name = "brow"
	lb.position:set(-0.12, 0.17, 0.06)
	face:add(lb)
	local grin = P.teeth(0.26, 0.08, 3)
	grin.position:set(0.02, -0.1, 0.03)
	grin.rotation.z = -0.1
	face:add(grin)

	-- Canister on the back with a hose to the blaster.
	local tank = G.group("tank")
	tank.position:set(0, 0.75, -COB_R - 0.12)
	torso:add(tank)
	for i = 0, 3 do
		local band = G.part(G.cylinder(0.17, 0.17, 0.12, 10), if i % 2 ~= 0 then STRIPE_WHITE else STRIPE_RED)
		band.position.y = -0.18 + i * 0.12
		tank:add(band)
	end
	-- TS: upper hemisphere; a full sphere (its lower half is inside the bands).
	local tankCap = G.part(G.sphere(0.17), STRIPE_WHITE)
	tankCap.position.y = 0.06
	tank:add(tankCap)

	-- Blaster: striped popcorn bucket with a stubby barrel, held in front.
	local blaster = G.group("weapon")
	blaster.position:set(0.2, 0.5, 0.45)
	torso:add(blaster)
	-- TS: six 60-degree wedges of CylinderGeometry(0.2, 0.2, 0.42) alternating red/white. Scene3 has
	-- no partial cylinders: each wedge is a box filling its sixth of a hexagonal prism.
	local APOTHEM = 0.19
	for i = 0, 5 do
		local mid = ((i + 0.5) / 6) * math.pi * 2
		local len = if i % 2 ~= 0 then 0.42 else 0.416 -- Unequal ends so the end faces don't flicker.
		local seg = G.part(
			G.box(2 * APOTHEM * math.tan(math.pi / 6), len, APOTHEM):translate(0, 0, APOTHEM / 2):rotateY(mid),
			if i % 2 ~= 0 then STRIPE_WHITE else STRIPE_RED
		)
		seg.rotation.x = math.pi / 2
		blaster:add(seg)
	end
	local bucketRim = G.part(G.torus(0.2, 0.03, 6, 16), STRIPE_WHITE)
	bucketRim.position.z = 0.21
	blaster:add(bucketRim)
	local barrel = G.part(G.cylinder(0.06, 0.08, 0.4, 8), BARREL)
	barrel.rotation.x = math.pi / 2
	barrel.position.z = 0.4
	blaster:add(barrel)
	local ammo = popcornPuff(0.08)
	ammo.position:set(0, 0.15, 0.05)
	blaster:add(ammo)
	torso:add(P.limb(G.v3(0, 0.75, -COB_R - 0.05), G.v3(0.15, 0.5, 0.25), 0.035, 0x455a64))
	for _, xz in { { 0.38, 0.35 }, { 0.05, 0.55 } } do
		local glove = G.part(G.dodecahedron(0.08), GLOVE, { flat = true })
		glove.position:set(xz[1], 0.48, xz[2])
		torso:add(glove)
	end
	torso:add(P.limb(G.v3(COB_R * 0.9, 0.7, 0), G.v3(0.38, 0.48, 0.35), 0.04, HUSK_DARK))
	torso:add(P.limb(G.v3(-COB_R * 0.9, 0.7, 0.05), G.v3(0.05, 0.48, 0.55), 0.04, HUSK_DARK))

	-- Super form: a giant popcorn ball.
	local ballForm = G.group()
	ballForm.visible = false
	root:add(ballForm)
	local ballCore = G.part(G.icosahedron(0.75), POPCORN, { flat = true })
	ballCore.position.y = 0.8
	ballForm:add(ballCore)
	for i = 0, 9 do
		local puff = popcornPuff(0.16)
		local a = i * 2.4
		local yv = math.cos(i * 1.3)
		puff.position:set(math.cos(a) * 0.7 * math.sqrt(1 - yv * yv), yv * 0.7, math.sin(a) * 0.7 * math.sqrt(1 - yv * yv))
		ballCore:add(puff)
	end
	local ballEyes = G.group()
	ballEyes.position:set(0, 0.95, 0.72)
	ballForm:add(ballEyes)
	local b1 = P.eye(0.12)
	b1.position.x = -0.15
	local b2 = P.eye(0.12, { squint = true })
	b2.position.x = 0.15
	ballEyes:add(b1, b2)

	-- The resting color is whatever the core is painted with when we did not paint it ourselves,
	-- so a skin's recolor (applied to core.color) becomes the new base, like userData.base in TS.
	local baseColor = KERNEL
	local lastPainted = KERNEL

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge, dashing, heat = state.time, state.moving, state.attackAge, state.dashing, state.heat or 0
			body.visible = not dashing
			ballForm.visible = dashing
			if dashing then
				ballCore.rotation.x = time * 14
				ballForm.position.y = math.abs(math.sin(time * 12)) * 0.15
				return
			end

			local freq = if moving then 10 else 2.4
			local phase = math.sin(time * freq)
			body.position.y = if moving then math.abs(phase) * 0.1 else 0
			legs[1].rotation.x = if moving then phase * 0.6 else 0
			legs[2].rotation.x = if moving then -phase * 0.6 else 0
			local breathe = 1 + math.sin(time * 2.4) * 0.02
			torso.scale:set(1, breathe, 1)
			hair.rotation.y = math.sin(time * freq * 0.5) * 0.15

			-- Heat: kernels glow red and the whole cob rattles.
			if core.color ~= lastPainted then
				baseColor = core.color
			end
			local color = lerpHex(baseColor, HOT, math.max(0, heat - 0.3) / 0.7)
			if color ~= core.color then
				core:setColor(color)
				top:setColor(color)
			end
			lastPainted = color
			local shake = if heat > 0.6 then (heat - 0.6) * 0.12 else 0
			torso.position.x = math.sin(time * 70) * shake
			torso.rotation.z = math.sin(time * 55) * shake

			-- Recoil on each burst.
			blaster.position.z = if attackAge < 0.15 then 0.45 - (1 - attackAge / 0.15) * 0.12 else 0.45
		end,
	}
end
