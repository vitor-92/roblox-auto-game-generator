--!nocheck
-- Cebola Ninja, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/onion-ninja.ts).
--
-- A small, serious purple onion ninja: a rounded purple block head with the lines of her layers,
-- narrowing to a pointed tip with a curled sprout; a dark ninja headband across the forehead with
-- its two ends always flying behind her (there is a dramatic breeze even when she stands still),
-- narrow angry eyes under it; a purple body with a pink sash, dark gloves and boots, and a kitchen
-- knife in each hand (the right one bigger). She runs like a ninja, leaning forward with her arms
-- behind her; her super is a dash (`dashing`) and then she is a shadow for a while (`cloaked`):
-- every part, skins' extras included, is drawn see-through in the shadow's colors.
--
-- Rig contract (skins and animate use these): body, torso (feet at 0 in its coordinates; it leans
-- from the hips), bulb (the head), layers, tip, sprout, band (tied crooked: it holds band-cloth,
-- band-knot, tail-left, tail-right and the face), face, eye-left, eye-right, mouth, arm-left,
-- arm-right (they pivot at the shoulder, the arm hangs along -Y for 0.3), hand-left, hand-right,
-- grip-left, grip-right (in the fist; the knife stands along +Y in it), knife-left, knife-right,
-- leg-left, leg-right, trail, smoke, plus the colors in C. Euler 'YXZ' rotations put the Y turn on
-- an unnamed wrapper group above the named node.
return function(G, P)
	-- Colors of the model. Each logical part has its own hex, so a skin can repaint one without touching the others.
	local C = {
		bulb = 0x9b4fd1,
		layer = 0x7b3bb0,
		tip = 0x8a44c2,
		sprout = 0xb36ae6,
		sproutLeaf = 0x6f35a5,
		band = 0x3a2350,
		tail = 0x2e1b40,
		mouth = 0x4a2a4f,
		body = 0x8040b8,
		sash = 0xec5f9b,
		arm = 0x8e44c4,
		leg = 0x6a2f9a,
		hand = 0x2a2630,
		boot = 0x221c2a,
		blade = 0xcfd8dc,
		handle = 0x6d4c41,
	}

	-- The model's own effect colors.
	local GHOST = 0x4b2a80
	local GHOST_OPACITY = 0.42
	local GHOST_EYE = 0xe1bee7
	local GHOST_EYE_OPACITY = 0.8
	local SMOKE = 0x5e4b7a
	local TRAIL = 0xe1bee7

	-- Height of the hips (the body leans from here) and of the shoulders.
	local HIP = 0.36
	local SHOULDER = 0.62
	local ARM = 0.3
	-- The head: bottom, front and band height.
	local HEAD_W, HEAD_D = 0.86, 0.8
	local FRONT = HEAD_D / 2
	local BAND_Y = 1.17
	local EYE_Y = 0.95

	local function box(w, h, d, color, x, y, z)
		local m = G.part(G.box(w, h, d), color, { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	-- A little kitchen knife standing along +Y, the handle in the fist (centered on the origin).
	local function knife(size)
		local g = G.group()
		g:add(
			box(0.06 * size, 0.17 * size, 0.05 * size, C.handle),
			box(0.11 * size, 0.22 * size, 0.025, C.blade, 0.015 * size, 0.195 * size, 0),
			box(0.06 * size, 0.12 * size, 0.024, C.blade, 0.04 * size, 0.36 * size, 0)
		)
		return g
	end

	-- A strip of cloth hanging from its hinge (the origin) along -Y.
	local function ribbon(width, length)
		local hinge = G.group()
		hinge:add(box(width, length, 0.04, C.tail, 0, -length / 2, 0))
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

	-- Short legs in dark ninja boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.blockLeg(HIP, 0.2, C.leg, C.boot, { name = if side < 0 then "leg-left" else "leg-right", bootHeight = 0.18, bootWidth = 0.25, bootLength = 0.36 })
		l.position:set(side * 0.15, HIP, 0)
		body:add(l)
		table.insert(legs, l)
	end

	-- The body leans and stretches from the hips; inside 'torso' the coordinates have the feet at 0.
	local lean = G.group()
	lean.position.y = HIP
	body:add(lean)
	local torso = G.group("torso")
	torso.position.y = -HIP
	lean:add(torso)

	torso:add(box(0.56, 0.36, 0.42, C.body, 0, 0.52))
	-- Pink sash with its knot on the side.
	torso:add(box(0.6, 0.08, 0.46, C.sash, 0, 0.4), box(0.1, 0.1, 0.1, C.sash, 0.2, 0.4, 0.22))
	local sashEnd = box(0.07, 0.16, 0.03, C.sash, 0.23, 0.31, 0.24)
	sashEnd.rotation.z = 0.2
	torso:add(sashEnd)

	-- Head: the bulb, rounded at the sides and narrowing to a pointed tip.
	local bulb = G.group("bulb")
	torso:add(bulb)
	bulb:add(
		box(HEAD_W - 0.2, 0.08, HEAD_D - 0.2, C.bulb, 0, 0.67),
		box(HEAD_W, 0.56, HEAD_D, C.bulb, 0, 0.96),
		box(HEAD_W + 0.08, 0.36, HEAD_D - 0.08, C.bulb, 0, 0.96)
	)
	local tip = G.group("tip")
	torso:add(tip)
	tip:add(box(HEAD_W - 0.2, 0.14, HEAD_D - 0.2, C.tip, 0, 1.3), box(0.36, 0.1, 0.34, C.tip, 0, 1.41))
	-- The lines of her layers, down the front corners, the sides and the back.
	local layers = G.group("layers")
	torso:add(layers)
	for _, x in { -0.3, 0.3 } do
		layers:add(box(0.035, 0.5, 0.02, C.layer, x, 0.95, FRONT + 0.005), box(0.035, 0.5, 0.02, C.layer, x * 0.5, 0.95, -FRONT - 0.005))
	end
	for _, side in { -1, 1 } do
		layers:add(box(0.02, 0.34, 0.035, C.layer, side * (HEAD_W / 2 + 0.045), 0.96, 0))
	end

	-- Sprout curling out of the tip.
	local sprout = G.group("sprout")
	sprout.position:set(0, 1.45, 0)
	torso:add(sprout)
	local p1, p2, p3 = G.v3(0, 0, 0), G.v3(0.02, 0.14, -0.02), G.v3(-0.1, 0.24, -0.06)
	sprout:add(P.blockLimb(p1, p2, 0.1, 0.1, C.sprout), P.blockLimb(p2, p3, 0.07, 0.07, C.sprout))
	local leaf = P.blockLeaf(0.07, 0.18, C.sproutLeaf, 0.04)
	leaf.position:set(0.03, 0.06, 0)
	leaf.rotation.z = -0.7
	sprout:add(leaf)

	-- Ninja headband across the forehead, tied crooked.
	local bandTilt = G.group()
	bandTilt.position.y = BAND_Y
	bandTilt.rotation.z = 0.06
	torso:add(bandTilt)
	local band = G.group("band")
	band.position.y = -BAND_Y
	bandTilt:add(band)
	local cloth = box(HEAD_W + 0.12, 0.15, HEAD_D + 0.02, C.band, 0, BAND_Y)
	cloth.name = "band-cloth"
	band:add(cloth)
	local knotAt = G.v3(0, BAND_Y, -FRONT - 0.06)
	local knot = box(0.14, 0.13, 0.1, C.tail)
	knot.name = "band-knot"
	knot.position:copy(knotAt)
	band:add(knot)
	-- Its two ends, one longer than the other. Each has two pieces, so that it waves.
	local tails = {}
	for _, t in { { "tail-left", -1, 0.32, 0.28, 0.13 }, { "tail-right", 1, 0.26, 0.22, 0.11 } } do
		local name, side, first, second, width = t[1], t[2], t[3], t[4], t[5]
		local base = ribbon(width, first)
		base.name = name
		local wrap = G.group()
		wrap.position:copy(knotAt):add(G.v3(side * 0.05, 0, -0.03))
		wrap:add(base)
		local tailEnd = ribbon(width * 0.85, second)
		tailEnd.position.y = -first + 0.02
		base:add(tailEnd)
		band:add(wrap)
		table.insert(tails, { base = base, wrap = wrap, tailEnd = tailEnd, side = side })
	end

	-- Face: narrow angry eyes under the band (the brows bite into them), a tiny serious mouth.
	local face = P.faceKit({ width = 0.36, eye = 0.19, mood = "angry", mouth = "none", browTilt = 0.45, look = 0.15 })
	face.position:set(0, EYE_Y, FRONT + 0.01)
	band:add(face)
	local eyeWhites = {} -- white -> its pupil
	for _, name in { "eye-left", "eye-right" } do
		local white = face:getObjectByName(name)
		eyeWhites[white] = white.children[1]
	end
	local mouth = box(0.12, 0.035, 0.03, C.mouth, 0.02, 0.8, FRONT + 0.01)
	mouth.name = "mouth"
	mouth.rotation.z = -0.1
	torso:add(mouth)

	-- Arms with dark gloves, a kitchen knife in each fist (the right one is bigger).
	local arms = {}
	for _, side in { -1, 1 } do
		local group = G.group(if side < 0 then "arm-left" else "arm-right")
		-- Turned in YXZ order: the Y turn on a wrapper at the shoulder.
		local wrap = G.group()
		wrap.position:set(side * 0.31, SHOULDER, 0)
		wrap:add(group)
		torso:add(wrap)
		group:add(box(0.14, ARM, 0.14, C.arm, 0, -ARM / 2, 0))
		local hand = P.blockHand(0.16, C.hand)
		hand.name = if side < 0 then "hand-left" else "hand-right"
		hand.position.y = -ARM
		local grip = G.group(if side < 0 then "grip-left" else "grip-right")
		grip.position.y = -ARM
		local blade = knife(if side < 0 then 0.95 else 1.15)
		blade.name = if side < 0 then "knife-left" else "knife-right"
		grip:add(blade)
		group:add(hand, grip)
		table.insert(arms, { group = group, wrap = wrap, grip = grip, side = side })
	end

	-- Effects, see-through. Hidden ones are shrunk to nothing.
	local fx = {}
	-- Dash trail: streaks behind her, pointing back.
	local trail = G.group("trail")
	root:add(trail)
	local streaks = {}
	for _, s in { { -0.3, 0.62, 1.2 }, { 0.28, 0.78, 1.5 }, { -0.05, 1.08, 1.0 }, { 0.1, 0.45, 0.9 }, { -0.2, 0.95, 1.3 } } do
		local streak = G.part(G.box(0.08, 0.08, 1):translate(0, 0, -0.5), TRAIL, { neon = true, transparency = 1 - 0.5, castShadow = false })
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
		local puff = G.part(G.box(1.6, 1.6, 1.6), SMOKE, { transparency = 1 - 0.36, castShadow = false })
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
		lean.rotation.x = if dashing then 1.2 else (if moving then 0.45 else 0) + lunge * 0.28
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
