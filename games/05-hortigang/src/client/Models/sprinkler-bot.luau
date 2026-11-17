--!nocheck
-- Robô Irrigador, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/sprinkler-bot.ts).
--
-- A garden sprinkler that became a robot, cheerful and leaky. A light steel pump housing for a
-- body-and-head, the face on its front (box eyes in dark gauge bezels, happy brows, a big open smile and
-- a brass garden tap for a nose), on two chunky pipe legs with copper knee fittings. A turquoise
-- water tank on his back with a sight glass and a reel of green hose; on top, on a riser pipe, a
-- brass impact sprinkler head that never stops turning. Pipe arms with copper joints: a valve
-- wheel for the left hand, an orange spray gun in the right one.
--
-- His attack (the fan of jets) jerks the spray gun up with a burst of drops and the head whirls;
-- the super is the same.
--
-- Rig contract (skins and animate use these): body, torso, housing, face, eye-left, eye-right,
-- brow-left, brow, mouth, bezels, nose, tank, tank-hoops, sight-glass, tank-cap, riser, head,
-- head-spin, nozzle, coil, arm-left, arm-right, hand-left, hand-right, valve, gun, leg-left,
-- leg-right, drips, spray, patch, plus the color constants below (SPRINKLER_COLORS).
--
-- The module is a callable table: `require(script)(G, P)` builds the model; the fields
-- (SPRINKLER_COLORS, SPRINKLER_BODY, SPRINKLER_TANK, SPRINKLER_HEAD_AT) are for the skins.

local M = {}

-- One hex per role (skins recolor by value).
local TANK = 0x31cde3
local TANK_CAP = 0x1a8fa3
local HOOP = 0x8a9aa3
local GLASS = 0xbff3f8
local HOUSING = 0xc5d0d8
local HOUSING_DARK = 0x7d8f9c
local PIPE = 0xd4dce0
local FITTING = 0xe0874a
local BRASS = 0xf0b93a
local BRASS_DARK = 0xb5832a
local GAUGE = 0x3c4a54
local HOSE = 0x4fb83a
local HOSE_STRIPE = 0xb6e08a
local GUN = 0xff8a2c
local GUN_GRIP = 0x37474f
local FOOT = 0x4a5a66
local DROP = 0x8fe3ee
local PATCH = 0xa8b6be

M.SPRINKLER_COLORS = {
	tank = TANK,
	tankCap = TANK_CAP,
	hoop = HOOP,
	glass = GLASS,
	housing = HOUSING,
	housingDark = HOUSING_DARK,
	pipe = PIPE,
	fitting = FITTING,
	brass = BRASS,
	brassDark = BRASS_DARK,
	gauge = GAUGE,
	hose = HOSE,
	hoseStripe = HOSE_STRIPE,
	gun = GUN,
	gunGrip = GUN_GRIP,
	foot = FOOT,
	drop = DROP,
	patch = PATCH,
}

-- The pump housing, in the 'torso' group (model units; feet on y = 0, front +Z): a box `width` x
-- `depth` from `bottom` to `top`; the face is on its front at z = `front`, the eyes at `faceY`.
M.SPRINKLER_BODY = { width = 0.92, depth = 0.62, bottom = 0.6, top = 1.32, front = 0.36, faceY = 1.12 }
-- The water tank on his back, in the 'torso' group: a box `width` x `depth` from `bottom` to `top`,
-- centered on z. Its 'tank' group's origin is the middle of its bottom.
M.SPRINKLER_TANK = { width = 0.7, depth = 0.42, bottom = 0.56, top = 1.42, z = -0.47 }
-- Where the riser pipe meets the sprinkler head ('head' group origin), in the 'torso' group.
M.SPRINKLER_HEAD_AT = { 0, 1.9, 0.02 }

local B = M.SPRINKLER_BODY
local T = M.SPRINKLER_TANK
local W, D, B0, TOP, FRONT = B.width, B.depth, B.bottom, B.top, B.front
local HIP = 0.62

