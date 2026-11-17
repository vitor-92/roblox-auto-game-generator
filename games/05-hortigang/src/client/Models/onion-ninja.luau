--!nocheck
-- Port of packages/client/src/models/onion-ninja.ts
--
-- Cebola Ninja: a small, slim onion, pointed on top (the Alho is fat and flat), with the lines of
-- her layers down the bulb. She takes herself very seriously: a black ninja headband at the height
-- of the eyes, its two ends always flying behind her (there is a dramatic breeze even when she
-- stands still), narrow determined eyes, a green sprout tied up like a bun, and a kitchen knife in
-- each hand (one bigger than the other). She runs like a ninja, leaning forward with her arms
-- behind her; her super is a dash (`dashing`) and then she is a shadow for a while (`cloaked`):
-- every part, skins' extras included, is drawn see-through in the shadow's colors.
--
-- Named parts (skins hang on them): body, torso (bulb coordinates, feet at 0; it leans from the
-- hips), bulb, layers, tip, sprout, band (tied crooked: it holds band-cloth, band-knot, tail-left,
-- tail-right and the face), face, eye-left, eye-right, mouth, arm-left, arm-right (they pivot at the
-- shoulder, the arm hangs along -Y for 0.32), hand-left, hand-right, grip-left, grip-right (in the
-- fist; the knife stands along +Y in it), knife-left, knife-right, leg-left, leg-right, trail, smoke.
--
-- Scene3 approximations: the 12-sided bulb is a stack of round slices (`onionSurface` never goes
-- inside it); Euler 'YXZ' rotations put the Y turn on an unnamed wrapper group above the named node.
return function(G, P)
	local PALETTE = G.PALETTE

	-- Colors of the model. Each logical part has its own hex, so a skin can repaint one without touching the others.
	local C = {
		bulb = 0xf3e5f5,
		layer = 0xce93d8,
		tip = 0xb98ad6,
		sprout = PALETTE.leaf500,
		sproutLeaf = 0x7cb342,
		band = 0x2a2630,
		tail = 0x232029,
		lid = 0x1c1a21,
		eye = 0xfffdf7,
		pupil = PALETTE.outline,
		mouth = 0x4a2a4f,
		arm = 0xdcc3ea,
		leg = 0xcfb2e0,
		hand = 0x3a3542,
		boot = 0x2f2b36,
		blade = PALETTE.robotSteel,
		handle = 0x6d4c41,
	}

	-- The model's own effect colors.
	local GHOST = 0x4b2a80
	local GHOST_OPACITY = 0.42
	local GHOST_EYE = 0xe1bee7
	local GHOST_EYE_OPACITY = 0.8
	local SMOKE = 0x5e4b7a
	local TRAIL = 0xe1bee7

	local TURN = math.pi * 2
	-- The bulb has this many flat sides; the front (azimuth 0) is the middle of one.
	local FACETS = 12
	local STEP = TURN / FACETS

	-- The bulb, bottom to top: {height, radius} in the 'torso' group (feet at 0). A teardrop.
	local PROFILE = {
		{ 0.25, 0.02 },
		{ 0.28, 0.24 },
		{ 0.36, 0.39 },
		{ 0.48, 0.47 },
		{ 0.62, 0.5 },
		{ 0.78, 0.49 },
		{ 0.94, 0.44 },
		{ 1.08, 0.36 },
		{ 1.2, 0.27 },
		{ 1.31, 0.19 },
		{ 1.41, 0.13 },
		{ 1.48, 0.09 },
		{ 1.51, 0.02 },
	}
	local BULB_BOTTOM = PROFILE[1][1]

	-- The headband: between these heights, a little crooked. The eyes sit on it.
	local ONION_BAND = { bottom = 0.8, top = 1.07, lift = 0.03 }
	-- Height of the hips (the body leans from here) and of the shoulders.
	local HIP = 0.34
	local SHOULDER = 0.7
	local ARM = 0.32

	local function profileRadius(y)
		if y <= BULB_BOTTOM then
			return PROFILE[1][2]
		end
		for i = 2, #PROFILE do
			local y0, r0 = PROFILE[i - 1][1], PROFILE[i - 1][2]
			local y1, r1 = PROFILE[i][1], PROFILE[i][2]
			if y <= y1 then
				return r0 + ((r1 - r0) * (y - y0)) / (y1 - y0)
			end
		end
		return PROFILE[#PROFILE][2]
	end

	-- The drawn bulb: a stack of round slices, one per step of the profile (two where the radius
	-- changes a lot), a little inside the flat facets. {bottom, top, radius} each.
	local STACK = {}
	for i = 1, #PROFILE - 1 do
		local y0, y1 = PROFILE[i][1], PROFILE[i + 1][1]
		local n = if math.abs(PROFILE[i + 1][2] - PROFILE[i][2]) > 0.1 then 2 else 1
		for k = 0, n - 1 do
			local a, b = y0 + (y1 - y0) * k / n, y0 + (y1 - y0) * (k + 1) / n
			table.insert(STACK, { a, b, profileRadius((a + b) / 2) * 0.95 })
		end
	end
	local function bulbRadius(y)
		for _, s in STACK do
			if y <= s[2] then
				return s[3]
			end
		end
		return STACK[#STACK][3]
	end

	-- The bulb is a little lopsided.
	local function lopsided(azimuth)
		return 1 + 0.03 * math.sin(azimuth + 2.1) + 0.02 * math.sin(2 * azimuth + 0.5)
	end

	-- Point on the skin of the bulb (in the 'torso' group) at height `y`, `azimuth` radians around it
	-- (0 = front, positive = toward +X), `lift` away from it. It follows the flat facets (and never
	-- goes inside the drawn stack).
	local function onionSurface(azimuth, y, lift)
		lift = lift or 0
		local f = azimuth / STEP - 0.5
		local k = math.floor(f)
		local t = f - k
		local a0 = (k + 0.5) * STEP
		local a1 = a0 + STEP
		local r0 = profileRadius(y) * lopsided(a0)
		local r1 = profileRadius(y) * lopsided(a1)
		local x = math.sin(a0) * r0 * (1 - t) + math.sin(a1) * r1 * t
		local z = math.cos(a0) * r0 * (1 - t) + math.cos(a1) * r1 * t
		local length = math.sqrt(x * x + z * z)
		if length == 0 then
			length = 1
		end
		local floor = bulbRadius(y)
		if length < floor then
			x, z = x / length * floor, z / length * floor
			length = floor
		end
		local out = lift / math.cos((t - 0.5) * STEP)
		return G.v3(x + (x / length) * out, y, z + (z / length) * out)
	end

	local function onionRadiusAt(y, azimuth)
		local p = onionSurface(azimuth or 0, y)
		return math.sqrt(p.x * p.x + p.z * p.z)
	end

	-- A whole turn of the bulb between two heights, `lift` above it: a stack of round slices.
	local function aroundGeo(bottom, top, lift)
		local ys = { bottom }
		for _, p in PROFILE do
			if p[1] > bottom + 0.015 and p[1] < top - 0.015 then
				table.insert(ys, p[1])
			end
		end
		table.insert(ys, top)
		local function widest(y)
			local r = 0
			for k = 0, 11 do
				r = math.max(r, onionRadiusAt(y, (k + 0.5) * STEP) + lift)
			end
			return r
		end
		local geos = {}
		for i = 1, #ys - 1 do
			local y0, y1 = ys[i], ys[i + 1]
			table.insert(geos, G.cylinder(widest(y1), widest(y0), y1 - y0, FACETS):translate(0, (y0 + y1) / 2, 0))
		end
		return G.merge(table.unpack(geos))
	end

	-- A flat blade standing along +Y from its heel (y = 0), cutting edge toward -X; `bend` curves it
	-- back like a katana. (An extruded outline in three.js: one slab per step here.)
	local function onionBlade(length, width, bend, color)
		bend = bend or 0
		local STEPS = 5
		local function spineAt(u)
			return width * 0.3 + bend * u * u
		end
		local function taperAt(u)
			return if u < 0.6 then 1 else 1 - ((u - 0.6) / 0.4) ^ 1.7
		end
		local geos = {}
		for i = 0, STEPS - 1 do
			local u0, u1 = i / STEPS, (i + 1) / STEPS
			local back0, back1 = spineAt(u0), spineAt(u1)
			local edge0, edge1 = back0 - width * taperAt(u0), back1 - width * math.max(taperAt(u1), 0.15)
			local h = length / STEPS
			local w = ((back0 - edge0) + (back1 - edge1)) / 2
			local cx = ((back0 + edge0) + (back1 + edge1)) / 4
			local lean = math.atan2((back1 + edge1) / 2 - (back0 + edge0) / 2, h)
			table.insert(geos, G.box(w, h * 1.04, 0.024):rotateZ(-lean):translate(cx, (u0 + u1) / 2 * length, 0))
		end
		local g = G.group()
		g:add(G.part(G.merge(table.unpack(geos)), color or C.blade, { flat = true }))
		return g
	end

	-- A little kitchen knife standing along +Y, the handle in the fist (centered on the origin).
	local function knife(size)
		local g = G.group()
		local handle = G.part(G.box(0.06 * size, 0.17 * size, 0.045 * size), C.handle, { flat = true })
		local blade = onionBlade(0.36 * size, 0.13 * size)
		blade.position.y = 0.085 * size
		g:add(handle, blade)
		return g
	end

	-- A strip of cloth hanging from its hinge (the origin) along -Y.
	local function ribbon(width, length)
		local hinge = G.group()
		local cloth = G.part(G.box(width, length, 0.035), C.tail, { flat = true })
		cloth.position.y = -length / 2
		hinge:add(cloth)
		return hinge
	end

	-- {swing forward (-) or back (+), sweep around, splay out, how far the knife folds back along the arm}.
	local function mix(a, b, t)
		return {
			a[1] + (b[1] - a[1]) * t,
			a[2] + (b[2] - a[2]) * t,
			a[3] + (b[3] - a[3]) * t,
			a[4] + (b[4] - a[4]) * t,
		}
	end

	local SLASH_SECONDS = 0.28

	local root = G.group("onion-ninja")

	local body = G.group("body")
	root:add(body)

	-- Short thin legs in dark ninja socks.
	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.leg(HIP, 0.055, C.leg, C.boot, 0.8)
		l.name = if side < 0 then "leg-left" else "leg-right"
		l.position:set(side * 0.17, HIP, 0)
		body:add(l)
		table.insert(legs, l)
	end

	-- The body leans and stretches from the hips; inside 'torso' the coordinates are the bulb's (feet at 0).
	local lean = G.group()
	lean.position.y = HIP
	body:add(lean)
	local torso = G.group("torso")
	torso.position.y = -HIP
	lean:add(torso)

	local bulbGeos = {}
	for _, s in STACK do
		table.insert(bulbGeos, G.cylinder(s[3], s[3], s[2] - s[1], FACETS):translate(0, (s[1] + s[2]) / 2, 0))
	end
	local bulb = G.part(G.merge(table.unpack(bulbGeos)), C.bulb, { flat = true })
	bulb.name = "bulb"
	torso:add(bulb)

	-- The layers of the onion: a lilac line down every edge of the bulb.
	local layerGeos = {}
	for k = 0, FACETS - 1 do
		local edge = (k + 0.5) * STEP
		local points = {}
		for _, y in { 0.31, 0.62, 0.98, 1.33 } do
			table.insert(points, onionSurface(edge, y, 0.006))
		end
		table.insert(layerGeos, G.tube(points, 0.022))
	end
	local layers = G.part(G.merge(table.unpack(layerGeos)), C.layer)
	layers.name = "layers"
	torso:add(layers)
	-- The dry pointed tip.
	local tip = G.part(aroundGeo(1.3, 1.505, 0.008), C.tip, { flat = true })
	tip.name = "tip"
	torso:add(tip)

	-- Sprout tied up like a bun: a knot and two leaves sticking out of it, crooked.
	local sprout = G.group("sprout")
	sprout.position:set(0, 1.49, 0)
	torso:add(sprout)
	local bun = G.part(G.dodecahedron(0.1), C.sprout, { flat = true })
	bun.scale:set(1.1, 0.85, 1.1)
	bun.position:set(0.01, 0.04, -0.01)
	sprout:add(bun)
	for _, l in { { 0.03, -0.03, 0.2, -0.5, -0.45 }, { -0.04, -0.02, 0.15, -0.3, 0.6 } } do
		local x, z, height, tiltX, tiltZ = l[1], l[2], l[3], l[4], l[5]
		local leaf = G.part(G.cone(0.045, height, 4), C.sproutLeaf, { flat = true })
		leaf.rotation:set(tiltX, 0, tiltZ)
		-- position, then translateY(height / 2) along the leaf's own (turned) Y axis.
		local k = height / 2
		leaf.position:set(x - k * math.sin(tiltZ), 0.07 + k * math.cos(tiltZ) * math.cos(tiltX), z + k * math.cos(tiltZ) * math.sin(tiltX))
		sprout:add(leaf)
	end

	-- Ninja headband at the height of the eyes, tied crooked.
	local bandY = (ONION_BAND.bottom + ONION_BAND.top) / 2
	local bandTilt = G.group()
	bandTilt.position.y = bandY
	bandTilt.rotation.z = 0.06
	torso:add(bandTilt)
	local band = G.group("band")
	band.position.y = -bandY
	bandTilt:add(band)
	local cloth = G.part(aroundGeo(ONION_BAND.bottom, ONION_BAND.top, ONION_BAND.lift), C.band, { flat = true })
	cloth.name = "band-cloth"
	band:add(cloth)
	local knotAt = onionSurface(math.pi, bandY, 0.07)
	local knot = G.part(G.dodecahedron(0.085), C.tail, { flat = true })
	knot.name = "band-knot"
	knot.position:copy(knotAt)
	band:add(knot)
	-- Its two ends, one longer than the other. Each has two pieces, so that it waves.
	local tails = {}
	for _, t in { { "tail-left", -1, 0.3, 0.27, 0.13 }, { "tail-right", 1, 0.25, 0.21, 0.11 } } do
		local name, side, first, second, width = t[1], t[2], t[3], t[4], t[5]
		local base = ribbon(width, first)
		base.name = name
		-- Turned in YXZ order: the Y turn on a wrapper.
		local wrap = G.group()
		wrap.position:copy(knotAt):add(G.v3(side * 0.05, 0, -0.03))
		wrap:add(base)
		local tailEnd = ribbon(width * 0.85, second)
		tailEnd.position.y = -first + 0.02
		base:add(tailEnd)
		band:add(wrap)
		table.insert(tails, { base = base, wrap = wrap, tailEnd = tailEnd, side = side })
	end

	-- Face: narrow white eyes on the band, half shut by angry lids, and a tiny serious mouth.
	local face = G.group("face")
	band:add(face)
	local eyeWhites = {} -- white -> its pupil
	for _, e in { { "eye-left", -1, 0.145, bandY - 0.005 }, { "eye-right", 1, 0.165, bandY + 0.005 } } do
		local name, side, size, y = e[1], e[2], e[3], e[4]
		local azimuth = side * 0.47
		local eyeNode = G.group(name)
		eyeNode.rotation.x = -0.18
		local wrap = G.group()
		wrap.position:copy(onionSurface(azimuth, y, 0.0))
		wrap.rotation.y = azimuth * 0.85
		wrap:add(eyeNode)
		-- The dark rim is the eye hole of the mask (it shows when a skin paints the band a light color).
		local rim = G.part(G.sphere(size), C.lid)
		rim.scale:set(1.2, 0.78, 0.5)
		rim.position.z = -0.01
		local white = G.part(G.sphere(size), C.eye)
		white.scale:set(1, 0.56, 0.6)
		local pupil = G.part(G.sphere(size * 0.4), C.pupil)
		pupil.scale:set(1, 1.5, 1)
		pupil.position:set(-side * size * 0.18, -size * 0.06, size * 0.84)
		white:add(pupil)
		eyeWhites[white] = pupil
		local lid = G.part(G.box(size * 2.3, size * 0.5, size * 0.7), C.lid, { flat = true })
		lid.position:set(0, size * 0.5, size * 0.28)
		lid.rotation.z = side * 0.3
		eyeNode:add(rim, white, lid)
		face:add(wrap)
	end
	local mouth = G.part(G.box(0.12, 0.032, 0.03), C.mouth, { flat = true })
	mouth.name = "mouth"
	mouth.position:copy(onionSurface(0.03, 0.66, 0.004))
	mouth.rotation.z = -0.1
	torso:add(mouth)

	-- Thin arms with wrapped fists, a kitchen knife in each (the right one is bigger).
	local arms = {}
	for _, side in { -1, 1 } do
		local group = G.group(if side < 0 then "arm-left" else "arm-right")
		-- Turned in YXZ order: the Y turn on a wrapper at the shoulder.
		local wrap = G.group()
		wrap.position:copy(onionSurface((side * math.pi) / 2, SHOULDER, -0.04))
		wrap:add(group)
		torso:add(wrap)
		group:add(P.limb(G.v3(0, 0, 0), G.v3(0, -ARM, 0), 0.04, C.arm))
		local hand = G.part(G.dodecahedron(0.095), C.hand, { flat = true })
		hand.name = if side < 0 then "hand-left" else "hand-right"
		hand.position.y = -ARM
		local grip = G.group(if side < 0 then "grip-left" else "grip-right")
		grip.position.y = -ARM
		local blade = knife(if side < 0 then 0.92 else 1.12)
		blade.name = if side < 0 then "knife-left" else "knife-right"
		grip:add(blade)
		group:add(hand, grip)
		table.insert(arms, { group = group, wrap = wrap, grip = grip, side = side })
	end

	-- Effects, see-through (the model's own materials in three.js). Hidden ones are shrunk to nothing.
	local fx = {}
	-- Dash trail: streaks behind her, pointing back.
	local trail = G.group("trail")
	root:add(trail)
	local streaks = {}
	for _, s in { { -0.3, 0.62, 1.2 }, { 0.28, 0.78, 1.5 }, { -0.05, 1.08, 1.0 }, { 0.1, 0.45, 0.9 }, { -0.2, 0.95, 1.3 } } do
		local streak = G.part(
			G.cone(0.07, 1, 4):rotateX(-math.pi / 2):translate(0, 0, -0.5),
			TRAIL,
			{ neon = true, transparency = 1 - 0.5, castShadow = false }
		)
		streak.position:set(s[1], s[2], -0.25)
		trail:add(streak)
		fx[streak] = true
		table.insert(streaks, { streak = streak, length = s[3] })
	end
	-- Wisps of smoke rising around the shadow.
	local smoke = G.group("smoke")
	root:add(smoke)
	local puffs = {}
	for _ = 1, 6 do
		local puff = G.part(G.icosahedron(1), SMOKE, { transparency = 1 - 0.36, castShadow = false })
		smoke:add(puff)
		fx[puff] = true
		table.insert(puffs, puff)
	end

	-- The shadow she turns into: while cloaked every part under the root (skins' extras too) takes
	-- the shadow's color and fades; the eyes stay a pale glow.
	local worn = {} -- node -> its own color
	local cloakOn = false
	local function setCloak(on)
		if not on then
			if cloakOn then
				for node, color in worn do
					node:setColor(color)
				end
				table.clear(worn)
				for _, child in root.children do
					if child ~= trail and child ~= smoke then
						child:setOpacity(1)
					end
				end
				for white, pupil in eyeWhites do
					white:setOpacity(1)
					pupil:setOpacity(1)
				end
				cloakOn = false
			end
			return
		end
		cloakOn = true
		-- Every frame while cloaked: a skin part may have been added meanwhile.
		root:traverse(function(node)
			if node.geometry and not fx[node] and worn[node] == nil then
				worn[node] = node.color
				node:setColor(if eyeWhites[node] then GHOST_EYE else GHOST)
			end
		end)
		for _, child in root.children do
			if child ~= trail and child ~= smoke then
				child:setOpacity(GHOST_OPACITY)
			end
		end
		-- Opacity multiplies down the tree: the whites end at 0.8, their pupils back at 0.42.
		for white, pupil in eyeWhites do
			white:setOpacity(GHOST_EYE_OPACITY / GHOST_OPACITY)
			pupil:setOpacity(GHOST_OPACITY / GHOST_EYE_OPACITY)
		end
	end

	local STANCE = {
		{ -0.62, 0.15, 0.55, 2.0 },
		{ -0.95, -0.1, 0.5, 2.3 },
	}
	local RUN = { 1.15, 0, 0.45, 2.95 }
	local DASH = { 1.5, 0, 0.22, 3.1 }

	local function animate(state)
		local time, moving, attackAge, dashing, cloaked = state.time, state.moving, state.attackAge, state.dashing, state.cloaked
		local freq = if dashing then 30 elseif moving then 17 else 2.4
		local phase = math.sin(time * freq)
		local slashing = attackAge >= 0 and attackAge < SLASH_SECONDS
		local u = if slashing then attackAge / SLASH_SECONDS else 1
		-- The cut is fast (done by 45% of the time), then she holds and comes back to her stance.
		local cut = 1 - (1 - math.min(1, u / 0.45)) ^ 3
		local back = if slashing then math.min(1, math.max(0, (u - 0.62) / 0.38)) ^ 2 else 1
		local lunge = if slashing then math.sin(math.min(1, u / 0.7) * math.pi) else 0

		-- Ninja run: leaning forward, quick short steps. In the dash she is almost lying on the air.
		body.position.y = if dashing then 0.3 elseif moving then math.abs(phase) * 0.05 else 0
		local stretch = if dashing
			then 1.22 + math.sin(time * 40) * 0.02
			elseif moving then 1.02 + phase * 0.03
			else 1 + phase * 0.022
		local squeeze = 1 / math.sqrt(stretch)
		lean.scale:set(squeeze, stretch, squeeze)
		lean.rotation.x = if dashing then 1.2 else (if moving then 0.5 else 0) + lunge * 0.28
		lean.rotation.z = if dashing then 0 elseif moving then phase * 0.05 else math.sin(time * 1.1) * 0.02
		-- The cut: the whole body whips around with both knives held out, and comes back.
		lean.rotation.y = if slashing and not dashing then (0.8 - cut * 1.6) * (1 - back) else 0
		for n, l in legs do
			local i = n - 1
			local side = if i == 1 then 1 else -1
			l.rotation.x = if dashing
				then 1.15 + side * 0.2 + math.sin(time * 30 + i * 2) * 0.1
				elseif moving then side * phase * 0.95
				else 0
		end

		-- Arms: knives ready when standing, behind her when running, crossing in front in the cut.
		for n, a in arms do
			local i = n - 1
			local side = a.side
			local sway = math.sin(time * freq + i * 1.7)
			local stance = STANCE[n]
			local base
			if dashing then
				base = DASH
			elseif moving then
				base = { RUN[1] + sway * 0.12, 0, RUN[3], RUN[4] }
			else
				base = { stance[1] + sway * 0.05, stance[2], stance[3] + sway * 0.03, stance[4] }
			end
			local pose = base
			local reach = 1
			if slashing and not dashing then
				-- Arms stretched out to the front and the sides, blades along them: the turn of the body does the arc.
				pose = mix({ if i == 1 then -1.42 else -1.3, side * 0.8, 0.15, 2.95 }, base, back)
				reach = 1 + 0.35 * (1 - back)
			end
			a.group.scale:setScalar(reach)
			-- rotation.set(pose[0], pose[1], side * pose[2]) in YXZ order.
			a.wrap.rotation.y = pose[2]
			a.group.rotation:set(pose[1], 0, side * pose[3])
			a.grip.rotation:set(pose[4], 0, side * (if dashing or moving then 0.1 else -0.25))
		end

		-- The ends of the headband: a dramatic breeze when standing, flying behind when running,
		-- stretched straight back in the dash.
		for n, t in tails do
			local i = n - 1
			local speed = if moving or dashing then freq * 0.55 else 3.1
			local wave = math.sin(time * speed - i * 1.3)
			local lag = math.sin(time * speed - i * 1.3 - 1.1)
			local side = t.side
			-- base.rotation.set(x, y, 0) in YXZ order: x on the ribbon, y on its wrapper.
			if dashing then
				t.base.rotation:set(math.pi / 2 - 1.2 + wave * 0.04, 0, 0)
				t.wrap.rotation.y = -side * 0.1
				t.tailEnd.rotation.x = lag * 0.05
				t.base.scale:set(1, 1.55, 1)
			elseif moving then
				t.base.rotation:set(math.pi / 2 - 0.5 + wave * 0.16, 0, 0)
				t.wrap.rotation.y = -side * 0.28 + lag * 0.08
				t.tailEnd.rotation.x = lag * 0.3
				t.base.scale:set(1, 1.1, 1)
			else
				t.base.rotation:set(0.95 + wave * 0.12, 0, 0)
				t.wrap.rotation.y = -side * 0.34
				t.tailEnd.rotation.x = 0.25 + lag * 0.2
				t.base.scale:set(1, 1, 1)
			end
		end
		sprout.rotation.z = math.sin(time * freq * 0.5 - 1) * (if moving then 0.3 else 0.08)
		sprout.rotation.x = if dashing then -0.5 elseif moving then -0.25 else 0

		-- Dash trail.
		trail.visible = dashing
		trail.scale:setScalar(if dashing then 1 else 0.001)
		if dashing then
			for n, s in streaks do
				local flicker = 0.75 + 0.25 * math.sin(time * 37 + (n - 1) * 2.1)
				s.streak.scale:set(1, 1, s.length * flicker)
			end
		end

		-- Cloaked: a see-through shadow with wisps of smoke rising around her.
		setCloak(cloaked)
		smoke.visible = cloaked
		smoke.scale:setScalar(if cloaked then 1 else 0.001)
		if cloaked then
			for n, puff in puffs do
				local i = n - 1
				local rise = (time * 0.45 + i / #puffs) % 1
				local angle = i * 2.4 + time * 0.8
				local reach = 0.42 + math.sin(i * 1.9) * 0.12
				local size = 0.06 + math.sin(rise * math.pi) * 0.1
				puff.position:set(math.sin(angle) * reach, 0.12 + rise * 1.5, math.cos(angle) * reach)
				puff.scale:set(size, size * 1.25, size)
				puff.rotation:set(time * 1.1 + i, time * 0.7, 0)
			end
		end
	end

	-- Rest pose from the start: the model is complete before the first frame.
	animate({
		time = 0,
		moving = false,
		attackAge = math.huge,
		dashing = false,
		spinning = false,
		form = "normal",
		heat = 0,
		dizzy = false,
		cloaked = false,
	})

	return { root = root, animate = animate }
end
