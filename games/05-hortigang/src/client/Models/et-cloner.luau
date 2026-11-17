--!nocheck
-- ET Clonador, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/et-cloner.ts).
--
-- A vain mad scientist of the same species as the ET Abduzidor: a big lime block head with a purple
-- headband, twin antennae with glowing balls and a little crest on top, half-shut smug eyes (one
-- brow up) and a crooked grin; a purple space suit with a pale collar, a cyan gem and gold bolts, an
-- orange belt, purple legs and boots. On his back, two cloning capsules (purple caps, cyan glass)
-- with a mini clone of himself floating in each; in his right hand a pistol with two barrels (his
-- two rays come out of it); the left hand on the hip. The super leaves a decoy drawn with this same
-- model ("et-clone"), so nothing here tells the original from the copy.
--
-- Rig contract (skins and animate use these): body, leg-left, leg-right, torso, coat (the suit),
-- coat-front (gem and bolts on the chest), collar, neck, head, headband, eye-left, eye-right, mouth,
-- quiff (the crest on top), antenna-left, antenna-right, arm-left, arm-right, weapon, strap (the
-- capsules' shoulder straps), tank (both capsules: it sways), tank-glass and tank-glass-2 (the
-- see-through glass), tank-float and tank-float-2 (bob inside the glass), mini-clone and
-- mini-clone-2, and scan: an empty group in the root that sweeps up and down the body (the Hologram
-- skin hangs its scan ring on it). Plus the colors in C.
return function(G, P)
	-- Each logical part has its own hex, so a skin can repaint one without touching the others.
	local C = {
		head = 0xa6e84e,
		lid = 0x8ccf3e, -- the half-shut eyelids
		neck = 0x93d846,
		leg = 0x6a3aa8,
		crest = 0x6fb43a, -- antenna stalks, the crest on top
		glow = 0xd2f76a, -- antenna balls
		eyeWhite = 0xfdfdfd,
		eye = 0x2a1b3d, -- pupils
		brow = 0x1d1a24,
		mouth = 0x1f2a1a,
		tooth = 0xffffff,
		band = 0x7a3fc4, -- headband
		coat = 0x8e4fd6, -- the suit and its sleeves
		collar = 0xdcd3ee, -- collar, shoulder pads, cuffs
		socket = 0xc9bde6, -- the gem's socket
		gem = 0x5ff0f5,
		button = 0xffc928, -- gold bolts and buckle
		belt = 0xf08c28,
		glove = 0x96d846, -- bare green hands
		boot = 0x4b2a85,
		gun = 0xd5dbe3,
		gunDark = 0x5e4a86,
		muzzle = 0x4dd0e1,
		vial = 0x69f0ae,
		tankCap = 0x8a4fd0,
		tankMount = 0x4a3b63, -- straps
		glass = 0x6fe3ec,
		glassShine = 0xe8fff6,
		bubble = 0xd5fff0,
		mini = 0xb8f27a,
		miniEye = 0x2a1b3e,
	}

	-- Height of the hips: the 'torso' group sits there, and everything above is measured from it.
	local HIP = 0.6
	-- The suit, in the 'torso' group: a box from y 0.02 to 0.58.
	local SUIT_W, SUIT_D = 0.62, 0.42
	local SUIT_TOP = 0.58
	-- The head, in the 'torso' group: its group sits on the collar; the skull goes from 0.04 to 0.7.
	local HEAD_Y = 0.64
	local HEAD_W, HEAD_H, HEAD_D = 0.92, 0.66, 0.72
	local FACE_Z = HEAD_D / 2
	local FACE_Y = 0.34
	local HEAD_TILT = -0.06
	-- Chin up: he looks down his nose at everybody (and the face shows from the game camera).
	local HEAD_BACK = -0.12
	-- The cloning capsules, in their own groups: the glass tube's radius and its ends.
	local CLONER_TANK = { radius = 0.17, bottom = -0.28, top = 0.3 }
	local TANK_TILT = 0.06

	local root = G.group("et-cloner")

	local body = G.group("body")
	root:add(body)

	-- Purple legs in chunky boots.
	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.blockLeg(HIP, 0.2, C.leg, C.boot, {
			name = if side < 0 then "leg-left" else "leg-right",
			bootHeight = 0.2,
			bootWidth = 0.26,
			bootLength = 0.36,
		})
		l.position:set(side * 0.15, HIP, 0)
		body:add(l)
		table.insert(legs, l)
	end

	local torso = G.group("torso")
	torso.position.y = HIP
	body:add(torso)

	-- The suit: a box with an orange belt, a pale collar and shoulder pads.
	local coat = G.part(G.box(SUIT_W, SUIT_TOP - 0.02, SUIT_D), C.coat, { flat = true })
	coat.name = "coat"
	coat.position.y = (SUIT_TOP + 0.02) / 2
	torso:add(coat)
	local belt = G.part(G.box(SUIT_W + 0.04, 0.1, SUIT_D + 0.04), C.belt, { flat = true })
	belt.position.y = 0.08
	local buckle = G.part(G.box(0.12, 0.08, 0.03), C.button, { flat = true })
	buckle.position.z = SUIT_D / 2 + 0.03
	belt:add(buckle)
	torso:add(belt)
	local collar = G.part(G.box(0.5, 0.1, 0.4), C.collar, { flat = true })
	collar.name = "collar"
	collar.position.y = SUIT_TOP + 0.02
	torso:add(collar)
	local neck = G.part(G.box(0.24, 0.08, 0.24), C.neck, { flat = true })
	neck.name = "neck"
	neck.position.y = SUIT_TOP + 0.06
	torso:add(neck)
	for _, side in { -1, 1 } do
		local pad = G.part(G.box(0.2, 0.12, SUIT_D + 0.04), C.collar, { flat = true })
		pad.position:set(side * 0.33, SUIT_TOP - 0.04, 0)
		pad.rotation.z = -side * 0.2
		torso:add(pad)
	end
	-- Cyan gem in a pale socket on the chest, with a gold bolt at each side.
	local coatFront = G.group("coat-front")
	coatFront.position:set(0, 0.36, SUIT_D / 2)
	torso:add(coatFront)
	local socket = G.part(G.box(0.2, 0.2, 0.03), C.socket, { flat = true })
	socket.position.z = 0.01
	local gem = G.part(G.box(0.13, 0.13, 0.05), C.gem, { flat = true })
	gem.position.z = 0.03
	coatFront:add(socket, gem)
	for _, side in { -1, 1 } do
		local bolt = G.part(G.box(0.06, 0.06, 0.03), C.button, { flat = true })
		bolt.position:set(side * 0.18, 0.05, 0.015)
		coatFront:add(bolt)
	end
	-- The capsules hang from two straps over the shoulders.
	local strap = G.group("strap")
	torso:add(strap)
	for _, side in { -1, 1 } do
		local front = P.blockLimb(G.v3(side * 0.2, SUIT_TOP + 0.01, SUIT_D / 2 + 0.01), G.v3(side * 0.22, 0.14, SUIT_D / 2 + 0.01), 0.07, 0.025, C.tankMount)
		strap:add(front)
	end

	-- Head: a big wide block (narrower top and chin slabs round it off), tilted: he is posing.
	local head = G.group("head")
	head.position.y = HEAD_Y
	torso:add(head)
	local skull = G.part(G.box(HEAD_W, HEAD_H, HEAD_D), C.head, { flat = true })
	skull.position.y = 0.04 + HEAD_H / 2
	local cap = G.part(G.box(HEAD_W - 0.14, 0.08, HEAD_D - 0.12), C.head, { flat = true })
	cap.position.y = 0.74
	local chin = G.part(G.box(HEAD_W - 0.22, 0.08, HEAD_D - 0.12), C.head, { flat = true })
	chin.position.y = 0.02
	head:add(skull, cap, chin)
	local headband = G.part(G.box(HEAD_W + 0.04, 0.12, HEAD_D + 0.04), C.band, { flat = true })
	headband.name = "headband"
	headband.position.y = 0.6
	head:add(headband)

	-- Half-shut smug eyes: white boxes with the lids down over the top (the left lid lower), the
	-- left brow angry and the right one raised.
	local eyes = {}
	for _, side in { -1, 1 } do
		local e = G.group(if side < 0 then "eye-left" else "eye-right")
		e.position:set(side * 0.2, FACE_Y + 0.04, FACE_Z)
		head:add(e)
		local white = G.part(G.box(0.2, 0.17, 0.05), C.eyeWhite, { flat = true })
		white.position.z = 0.025
		local pupil = G.part(G.box(0.09, 0.1, 0.03), C.eye, { flat = true })
		pupil.position:set(-side * 0.035, -0.025, 0.05)
		local glint = G.part(G.box(0.03, 0.03, 0.02), C.eyeWhite, { flat = true })
		glint.position:set(0.015, 0.02, 0.02)
		pupil:add(glint)
		local lidH = if side < 0 then 0.1 else 0.08
		local lid = G.part(G.box(0.22, lidH, 0.07), C.lid, { flat = true })
		lid.position:set(0, 0.085 - lidH / 2 + 0.01, 0.03)
		lid.rotation.z = side * 0.12
		e:add(white, pupil, lid)
		table.insert(eyes, e)
		local brow = G.part(G.box(0.24, 0.055, 0.06), C.brow, { flat = true })
		brow.name = if side < 0 then "brow-left" else "brow"
		if side < 0 then
			brow.position:set(-0.2, FACE_Y + 0.17, FACE_Z + 0.04)
			brow.rotation.z = -0.32
		else
			brow.position:set(0.2, FACE_Y + 0.21, FACE_Z + 0.04)
			brow.rotation.z = -0.12
		end
		head:add(brow)
	end
	-- Crooked grin with a row of teeth, lifted on the right.
	local mouth = G.part(G.box(0.3, 0.1, 0.04), C.mouth, { flat = true })
	mouth.name = "mouth"
	mouth.position:set(0.04, FACE_Y - 0.16, FACE_Z + 0.02)
	mouth.rotation.z = 0.14
	local teeth = G.part(G.box(0.24, 0.04, 0.02), C.tooth, { flat = true })
	teeth.position:set(0.01, 0.025, 0.02)
	mouth:add(teeth)
	head:add(mouth)

	-- A little crest on top (he styles it), and twin antennae with glowing balls behind it.
	local quiff = G.part(G.box(0.22, 0.12, 0.3), C.crest, { flat = true })
	quiff.name = "quiff"
	quiff.position:set(0.04, 0.82, -0.02)
	quiff.rotation.z = -0.25
	head:add(quiff)
	local antennae = {}
	for _, side in { -1, 1 } do
		local g = G.group(if side < 0 then "antenna-left" else "antenna-right")
		g.position:set(side * 0.22, 0.76, -0.08)
		g:add(P.blockLimb(G.v3(0, 0, 0), G.v3(side * 0.14, 0.4, -0.04), 0.06, 0.06, C.crest))
		local tip = G.part(G.sphere(0.1), C.glow)
		tip.position:set(side * 0.155, 0.47, -0.045)
		g:add(tip)
		head:add(g)
		table.insert(antennae, g)
	end

	-- Two cloning capsules on the back, a little crooked: a glass tube between purple caps, with a
	-- mini clone of himself floating in each.
	local tank = G.group("tank")
	tank.position:set(0, 0.36, -SUIT_D / 2 - 0.16)
	tank.rotation:set(-0.12, 0, TANK_TILT)
	torso:add(tank)
	local radius, bottom, top = CLONER_TANK.radius, CLONER_TANK.bottom, CLONER_TANK.top
	local floats, bubbles = {}, {}
	local firstCapsule
	for n, side in { -1, 1 } do
		local suffix = if n == 1 then "" else "-2"
		local capsule = G.group()
		capsule.position:set(side * 0.42, 0, 0)
		capsule.rotation.z = -side * 0.18
		tank:add(capsule)
		local base = G.part(G.cylinder(radius + 0.04, radius + 0.04, 0.12, 10), C.tankCap, { flat = true })
		base.position.y = bottom - 0.04
		local lid = G.part(G.cylinder(radius + 0.04, radius + 0.04, 0.1, 10), C.tankCap, { flat = true })
		lid.position.y = top + 0.03
		capsule:add(base, lid)
		local float = G.group("tank-float" .. suffix)
		capsule:add(float)
		local mini = G.group("mini-clone" .. suffix)
		float:add(mini)
		local miniHead = G.part(G.box(0.17, 0.13, 0.13), C.mini, { flat = true })
		miniHead.position.y = 0.05
		local miniBody = G.part(G.box(0.1, 0.1, 0.08), C.mini, { flat = true })
		miniBody.position.y = -0.07
		local miniEyes = G.part(G.merge(G.box(0.045, 0.035, 0.02):translate(-0.04, 0.06, 0.07), G.box(0.045, 0.035, 0.02):translate(0.04, 0.06, 0.07)), C.miniEye)
		local miniAntennae = G.part(
			G.merge(G.box(0.02, 0.08, 0.02):rotateZ(0.4):translate(-0.05, 0.15, 0), G.box(0.02, 0.08, 0.02):rotateZ(-0.4):translate(0.05, 0.15, 0)),
			C.crest
		)
		mini:add(miniHead, miniBody, miniEyes, miniAntennae)
		-- The glass: see-through, so the mini clone shows.
		local glass = G.part(G.cylinder(radius, radius, top - bottom, 10), C.glass, { transparency = 0.5, castShadow = false })
		glass.name = "tank-glass" .. suffix
		capsule:add(glass)
		local shine = G.part(G.box(0.03, (top - bottom) * 0.7, 0.012), C.glassShine)
		shine.position:set(-side * 0.06, 0, -radius + 0.01)
		capsule:add(shine)
		table.insert(floats, float)
		if n == 1 then
			firstCapsule = capsule
		end
	end
	local valve = G.part(G.box(0.08, 0.08, 0.08), C.vial, { flat = true })
	valve.position.y = top + 0.12
	firstCapsule:add(valve)
	for i = 0, 2 do
		local bubble = G.part(G.box(0.035 + i * 0.01, 0.035 + i * 0.01, 0.035 + i * 0.01), C.bubble, { flat = true })
		firstCapsule:add(bubble)
		table.insert(bubbles, bubble)
	end

	-- Right arm: holds the two-barreled pistol forward. The whole arm pivots at the shoulder.
	local shoulderY = SUIT_TOP - 0.08
	local shoulderX = SUIT_W / 2 + 0.06
	local armRight = G.group("arm-right")
	armRight.position:set(shoulderX, shoulderY, 0)
	torso:add(armRight)
	local elbowRight = G.v3(0.06, -0.24, 0.1)
	local handRight = G.v3(0.02, -0.2, 0.38)
	armRight:add(
		P.blockLimb(G.v3(), elbowRight, 0.15, 0.15, C.coat),
		P.blockLimb(elbowRight, handRight, 0.14, 0.14, C.coat)
	)
	local cuffRight = P.blockLimb(handRight:clone():lerp(elbowRight, 0.3), handRight, 0.17, 0.17, C.collar)
	local gloveRight = P.blockHand(0.17, C.glove)
	gloveRight.position:copy(handRight)
	armRight:add(cuffRight, gloveRight)

	local gun = G.group("weapon")
	gun.position:copy(handRight):add(G.v3(0, 0.1, 0.06))
	armRight:add(gun)
	local BARREL_X = 0.07
	gun:add(G.part(G.box(0.26, 0.15, 0.28), C.gun, { flat = true }))
	gun:add(G.part(
		G.merge(
			G.cylinder(0.055, 0.055, 0.34, 8):rotateX(math.pi / 2):translate(-BARREL_X, 0, 0.3),
			G.cylinder(0.055, 0.055, 0.34, 8):rotateX(math.pi / 2):translate(BARREL_X, 0, 0.3)
		),
		C.gun,
		{ flat = true }
	))
	gun:add(G.part(
		G.merge(
			G.box(0.26, 0.05, 0.3):translate(0, 0.1, -0.01),
			G.cylinder(0.075, 0.075, 0.06, 8):rotateX(math.pi / 2):translate(-BARREL_X, 0, 0.45),
			G.cylinder(0.075, 0.075, 0.06, 8):rotateX(math.pi / 2):translate(BARREL_X, 0, 0.45)
		),
		C.gunDark,
		{ flat = true }
	))
	local vial = G.part(G.box(0.08, 0.1, 0.08), C.vial, { flat = true })
	vial.position:set(0, 0.17, -0.04)
	gun:add(vial)
	-- The glowing mouths of the two barrels: they flare when he fires.
	local muzzles = {}
	for _, side in { -1, 1 } do
		local m = G.part(G.box(0.08, 0.08, 0.04), C.muzzle, { neon = true })
		m.position:set(side * BARREL_X, 0, 0.49)
		gun:add(m)
		table.insert(muzzles, m)
	end

	-- Left arm: hand on the hip. It flies open ("ta-da!") when he fires or leaves a clone.
	local armLeft = G.group("arm-left")
	armLeft.position:set(-shoulderX, shoulderY, 0)
	torso:add(armLeft)
	local elbowLeft = G.v3(-0.2, -0.2, -0.04)
	local handLeft = G.v3(-0.04, -0.38, 0.06)
	armLeft:add(P.blockLimb(G.v3(), elbowLeft, 0.15, 0.15, C.coat), P.blockLimb(elbowLeft, handLeft, 0.14, 0.14, C.coat))
	local cuffLeft = P.blockLimb(handLeft:clone():lerp(elbowLeft, 0.3), handLeft, 0.17, 0.17, C.collar)
	local gloveLeft = P.blockHand(0.17, C.glove)
	gloveLeft.position:copy(handLeft)
	armLeft:add(cuffLeft, gloveLeft)

	local scan = G.group("scan")
	root:add(scan)

	return {
		root = root,
		animate = function(state)
			local time, moving, attackAge = state.time, state.moving, state.attackAge

			-- Quick little run when moving; a slow, pleased sway when standing.
			local freq = if moving then 12 else 2.2
			local phase = math.sin(time * freq)
			body.position.y = if moving then math.abs(phase) * 0.1 else 0
			local stretch = if moving then 1 + (math.abs(phase) - 0.5) * 0.08 else 1 + phase * 0.015
			local squeeze = 1 / math.sqrt(stretch)
			torso.scale:set(squeeze, stretch, squeeze)
			legs[1].rotation.x = if moving then phase * 0.9 else 0
			legs[2].rotation.x = if moving then -phase * 0.9 else 0

			-- Firing (or leaving a clone): the pistol kicks, he leans back and shows off.
			local firing = attackAge < 0.3
			local kick = if firing then 1 - attackAge / 0.3 else 0
			local pose = if firing then math.min(1, attackAge / 0.05) * math.min(1, (0.3 - attackAge) / 0.1) else 0
			-- He leans into the run with his hips back, so that the head (and the hat) stays over the feet.
			local lean = (if moving then 0.15 else 0) - kick * 0.12
			torso.rotation.x = lean
			torso.position.z = -lean * 0.8
			torso.rotation.z = if moving then phase * 0.05 else math.sin(time * 1.1) * 0.015
			head.rotation:set(
				HEAD_BACK - (if moving then 0.1 else 0) - pose * 0.14,
				if moving then 0 else math.sin(time * 0.9) * 0.1,
				HEAD_TILT + math.sin(time * 1.3) * 0.03 - pose * 0.08
			)

			-- The twin antennae move as one (mirrored), lagging behind the head.
			local lag = math.sin(time * freq - 1) * (if moving then 0.22 else 0.05) - (if moving then 0.25 else 0) + kick * 0.45
			local spread = math.sin(time * freq * 0.5) * (if moving then 0.1 else 0.05)
			antennae[1].rotation:set(lag, 0, spread)
			antennae[2].rotation:set(lag, 0, -spread)

			-- The capsules sway late, and the mini clones bob in them.
			tank.rotation.z = TANK_TILT + math.sin(time * freq - 0.8) * (if moving then 0.09 else 0.012)
			tank.rotation.x = -0.12 + (if moving then math.sin(time * freq - 1.2) * 0.06 else 0) + kick * 0.1
			for n, float in floats do
				local offset = (n - 1) * 1.9
				float.position.y = math.sin(time * 1.7 + offset) * 0.07 + (if moving then math.sin(time * freq - 1.5) * 0.03 else 0)
				float.rotation:set(math.sin(time * 1.1 + offset) * 0.15, 3.9 + offset + time * 0.7, math.sin(time * 0.8 + offset) * 0.12)
			end
			for n, bubble in bubbles do
				local i = n - 1
				local u = (time * 0.4 + i / #bubbles) % 1
				local angle = i * 2.1 + time * 1.3
				bubble.position:set(math.sin(angle) * 0.1, CLONER_TANK.bottom + 0.04 + u * (CLONER_TANK.top - CLONER_TANK.bottom - 0.06), math.cos(angle) * 0.09)
			end

			armRight.position.z = -kick * 0.12
			armRight.rotation:set(-kick * 0.45 + (if moving then phase * 0.06 else math.sin(time * 2.2 + 1) * 0.02), 0, 0)
			local flare = if attackAge < 0.16 then 1 + (1 - attackAge / 0.16) * 2.4 else 1
			muzzles[1].scale:setScalar(flare)
			muzzles[2].scale:setScalar(flare)
			armLeft.rotation:set(
				if moving and not firing then -phase * 0.25 else 0,
				0,
				-pose * 1.05 + (if moving then 0 else math.sin(time * 2.2) * 0.02)
			)

			-- Eyes open wide for a moment when he fires.
			eyes[1].scale.y = 1 + kick * 0.25
			eyes[2].scale.y = 1 + kick * 0.25

			scan.position.y = 0.5 + (0.5 - 0.5 * math.cos(time * 2.4)) * 1.8
		end,
	}
end