local function create(G, P)
	local S = require(script.Parent["style-farm"])(G, P)
	local function box(w, h, d, color, x, y, z)
		local m = G.part(G.box(w, h, d), color, { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	local root = G.group("sprinkler-bot")
	local body = G.group("body")
	root:add(body)

	-- Chunky pipe legs with a copper fitting at the knee, in flat steel feet.
	local legs = {}
	for _, side in { -1, 1 } do
		local leg = P.blockLeg(HIP, 0.2, PIPE, FOOT, {
			name = if side < 0 then "leg-left" else "leg-right",
			cuffColor = FITTING,
			bootWidth = 0.3,
			bootHeight = 0.18,
			bootLength = 0.4,
		})
		leg.position:set(side * 0.23, HIP, 0.04)
		body:add(leg)
		table.insert(legs, leg)
	end

	local torso = G.group("torso")
	body:add(torso)

	-- The pump housing, with a darker band around its foot and a patch over a leak on the right.
	local housing = box(W, TOP - B0, D, HOUSING, 0, (B0 + TOP) / 2, FRONT - D / 2)
	housing.name = "housing"
	torso:add(housing)
	torso:add(box(W + 0.04, 0.1, D + 0.04, HOUSING_DARK, 0, B0 + 0.05, FRONT - D / 2))
	local patch = box(0.03, 0.24, 0.3, PATCH, W / 2 + 0.015, 0.84, FRONT - D / 2 + 0.04)
	patch.name = "patch"
	patch.rotation.x = 0.25
	torso:add(patch)

	-- The tank on his back: a turquoise box with steel hoops, a sight glass and a filler cap.
	local tank = G.group("tank")
	tank.position:set(0, T.bottom, T.z)
	torso:add(tank)
	local H = T.top - T.bottom
	local tankBody = box(T.width, H, T.depth, TANK, 0, H / 2, 0)
	tank:add(tankBody)
	local hoops = G.part(
		G.merge(
			G.box(T.width + 0.04, 0.08, T.depth + 0.04):translate(0, 0.2, 0),
			G.box(T.width + 0.04, 0.08, T.depth + 0.04):translate(0, H - 0.2, 0)
		),
		HOOP,
		{ flat = true, name = "tank-hoops" }
	)
	tank:add(hoops)
	local sight = G.group("sight-glass")
	sight.position:set(T.width / 2 + 0.02, 0.32, 0)
	sight:add(box(0.04, 0.42, 0.14, HOOP))
	local level = box(0.03, 0.36, 0.08, GLASS, 0.01, 0, 0)
	sight:add(level)
	tank:add(sight)
	local cap = G.part(G.cylinder(0.1, 0.1, 0.1, 8), TANK_CAP, { name = "tank-cap" })
	cap.position:set(0.16, H + 0.05, -0.04)
	tank:add(cap)
	-- Straps that hold the tank to the housing, over the shoulders.
	torso:add(G.part(
		G.merge(
			G.box(0.12, 0.08, 0.46):translate(-0.24, TOP + 0.02, -0.2),
			G.box(0.12, 0.08, 0.46):translate(0.24, TOP + 0.02, -0.2)
		),
		HOUSING_DARK,
		{ flat = true }
	))

	-- The reel of garden hose on the left of the tank.
	local coil = G.group("coil")
	coil.position:set(-T.width / 2 - 0.08, 1.0, T.z)
	coil:add(G.part(G.cylinder(0.22, 0.22, 0.14, 12):rotateZ(math.pi / 2), HOSE))
	coil:add(G.part(G.cylinder(0.16, 0.16, 0.15, 12):rotateZ(math.pi / 2), HOSE_STRIPE))
	coil:add(G.part(G.cylinder(0.07, 0.07, 0.2, 8):rotateZ(math.pi / 2), HOUSING_DARK))
	torso:add(coil)

	-- The riser pipe and the sprinkler head on top: a brass body that turns, a nozzle aimed out and
	-- up along +X, the swinging deflector arm and its spoon on the other side.
	local HX, HY, HZ = M.SPRINKLER_HEAD_AT[1], M.SPRINKLER_HEAD_AT[2], M.SPRINKLER_HEAD_AT[3]
	local riser = G.part(
		G.merge(
			G.cylinder(0.055, 0.055, HY - TOP, 8):translate(HX, (HY + TOP) / 2, HZ),
			G.cylinder(0.1, 0.1, 0.08, 8):translate(HX, TOP + 0.04, HZ)
		),
		PIPE,
		{ name = "riser" }
	)
	torso:add(riser)
	local head = G.group("head")
	head.position:set(HX, HY, HZ)
	torso:add(head)
	local headSpin = G.group("head-spin")
	head:add(headSpin)
	headSpin:add(G.part(G.cylinder(0.13, 0.13, 0.2, 8):translate(0, 0.06, 0), BRASS))
	local nozzle = G.group("nozzle")
	nozzle.position:set(0.06, 0.1, 0)
	nozzle.rotation.z = -1.0
	nozzle:add(box(0.09, 0.42, 0.09, BRASS, 0, 0.21, 0))
	nozzle:add(box(0.13, 0.08, 0.13, BRASS_DARK, 0, 0.43, 0))
	headSpin:add(nozzle)
	local arm = G.group()
	arm.position:set(0, 0.18, 0)
	headSpin:add(arm)
	arm:add(box(0.42, 0.05, 0.06, BRASS_DARK, -0.12, 0.06, 0))
	arm:add(box(0.12, 0.06, 0.12, BRASS, -0.34, 0.03, 0))

	-- The face: box eyes in dark gauge bezels, happy brows, a tap nose and a big open smile.
	local face = G.group("face")
	face.position.z = FRONT
	torso:add(face)
	local features = P.faceKit({ width = 0.42, eye = 0.2, mood = "happy", browTilt = -0.25, mouth = "open", mouthY = -0.35 })
	features.position.y = B.faceY
	face:add(features)
	local eyes = { features:getObjectByName("eye-left"), features:getObjectByName("eye-right") }
	local bezels = G.part(
		G.merge(G.box(0.28, 0.26, 0.04):translate(-0.21, 0, 0), G.box(0.28, 0.26, 0.04):translate(0.21, 0, 0)),
		GAUGE,
		{ flat = true, name = "bezels" }
	)
	bezels.position:set(0, B.faceY - 0.01, 0.015)
	face:add(bezels)
	local nose = G.group("nose")
	nose.position:set(0, B.faceY - 0.17, 0)
	nose.rotation.z = 0.1
	nose:add(box(0.08, 0.07, 0.15, BRASS, 0, 0, 0.075))
	nose:add(box(0.08, 0.05, 0.06, BRASS_DARK, 0, -0.045, 0.13))
	face:add(nose)

	-- Arms: copper-jointed pipes. A valve wheel for the left hand; the right one holds the spray gun.
	local SHOULDER_Y = 1.16
	local arms = {}
	for _, side in { -1, 1 } do
		local a = G.group(if side < 0 then "arm-left" else "arm-right")
		a.position:set(side * (W / 2 + 0.04), SHOULDER_Y, 0.06)
		local elbow = G.v3(side * 0.16, -0.24, 0.06)
		local wrist = G.v3(side * 0.12, -0.2, 0.38)
		a:add(P.blockLimb(G.v3(0, 0, 0), elbow, 0.13, 0.13, PIPE))
		a:add(P.blockLimb(elbow, wrist, 0.12, 0.12, PIPE))
		a:add(box(0.19, 0.19, 0.19, FITTING, elbow.x, elbow.y, elbow.z))
		a:add(box(0.2, 0.2, 0.2, FITTING, 0, 0, 0))
		local hand = G.group(if side < 0 then "hand-left" else "hand-right")
		hand.position:copy(wrist)
		a:add(hand)
		torso:add(a)
		table.insert(arms, { group = a, hand = hand })
	end
	-- The valve wheel: a brass rim with a cross of spokes, facing front.
	local valve = G.group("valve")
	valve.position:set(0, 0, 0.06)
	valve:add(G.part(G.cylinder(0.15, 0.15, 0.04, 10):rotateX(math.pi / 2), BRASS_DARK))
	valve:add(G.part(G.merge(G.box(0.24, 0.05, 0.05), G.box(0.05, 0.24, 0.05)):translate(0, 0, 0.03), BRASS, { flat = true }))
	arms[1].hand:add(valve)
	-- The spray gun: an orange pistol nozzle aimed forward, its hose running back to the housing.
	local gun = G.group("gun")
	arms[2].hand:add(gun)
	local grip = box(0.08, 0.2, 0.1, GUN_GRIP, 0, -0.08, -0.02)
	grip.rotation.x = 0.35
	gun:add(grip)
	gun:add(box(0.13, 0.15, 0.36, GUN, 0, 0.04, 0.12))
	gun:add(box(0.09, 0.09, 0.14, GUN, 0, 0.04, 0.36))
	gun:add(box(0.14, 0.14, 0.05, BRASS_DARK, 0, 0.04, 0.44))
	gun:add(P.blockLimb(G.v3(0, -0.16, -0.06), G.v3(0.02, -0.24, -0.3), 0.06, 0.06, HOSE))
	gun:add(P.blockLimb(G.v3(0.02, -0.24, -0.3), G.v3(-0.12, -0.08, -0.46), 0.06, 0.06, HOSE))

	-- Drips: one from the tap, one from the patch. They fall, and start over.
	local drips = G.group("drips")
	torso:add(drips)
	local dripFrom = {}
	for _, from in { G.v3(0, B.faceY - 0.27, FRONT + 0.13), G.v3(W / 2 + 0.05, 0.74, FRONT - D / 2) } do
		local drop = G.part(S.dropGeometry(0.06), DROP, { flat = true })
		drips:add(drop)
		table.insert(dripFrom, { drop = drop, from = from })
	end

	-- The spray: drops thrown from the head's nozzle in an arc (turning with it), and a burst out of
	-- the gun when he fires.
	local spray = G.group("spray")
	headSpin:add(spray)
	local sprayDrops = {}
	for k = 1, 4 do
		local drop = G.part(S.dropGeometry(0.08), DROP, { flat = true })
		spray:add(drop)
		sprayDrops[k] = drop
	end
	local burst = G.group()
	gun:add(burst)
	local burstDrops = {}
	for k = 1, 5 do
		local drop = G.part(S.dropGeometry(0.09), DROP, { flat = true })
		burst:add(drop)
		burstDrops[k] = drop
	end
	local nozzleTip = G.v3(0.06 + math.sin(1.0) * 0.46, 0.1 + math.cos(1.0) * 0.46, 0)

	local function animate(state)
		local time = state.time
		local moving = state.moving
		local attackAge = state.attackAge or math.huge
		local dashing = state.dashing
		local spinning = state.spinning

		local freq = if moving then 10 else 2.2
		local phase = math.sin(time * freq)
		local firing = attackAge >= 0 and attackAge < 0.35
		local kick = if firing then math.sin((attackAge / 0.35) * math.pi) else 0

		-- Stiff pipe legs: a jerky march, the body bobbing over them.
		body.position.y = if moving then math.abs(phase) * 0.07 else 0
		body.rotation.y = if spinning then time * 14 else 0
		legs[1].rotation.x = if moving then phase * 0.45 else 0
		legs[2].rotation.x = if moving then -phase * 0.45 else 0
		torso.rotation:set(
			(if moving then 0.05 else 0) + (if dashing then 0.15 else 0) - kick * 0.08,
			if moving then phase * 0.06 else 0,
			if moving then phase * 0.07 else math.sin(time * 1.3) * 0.015
		)
		-- The tank sloshes: it squashes and stretches a little behind the steps.
		local slosh = if moving then math.sin(time * freq - 1.2) else math.sin(time * 2.2) * 0.3
		tank.scale:set(1 - slosh * 0.025, 1 + slosh * 0.035, 1 - slosh * 0.025)
		level.scale.y = 0.75 + slosh * 0.12

		-- The head turns all the time, in little ratchet steps; it whirls when he fires.
		local tick = time * 1.6
		local ratchet = math.floor(tick) + math.min(1, (tick % 1) * 4)
		headSpin.rotation.y = if spinning or dashing then time * 12 else ratchet * 0.6 + (if firing then attackAge * 30 else 0)
		arm.rotation.y = math.sin(time * 9) * 0.25
		arm.rotation.z = math.max(0, math.sin(time * 9)) * 0.2
		head.position.y = HY + kick * 0.08

		-- The spray from the head: drops along an arc, out from the nozzle.
		for idx, drop in sprayDrops do
			local u = (((time * 1.4 + (idx - 1) / #sprayDrops) % 1) + 1) % 1
			local reach = 0.12 + u * (if firing then 1.1 else 0.7)
			drop.position:set(
				nozzleTip.x + reach,
				nozzleTip.y + reach * 0.9 - reach * reach * (if firing then 0.7 else 1.4),
				0
			)
			drop.scale:setScalar((1 - u) * (if firing then 1.3 else 0.8) + 0.2)
		end

		-- Eyes widen with the pressure when he fires.
		for _, e in eyes do
			e.scale:set(1 + kick * 0.18, 1 + kick * 0.18, 1)
		end

		-- Arms: swinging while he walks; the gun jerks up with the jets.
		for idx, a in arms do
			local i = idx - 1
			local swing = if moving then (if i ~= 0 then phase else -phase) * 0.35 else math.sin(time * 2 + i * 1.5) * 0.04
			a.group.rotation:set(swing - (if i ~= 0 then kick * 0.5 else 0), 0, 0)
		end
		valve.rotation.z = time * (if moving then 3 else 0.8)
		burst.visible = firing
		for idx, drop in burstDrops do
			local i = idx - 1
			local spread = (i % 3) - 1
			local u = if firing then attackAge / 0.35 else 0
			local reach = 0.46 + u * (0.9 + (if i > 2 then 0.25 else 0))
			drop.position:set(spread * u * 0.35, 0.04 + u * 0.12 - u * u * 0.2, reach)
			drop.scale:setScalar(1.2 - u * 0.6)
		end

		-- Drips fall from the leaks, each at its own pace.
		for idx, d in dripFrom do
			local i = idx - 1
			local from = d.from
			local u = (((time * (0.9 + i * 0.25) + i * 0.37) % 1) + 1) % 1
			d.drop.position:set(from.x, from.y - u * u * (from.y - 0.04), from.z)
			d.drop.scale:setScalar(if u < 0.12 then u / 0.12 else 1)
		end
		coil.rotation.x = if moving then math.sin(time * freq - 0.7) * 0.12 else 0
	end

	-- The resting pose is set here, so the model is whole even if nobody animates it.
	animate({ time = 0, moving = false, attackAge = math.huge, dashing = false, spinning = false })
	return { root = root, animate = animate }
end

return setmetatable(M, {
	__call = function(_, G, P)
		return create(G, P)
	end,
})
