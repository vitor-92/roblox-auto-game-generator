--!nocheck
-- ET Cientista, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/et-scientist.ts).
--
-- The short, wide, grumpy scientist who wants everybody smaller than him. Same species as the other
-- two ETs, but the lowest and widest of the three: a huge flat lime block head with two short
-- antennae, big goggles with cyan lenses on a purple strap (the right lens much bigger than the
-- left), angry brows and an open mouth with one underbite tooth; a white lab coat over a purple
-- shirt and tie, a belt with a gold buckle and test tubes, purple gloves, trousers and boots. He
-- hugs a retro shrink cannon far too big for him: a fat body, three rings that get smaller along the
-- barrel, and a pink tip.
--
-- Rig contract (skins and animate use these): body, leg-left, leg-right, torso, apron (the lab
-- coat), apron-hem (its hem), collar (the lapels and the collar), apron-bow (the tie), badge (the
-- pocket badge), belt, vials, hold (both arms and the cannon: it kicks as one), arm-left, arm-right,
-- weapon, cannon-body, cannon-barrel (barrel and rings), muzzle (flares when he fires), cannon-tip,
-- muzzle-spin (an empty group that spins around the cannon's axis), head, skull, brain (the slab on
-- top of the head), nub-left, nub-right (the antennae), goggle-left, goggle-right, goggle-rim-left,
-- goggle-rim-right, goggle-strap, eye-left, eye-right (the lenses, with the pupils on them), mouth,
-- brow-left, brow. Plus the colors in C.
--
-- The rings flash by repainting (node:setColor) toward white.
return function(G, P)
	local PALETTE = G.PALETTE

	-- Each logical part has its own hex, so a skin can repaint one without touching the others.
	local C = {
		head = 0xa6e84e,
		brain = 0xb4ef62, -- the slab on top of the head
		lid = 0x1d1a24, -- brows
		nub = 0x6fb43a, -- antenna stalks
		nubTip = 0xd2f76a, -- antenna balls
		mouth = 0x1f2a1a,
		tongue = 0xe5737a,
		tooth = 0xffffff,
		rim = 0x4a4458, -- goggle frames
		strap = 0x5a2f94, -- goggle strap
		lens = 0x6fe6f2,
		pupil = 0x2a1b3d,
		glint = 0xfffffe,
		apron = 0xf4f6f8, -- the lab coat
		trim = 0xd9e0e8, -- its hem, lapels and collar
		sleeve = 0xeceff3,
		shirt = 0x7a3fc4,
		tie = 0x4b2a85,
		badge = PALETTE.cream,
		sign = 0xec407b,
		glove = 0x8e4fd6,
		cuff = 0x6a3aa8,
		leg = 0x5b3496,
		boot = 0x3f2470,
		belt = 0x3a2a4f,
		buckle = 0xffc928,
		cork = 0x8d6e63,
		vialPink = 0xf06292,
		vialLime = 0xc6ff00,
		vialCyan = 0x4dd0e1,
		vialOrange = PALETTE.carrot500,
		vialViolet = 0xb388ff,
		gun = 0xcfd8dc,
		gunDark = 0x5e4a86,
		ring = PALETTE.alienMint,
		tip = 0xec407a,
		cell = 0xf8bbd0,
	}

	-- Height of the hips (the legs pivot there) and of the 'torso' group (the hem of the coat).
	local HIP = 0.32
	local BASE = 0.26

	-- The lab coat, in the 'torso' group: a wide box from the hem (y 0) up to the shoulders.
	local COAT_W, COAT_H, COAT_D = 0.94, 0.56, 0.7
	local FRONT = COAT_D / 2

	-- The head, in the 'torso' group: its bottom; the skull is wide and flat.
	local HEAD_Y = 0.6
	local SKULL_W, SKULL_H, SKULL_D = 1.04, 0.56, 0.78
	local FACE_Z = SKULL_D / 2
	-- Chin up: the goggles face the game camera.
	local HEAD_BACK = -0.12
	local HEAD_TILT = 0.05

	-- The goggles, in the 'head' group. The right one is much bigger.
	local GOGGLES = {
		right = { x = 0.25, y = 0.36, size = 0.34, turn = 0.12 },
		left = { x = -0.26, y = 0.34, size = 0.26, turn = -0.12 },
	}

	-- The pivot of the arms and the cannon (the 'hold' group), in the 'torso' group.
	local HOLD = G.v3(0, 0.44, 0.12)
	-- Middle of the cannon's body, in the 'torso' group.
	local CANNON_AT = G.v3(0.08, 0.3, 0.68)
	-- The cannon, in the 'weapon' group (it points to +Z).
	local CANNON = {
		barrelFrom = 0.22,
		barrelTo = 0.7,
		rings = { { 0.36, 0.22 }, { 0.49, 0.165 }, { 0.61, 0.115 } },
		tip = 0.74,
	}
	-- The arms, in the 'torso' group: shoulder, elbow and hand.
	local ARMS = {
		right = { shoulder = G.v3(0.52, 0.46, 0.08), elbow = G.v3(0.6, 0.28, 0.3), hand = G.v3(0.36, 0.22, 0.58) },
		left = { shoulder = G.v3(-0.52, 0.46, 0.08), elbow = G.v3(-0.52, 0.26, 0.44), hand = G.v3(-0.16, 0.18, 0.86) },
	}

	local FLASH = 0xffffff

	-- Hex color `a` moved `t` of the way to `b`.
	local function lerpHex(a, b, t)
		local function channel(shift)
			local ca = bit32.band(bit32.rshift(a, shift), 255)
			local cb = bit32.band(bit32.rshift(b, shift), 255)
			return math.clamp(math.floor(ca + (cb - ca) * t + 0.5), 0, 255)
		end
		return channel(16) * 65536 + channel(8) * 256 + channel(0)
	end

	local root = G.group("et-scientist")

	local body = G.group("body")
	root:add(body)

	-- Short purple legs in big boots, poking out from under the coat.
	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.blockLeg(HIP, 0.2, C.leg, C.boot, {
			name = if side < 0 then "leg-left" else "leg-right",
			bootHeight = 0.18,
			bootWidth = 0.28,
			bootLength = 0.38,
		})
		l.position:set(side * 0.22, HIP, 0.06)
		body:add(l)
		table.insert(legs, l)
	end

	local torso = G.group("torso")
	torso.position.y = BASE
	body:add(torso)

	-- The lab coat: a wide white box with a paler hem, open over a purple shirt and tie.
	local apron = G.part(G.box(COAT_W, COAT_H, COAT_D), C.apron, { flat = true })
	apron.name = "apron"
	apron.position.y = COAT_H / 2
	torso:add(apron)
	local hem = G.part(G.box(COAT_W + 0.05, 0.12, COAT_D + 0.05), C.trim, { flat = true })
	hem.name = "apron-hem"
	hem.position.y = 0.05
	torso:add(hem)
	local shirt = G.part(G.box(0.3, 0.42, 0.03), C.shirt, { flat = true })
	shirt.position:set(0, 0.34, FRONT + 0.01)
	torso:add(shirt)
	local collar = G.group("collar")
	torso:add(collar)
	for _, side in { -1, 1 } do
		local lapel = G.part(G.box(0.13, 0.4, 0.04), C.trim, { flat = true })
		lapel.position:set(side * 0.18, 0.37, FRONT + 0.025)
		lapel.rotation.z = side * 0.3
		collar:add(lapel)
	end
	local back = G.part(G.box(0.66, 0.12, 0.34), C.trim, { flat = true })
	back.position:set(0, COAT_H + 0.02, -0.14)
	collar:add(back)
	local tie = G.group("apron-bow")
	tie.position:set(0, 0.44, FRONT + 0.035)
	torso:add(tie)
	local knot = G.part(G.box(0.09, 0.07, 0.03), C.tie, { flat = true })
	local blade = G.part(G.box(0.08, 0.22, 0.02), C.tie, { flat = true })
	blade.position.y = -0.14
	tie:add(knot, blade)
	-- Danger badge on the breast pocket (he is the danger).
	local badge = G.group("badge")
	badge.position:set(-0.32, 0.38, FRONT + 0.01)
	torso:add(badge)
	local plate = G.part(G.box(0.17, 0.15, 0.03), C.badge, { flat = true })
	local sign = G.part(G.box(0.08, 0.08, 0.02), C.sign, { flat = true })
	sign.position.z = 0.02
	sign.rotation.z = math.pi / 4
	badge:add(plate, sign)

	-- Belt with a gold buckle and test tubes, a little crooked. Each tube swings from its top.
	local belt = G.group("belt")
	belt.position.y = 0.2
	belt.rotation.z = 0.04
	torso:add(belt)
	local band = G.part(G.box(COAT_W + 0.04, 0.08, COAT_D + 0.04), C.belt, { flat = true })
	local buckle = G.part(G.box(0.12, 0.1, 0.03), C.buckle, { flat = true })
	buckle.position.z = FRONT + 0.035
	belt:add(band, buckle)
	local vials = G.group("vials")
	belt:add(vials)
	local vialSwings = {}
	for _, v in {
		{ -0.36, FRONT + 0.06, 0, C.vialPink },
		{ 0.3, FRONT + 0.06, 0, C.vialLime },
		{ COAT_W / 2 + 0.06, 0.12, math.pi / 2, C.vialCyan },
		{ -COAT_W / 2 - 0.06, -0.08, -math.pi / 2, C.vialOrange },
		{ 0.18, -FRONT - 0.06, math.pi, C.vialViolet },
	} do
		local mount = G.group()
		mount.position:set(v[1], 0.04, v[2])
		mount.rotation.y = v[3]
		local swing = G.group()
		local tube = G.part(G.box(0.08, 0.18, 0.08), v[4], { flat = true })
		tube.position.y = -0.09
		local cork = G.part(G.box(0.07, 0.05, 0.07), C.cork, { flat = true })
		cork.position.y = 0.02
		swing:add(tube, cork)
		mount:add(swing)
		vials:add(mount)
		table.insert(vialSwings, swing)
	end

	-- Head: a wide flat block on a narrower chin slab, with a paler slab on top.
	local head = G.group("head")
	head.position:set(0, HEAD_Y, 0.02)
	torso:add(head)
	local skull = G.part(G.box(SKULL_W, SKULL_H, SKULL_D), C.head, { flat = true })
	skull.name = "skull"
	skull.position.y = 0.02 + SKULL_H / 2
	local chin = G.part(G.box(SKULL_W - 0.2, 0.08, SKULL_D - 0.12), C.head, { flat = true })
	chin.position.y = 0.0
	head:add(skull, chin)
	local brain = G.part(G.box(SKULL_W - 0.16, 0.1, SKULL_D - 0.14), C.brain, { flat = true })
	brain.name = "brain"
	brain.position.y = SKULL_H + 0.06
	head:add(brain)

	-- Two short antennae with glowing balls. The left one droops.
	local nubs = {}
	for _, side in { -1, 1 } do
		local g = G.group(if side < 0 then "nub-left" else "nub-right")
		g.position:set(side * 0.28, SKULL_H + 0.08, -0.12)
		local tipEnd = G.v3(side * 0.1, if side < 0 then 0.2 else 0.26, 0)
		g:add(P.blockLimb(G.v3(), tipEnd, 0.06, 0.06, C.nub))
		local tip = G.part(G.sphere(0.085), C.nubTip)
		tip.position:copy(tipEnd):add(G.v3(side * 0.01, 0.06, 0))
		g:add(tip)
		head:add(g)
		table.insert(nubs, g)
	end

	-- Goggles: two square frames on a purple strap. Each lens is the eye, with a pupil on it; the
	-- right one is huge.
	local strap = G.part(G.box(SKULL_W + 0.04, 0.12, SKULL_D + 0.04), C.strap, { flat = true })
	strap.name = "goggle-strap"
	strap.position.y = 0.37
	head:add(strap)
	local pupils = {}
	for _, which in { "left", "right" } do
		local g = GOGGLES[which]
		local goggle = G.group("goggle-" .. which)
		goggle.position:set(g.x, g.y, FACE_Z)
		goggle.rotation.y = g.turn
		head:add(goggle)
		local rim = G.part(G.box(g.size + 0.08, g.size + 0.06, 0.12), C.rim, { flat = true })
		rim.name = "goggle-rim-" .. which
		rim.position.z = 0.04
		goggle:add(rim)
		local eye = G.part(G.box(g.size, g.size * 0.9, 0.04), C.lens, { flat = true })
		eye.name = "eye-" .. which
		eye.position.z = 0.09
		goggle:add(eye)
		local big = which == "right"
		local s = g.size
		local pupil = G.part(G.box(s * 0.32, s * 0.34, 0.02), C.pupil, { flat = true })
		pupil.position:set(if big then -s * 0.12 else s * 0.14, -s * 0.06, 0.025)
		eye:add(pupil)
		local glint = G.part(G.box(s * 0.12, s * 0.12, 0.02), C.glint, { flat = true })
		glint.position:set(s * 0.06, s * 0.08, 0.01)
		pupil:add(glint)
		table.insert(pupils, pupil)
	end
	-- Grumpy brows over the goggles, slanting down toward the nose.
	local brows = {}
	for _, side in { -1, 1 } do
		local brow = G.part(G.box(0.28, 0.07, 0.06), C.lid, { flat = true })
		brow.name = if side < 0 then "brow-left" else "brow"
		brow.position:set(side * 0.25, 0.58, FACE_Z + 0.02)
		brow.rotation.z = side * 0.32
		head:add(brow)
		table.insert(brows, brow)
	end

	-- An open, shouting mouth with one underbite tooth, pushed to the side by the big lens.
	local mouth = G.part(G.box(0.3, 0.13, 0.04), C.mouth, { flat = true })
	mouth.name = "mouth"
	mouth.position:set(-0.08, 0.12, FACE_Z + 0.02)
	mouth.rotation.z = -0.08
	local tongue = G.part(G.box(0.16, 0.05, 0.02), C.tongue, { flat = true })
	tongue.position:set(-0.03, -0.03, 0.02)
	local tooth = G.part(G.box(0.06, 0.07, 0.02), C.tooth, { flat = true })
	tooth.position:set(0.08, -0.03, 0.025)
	mouth:add(tongue, tooth)
	head:add(mouth)

	-- Both arms hug the cannon; arms and cannon kick as one, around the shoulders.
	local hold = G.group("hold")
	hold.position:copy(HOLD)
	torso:add(hold)
	for _, which in { "left", "right" } do
		local a = ARMS[which]
		local arm = G.group("arm-" .. which)
		arm.position:copy(a.shoulder):sub(HOLD)
		hold:add(arm)
		local bend = a.elbow:clone():sub(a.shoulder)
		local fist = a.hand:clone():sub(a.shoulder)
		local wrist = fist:clone():lerp(bend, 0.3)
		arm:add(P.blockLimb(G.v3(), bend, 0.2, 0.2, C.sleeve), P.blockLimb(bend, wrist, 0.18, 0.18, C.sleeve))
		-- Thick rubber gloves with a wide cuff.
		local cuff = P.blockLimb(wrist:clone():lerp(bend, 0.15), fist:clone():lerp(wrist, 0.4), 0.21, 0.21, C.cuff)
		local glove = P.blockHand(0.22, C.glove)
		glove.position:copy(fist)
		arm:add(cuff, glove)
	end

	-- The shrink cannon, crooked in his arms.
	local cannon = G.group("weapon")
	cannon.position:copy(CANNON_AT):sub(HOLD)
	cannon.rotation:set(-0.04, 0, -0.08)
	hold:add(cannon)
	local cannonBody = G.group("cannon-body")
	cannon:add(cannonBody)
	local shell = G.part(G.box(0.46, 0.4, 0.52), C.gun, { flat = true })
	local stripe = G.part(G.box(0.48, 0.1, 0.54), C.gunDark, { flat = true })
	stripe.position.y = -0.06
	cannonBody:add(shell, stripe)
	cannonBody:add(G.part(
		G.merge(
			-- Rear cap, a fin on top (every retro ray gun has one) and the grip.
			G.box(0.3, 0.28, 0.1):translate(0, 0, -0.3),
			G.box(0.05, 0.16, 0.3):translate(0, 0.27, -0.1),
			G.box(0.1, 0.2, 0.1):rotateX(0.3):translate(0, -0.27, -0.08)
		),
		C.gunDark,
		{ flat = true }
	))
	-- Energy cell: a pink bulb on top.
	local cell = G.part(G.box(0.14, 0.12, 0.14), C.cell, { flat = true })
	cell.position:set(0.1, 0.25, 0.1)
	cannonBody:add(cell)
	local barrel = G.group("cannon-barrel")
	cannon:add(barrel)
	local barrelFrom, barrelTo = CANNON.barrelFrom, CANNON.barrelTo
	local tube = G.part(G.cylinder(0.07, 0.07, barrelTo - barrelFrom, 8):rotateX(math.pi / 2), C.gunDark, { flat = true })
	tube.position.z = (barrelFrom + barrelTo) / 2
	barrel:add(tube)
	-- Three rings, each smaller than the one before. They flash in turn (each repainted on its own;
	-- its resting color follows whatever a skin painted it).
	local rings = {}
	for _, r in CANNON.rings do
		local z, radius = r[1], r[2]
		local ring = G.part(G.cylinder(radius, radius, 0.06, 10):rotateX(math.pi / 2), C.ring, { flat = true })
		ring.position.z = z
		barrel:add(ring)
		table.insert(rings, { ring = ring, base = nil, painted = nil })
	end
	local muzzle = G.group("muzzle")
	muzzle.position.z = CANNON.tip
	cannon:add(muzzle)
	local tip = G.part(G.sphere(0.1), C.tip)
	tip.name = "cannon-tip"
	muzzle:add(tip)
	local muzzleSpin = G.group("muzzle-spin")
	muzzle:add(muzzleSpin)

	local function animate(state)
		local time, moving, attackAge = state.time, state.moving, state.attackAge
		-- Short, hurried little steps when moving; a grumpy huff when standing.
		local freq = if moving then 17 else 2.4
		local phase = math.sin(time * freq)
		-- Firing: the cannon kicks, the rings flash one after the other, and he nearly falls on his back.
		local firing = attackAge < 0.3
		local kick = if firing then 1 - attackAge / 0.3 else 0
		local topple = if firing then math.sin(math.pi * (attackAge / 0.3) ^ 0.6) else 0

		body.position:set(0, if moving then math.abs(phase) * 0.05 else 0, -topple * 0.05)
		body.rotation.x = -topple * 0.24
		local stretch = if moving then 1 + (math.abs(phase) - 0.5) * 0.07 else 1 + phase * 0.022
		local squeeze = 1 / math.sqrt(stretch)
		torso.scale:set(squeeze, stretch, squeeze)
		torso.rotation:set(if moving then 0.08 else 0, 0, if moving then phase * 0.09 else math.sin(time * 1.1) * 0.012)
		-- One foot stays on the ground, the other flies up.
		legs[1].rotation.x = (if moving then phase * 0.8 else 0) + topple * 0.24
		legs[2].rotation.x = (if moving then -phase * 0.8 else 0) - topple * 0.8

		head.rotation:set(
			HEAD_BACK + topple * 0.1 + (if moving then 0.05 else math.sin(time * 1.2) * 0.02),
			if moving then 0 else math.sin(time * 0.8) * 0.08,
			HEAD_TILT + (if moving then -phase * 0.06 else math.sin(time * 1.3) * 0.02)
		)
		for n, nub in nubs do
			local i = n - 1
			local side = if i == 1 then 1 else -1
			nub.rotation.z = side * (math.sin(time * freq - 1 - i) * (if moving then 0.3 else 0.07) + topple * 0.6)
		end
		-- The big eye pops and the brows fly up when the cannon goes off.
		pupils[2].scale:setScalar(1 - topple * 0.4)
		pupils[1].scale:setScalar(1 - topple * 0.2)
		for n, brow in brows do
			local side = if n == 1 then -1 else 1
			brow.position.y = 0.58 + topple * 0.06
			brow.rotation.z = side * (0.32 - topple * 0.5)
		end

		-- The cannon is too heavy: it bobs late when he runs, and swings up when it kicks.
		local sway = if moving then math.sin(time * freq * 0.5 - 0.6) * 0.13 else math.sin(time * 2.4 + 1) * 0.02
		hold.rotation:set(sway - kick * 0.35 + topple * 0.15, if moving then math.sin(time * freq * 0.5) * 0.06 else 0, 0)
		hold.position:set(HOLD.x, HOLD.y, HOLD.z - kick * 0.12)
		for n, r in rings do
			local i = n - 1
			local since = attackAge - (0.02 + i * 0.045)
			local glow = if since < 0 or since > 0.14 then 0 elseif since < 0.02 then since / 0.02 else 1 - (since - 0.02) / 0.12
			r.ring.scale:set(1 + glow * 0.3, 1 + glow * 0.3, 1)
			-- Its resting color: whatever it was painted (a skin's recolor) since we last painted it.
			if r.ring.color ~= r.painted then
				r.base = r.ring.color
			end
			local color = lerpHex(r.base, FLASH, glow * 0.85)
			r.painted = color
			r.ring:setColor(color)
		end
		local flare = if attackAge < 0.18 then (1 - attackAge / 0.18) * 0.9 else 0
		muzzle.scale:setScalar(1 + flare + math.sin(time * 5) * 0.05)
		muzzleSpin.rotation.z = time * 11
		cell.scale:setScalar(1 + math.sin(time * 5 + 1) * 0.06 + kick * 0.3)

		for n, swing in vialSwings do
			local i = n - 1
			swing.rotation.x = 0.3 + math.sin(time * freq - i * 1.3) * (if moving then 0.28 else 0.03) + topple * 0.35
		end
	end

	-- Rest pose from the start: the model is complete before any `animate`.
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
