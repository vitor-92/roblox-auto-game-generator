--!nocheck
-- Port of packages/client/src/models/sprinkler-bot.ts
--
-- Robô Irrigador: a garden sprinkler that became a robot, cheerful and leaky. A galvanized pump
-- housing on two copper-jointed pipe legs, a turquoise water tank on his back with a sight glass,
-- and on top, on a tall riser, a brass impact sprinkler head that never stops turning (his hat,
-- his antenna, his pride). Pressure gauges for eyes, a dripping garden tap for a nose, a coil of
-- green hose hung on the tank, a valve wheel for a left hand and a spray gun in the right one.
--
-- His attack (the fan of jets) jerks the spray gun up with a burst of drops, the gauges jump and
-- the head whirls; the super is the same, and the head spits a ring of drops.
--
-- Named parts (skins hang on them): body, torso, housing, face, eye-left, eye-right, needles, nose,
-- mouth, tank, tank-hoops, sight-glass, tank-cap, riser, head, head-spin, nozzle, coil, arm-left,
-- arm-right, hand-left, hand-right, gun, leg-left, leg-right, drips, spray, patch.
--
-- The module is a callable table: `require(script)(G, P)` builds the model; the fields are the
-- exports of the TS file (colors and dimensions) for the skins.
-- Approximations: RoundedBoxGeometry -> box; the tank's LatheGeometry -> a straight barrel, a
-- shoulder ring and a flat lid (three cylinders); the elliptical foot flange (scale.z 1.3) stays
-- round (Roblox cylinders cannot be elliptical); the deflector spring (a torus stretched along Y)
-- is one short cylinder; the gun hose (TubeGeometry along a CatmullRomCurve3) is a tube through 6
-- points sampled from the same curve.

local M = {}

local PALETTE = {
	robotSteel = 0xb0bec5,
	water500 = 0x2ec4d6,
}

-- Each logical part has its own hex, so a skin can repaint one without touching the others.
local TANK = PALETTE.water500
local TANK_CAP = 0x1f97a8
local HOOP = 0x8a9aa3
local GLASS = 0xbff3f8
local HOUSING = PALETTE.robotSteel
local HOUSING_DARK = 0x78909c
local PIPE = 0xc7d0d4
local FITTING = 0xc27a46
local BRASS = 0xd4a73a
local BRASS_DARK = 0x9c7424
local GAUGE = 0x5f7480
local LENS = 0xfdf6e3
local NEEDLE = 0x263238
local GRILL = 0x2f3c43
local HOSE = 0x5a9e3a
local HOSE_STRIPE = 0xb6d98a
local GUN = 0xf28b2c
local GUN_GRIP = 0x37474f
local FOOT = 0x455a64
local BOLT = 0x607d8b
local DROP = 0x8fe3ee
local PATCH = 0x9fb0b8

-- The colors of the original model, by part (skins repaint them: Skins/sprinkler-bot.luau).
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
	lens = LENS,
	needle = NEEDLE,
	grill = GRILL,
	hose = HOSE,
	hoseStripe = HOSE_STRIPE,
	gun = GUN,
	gunGrip = GUN_GRIP,
	foot = FOOT,
	bolt = BOLT,
	drop = DROP,
	patch = PATCH,
}

-- The pump housing, in the 'torso' group: a box `width` x `depth` from `bottom` to `top`; the face is at z = `front`.
M.SPRINKLER_BODY = { width = 0.8, depth = 0.56, bottom = 0.5, top = 1.12, front = 0.36 }
-- The water tank on his back, in the 'torso' group: a standing barrel.
M.SPRINKLER_TANK = { radius = 0.34, bottom = 0.46, top = 1.42, z = -0.46 }
-- Where the riser pipe meets the sprinkler head ('head' group origin), in the 'torso' group.
M.SPRINKLER_HEAD_AT = { 0, 1.68, 0.06 }
local SCALE = 1.15

local W, D = M.SPRINKLER_BODY.width, M.SPRINKLER_BODY.depth
local B0, TOP, FRONT = M.SPRINKLER_BODY.bottom, M.SPRINKLER_BODY.top, M.SPRINKLER_BODY.front
local T = M.SPRINKLER_TANK

-- A point on a CatmullRomCurve3 through `pts` (G.v3 list) at u in [0, 1] (uniform; the ends are
-- extrapolated like Three's open curve).
local function catmullRom(G, pts, u)
	local n = #pts
	local p = (n - 1) * u
	local i = math.min(math.floor(p), n - 2)
	local w = p - i
	local p1, p2 = pts[i + 1], pts[i + 2]
	local p0 = pts[i] or G.v3(2 * p1.x - p2.x, 2 * p1.y - p2.y, 2 * p1.z - p2.z)
	local p3 = pts[i + 3] or G.v3(2 * p2.x - p1.x, 2 * p2.y - p1.y, 2 * p2.z - p1.z)
	local function axis(a, b, c, d)
		local v0, v1 = (c - a) * 0.5, (d - b) * 0.5
		local w2, w3 = w * w, w * w * w
		return (2 * b - 2 * c + v0 + v1) * w3 + (-3 * b + 3 * c - 2 * v0 - v1) * w2 + v0 * w + b
	end
	return G.v3(
		axis(p0.x, p1.x, p2.x, p3.x),
		axis(p0.y, p1.y, p2.y, p3.y),
		axis(p0.z, p1.z, p2.z, p3.z)
	)
end

local function create(G, P)
	local F = require(script.Parent["farm-parts"])(G, P)

	-- A drop of water, pointy on top.
	local function dropGeometry(size)
		return G.merge(
			G.sphere(size),
			G.cone(size * 0.86, size * 1.5, 6):translate(0, size * 0.95, 0)
		)
	end

	local root = G.group("sprinkler-bot")

	local body = G.group("body")
	body.scale:setScalar(SCALE)
	root:add(body)

	-- Pipe legs with a copper elbow at the knee and a flange for a foot.
	local HIP = B0 + 0.06
	local legs = {}
	for _, side in { -1, 1 } do
		local leg = G.group(if side < 0 then "leg-left" else "leg-right")
		leg.position:set(side * 0.22, HIP, 0.02)
		local knee = G.v3(side * 0.06, -0.26, 0.1)
		local ankle = G.v3(side * 0.06, -HIP + 0.1, 0.02)
		leg:add(P.limb(G.v3(0, 0, 0), knee, 0.055, PIPE))
		leg:add(P.limb(knee, ankle, 0.055, PIPE))
		local elbow = G.part(G.sphere(0.085), FITTING, { flat = true })
		elbow.position:copy(knee)
		-- TS: scale.z 1.3 makes the flange oval; a Roblox cylinder stays round.
		local foot = G.part(G.cylinder(0.12, 0.15, 0.09, 8), FOOT, { flat = true })
		foot.scale.z = 1.3
		foot.position:set(side * 0.06, -HIP + 0.045, 0.06)
		local nut = G.part(G.cylinder(0.075, 0.075, 0.06, 6), FITTING, { flat = true })
		nut.position:set(side * 0.06, -HIP + 0.12, 0.02)
		leg:add(elbow, foot, nut)
		body:add(leg)
		table.insert(legs, leg)
	end

	local torso = G.group("torso")
	body:add(torso)

	-- The pump housing.
	local housing = G.part(G.box(W, TOP - B0, D), HOUSING, { flat = true, name = "housing" })
	housing.position:set(0, (B0 + TOP) / 2, FRONT - D / 2)
	torso:add(housing)
	local band = G.part(G.box(W + 0.02, 0.08, D + 0.02), HOUSING_DARK, { flat = true })
	band.position:set(0, B0 + 0.07, FRONT - D / 2)
	torso:add(band)

	-- The tank on his back: a turquoise barrel with steel hoops, a sight glass and a filler cap.
	local tank = G.group("tank")
	tank.position:set(0, T.bottom, T.z)
	torso:add(tank)
	local H = T.top - T.bottom
	-- TS: a LatheGeometry through (0.9r, 0), (r, 0.06), (r, H - 0.06), (0.82r, H + 0.05), (0, H + 0.08).
	-- Here: the straight barrel (the 6% bottom bevel dropped), the shoulder at its mean radius and a
	-- flat lid for the shallow dome.
	tank:add(
		G.part(
			G.merge(
				G.cylinder(T.radius, T.radius, H - 0.06, 12):translate(0, (H - 0.06) / 2, 0),
				G.cylinder(T.radius * 0.91, T.radius * 0.91, 0.11, 12)
					:translate(0, H - 0.06 + 0.055, 0),
				G.cylinder(T.radius * 0.5, T.radius * 0.5, 0.03, 12):translate(0, H + 0.065, 0)
			),
			TANK,
			{ flat = true }
		)
	)
	local hoopGeos = {}
	for _, y in { 0.2, H - 0.2 } do
		table.insert(
			hoopGeos,
			G.cylinder(T.radius + 0.025, T.radius + 0.025, 0.07, 12):translate(0, y, 0)
		)
	end
	local hoops =
		G.part(G.merge(table.unpack(hoopGeos)), HOOP, { flat = true, name = "tank-hoops" })
	tank:add(hoops)
	-- The sight glass on the right side shows the water level (it sloshes).
	local sight = G.group("sight-glass")
	sight.position:set(T.radius * 0.72, 0.28, -T.radius * 0.72)
	sight.rotation.y = math.pi * 0.75
	sight:add(G.part(G.box(0.1, 0.46, 0.04):translate(0, 0.23, 0), HOOP, { flat = true }))
	local level = G.part(G.box(0.06, 0.4, 0.03):translate(0, 0.2, 0.02), GLASS)
	level.position.y = 0.03
	sight:add(level)
	tank:add(sight)
	local cap = G.part(G.cylinder(0.09, 0.11, 0.1, 8), TANK_CAP, { flat = true, name = "tank-cap" })
	cap.position:set(0.1, H + 0.1, -0.06)
	cap.rotation.z = -0.2
	tank:add(cap)
	-- Straps that hold the tank to the housing.
	local strapGeos = {}
	for _, side in { -1, 1 } do
		table.insert(
			strapGeos,
			G.box(0.07, 0.07, 0.42):translate(side * 0.24, TOP - 0.1, T.z + 0.32)
		)
	end
	torso:add(G.part(G.merge(table.unpack(strapGeos)), HOUSING_DARK, { flat = true }))

	-- The coil of garden hose hung on the left of the tank.
	local coil = G.group("coil")
	coil.position:set(-T.radius - 0.08, 0.86, T.z + 0.02)
	coil.rotation:set(0, 0, 0.15)
	local coilGeos = {}
	for i = 0, 2 do
		coilGeos[i + 1] = G.torus(0.19 - i * 0.012, 0.042, 5, 12)
			:rotateY(math.pi / 2)
			:translate(-i * 0.065, -i * 0.01, 0)
	end
	coil:add(G.part(G.merge(table.unpack(coilGeos)), HOSE, { flat = true }))
	coil:add(G.part(G.box(0.05, 0.05, 0.32):rotateX(0.2):translate(-0.065, 0.2, 0), HOSE_STRIPE))
	coil:add(G.part(G.box(0.16, 0.05, 0.05):translate(0.06, 0.2, 0), HOUSING_DARK, { flat = true }))
	torso:add(coil)

	-- The riser pipe and the sprinkler head on top: a brass body that turns, a nozzle aimed out and
	-- up on one side, the swinging deflector arm and its spring on the other.
	local HX, HY, HZ = M.SPRINKLER_HEAD_AT[1], M.SPRINKLER_HEAD_AT[2], M.SPRINKLER_HEAD_AT[3]
	local riser = G.part(
		G.merge(
			G.cylinder(0.045, 0.045, HY - TOP, 6):translate(HX, (HY + TOP) / 2, HZ),
			G.cylinder(0.08, 0.09, 0.08, 6):translate(HX, TOP + 0.04, HZ),
			G.cylinder(0.065, 0.065, 0.06, 6):translate(HX, (HY + TOP) / 2 + 0.05, HZ)
		),
		PIPE,
		{ flat = true, name = "riser" }
	)
	riser.rotation.z = 0.04
	torso:add(riser)
	local head = G.group("head")
	head.position:set(HX + 0.02, HY, HZ)
	torso:add(head)
	local headSpin = G.group("head-spin")
	head:add(headSpin)
	headSpin:add(
		G.part(G.cylinder(0.09, 0.11, 0.16, 8):translate(0, 0.04, 0), BRASS, { flat = true })
	)
	local nozzle = G.group("nozzle")
	nozzle.position:set(0.06, 0.08, 0)
	nozzle.rotation.z = -1.0
	nozzle:add(G.part(G.cylinder(0.045, 0.06, 0.4, 6):translate(0, 0.2, 0), BRASS, { flat = true }))
	nozzle:add(
		G.part(G.cylinder(0.075, 0.05, 0.08, 6):translate(0, 0.42, 0), BRASS_DARK, { flat = true })
	)
	headSpin:add(nozzle)
	-- The deflector arm: a bent rod over the top, a spoon at the end, and the spring that snaps it back.
	local arm = G.group()
	arm.position:set(0, 0.14, 0)
	headSpin:add(arm)
	arm:add(
		G.part(
			G.merge(
				G.box(0.42, 0.04, 0.05):translate(-0.12, 0.06, 0),
				G.box(0.04, 0.12, 0.05):translate(0.08, 0.01, 0)
			),
			BRASS_DARK,
			{ flat = true }
		)
	)
	local spoon = G.part(G.sphere(0.08):scale(1, 0.6, 1), BRASS, { flat = true })
	spoon.position:set(-0.34, 0.04, 0)
	arm:add(spoon)
	-- TS: TorusGeometry(0.035, 0.014) lying flat, stretched 3x along Y (a coil); one short cylinder here.
	arm:add(G.part(G.cylinder(0.042, 0.042, 0.084, 8):translate(0, 0.02, 0), PIPE))

	-- The face: gauges for eyes (one big, one small, with twitchy needles on top), a garden tap for a
	-- nose, and a little grill for a grin.
	local face = G.group("face")
	face.position.z = FRONT
	torso:add(face)
	local eyes = {}
	for _, e in { { "eye-left", -0.19, 0.9, 0.15 }, { "eye-right", 0.21, 0.93, 0.115 } } do
		local name, x, y, size = e[1], e[2], e[3], e[4]
		local light = F.headlight(size, { housing = GAUGE, lens = LENS })
		local group = light.group
		group.name = name
		group.position:set(x, y, -0.04)
		group.rotation.x = -0.22
		face:add(group)
		table.insert(eyes, { group = group, ball = light.ball, size = size })
	end
	local needles = G.group("needles")
	face:add(needles)
	local needleArms = {}
	for _, e in eyes do
		local pivot = G.group()
		pivot.position:set(e.group.position.x, e.group.position.y + e.size * 1.2, 0.1)
		local needle =
			G.part(G.box(0.025, e.size * 0.7, 0.02):translate(0, e.size * 0.35, 0), NEEDLE)
		pivot:add(needle)
		needles:add(pivot)
		table.insert(needleArms, pivot)
	end
	-- The tap: a brass spout bent down, with its handle on top.
	local nose = G.group("nose")
	nose.position:set(0.01, 0.73, 0.02)
	nose.rotation.z = 0.12
	nose:add(
		G.part(
			G.cylinder(0.05, 0.06, 0.18, 6):rotateX(math.pi / 2):translate(0, 0, 0.08),
			BRASS,
			{ flat = true }
		)
	)
	nose:add(
		G.part(G.cylinder(0.05, 0.045, 0.12, 6):translate(0, -0.04, 0.17), BRASS, { flat = true })
	)
	nose:add(G.part(G.cylinder(0.06, 0.06, 0.04, 6):translate(0, -0.1, 0.17), BRASS_DARK))
	local tap = G.part(
		G.merge(
			G.torus(0.07, 0.018, 4, 8):rotateX(math.pi / 2),
			G.box(0.14, 0.02, 0.02),
			G.box(0.02, 0.02, 0.14),
			G.cylinder(0.015, 0.015, 0.08, 4):translate(0, -0.04, 0)
		):translate(0, 0.1, 0.08),
		BRASS_DARK
	)
	nose:add(tap)
	face:add(nose)
	local mouthGeos = {}
	for _, i in { -2, -1, 0, 1, 2 } do
		table.insert(
			mouthGeos,
			G.box(0.05, 0.08 - math.abs(i) * 0.01, 0.03)
				:translate(i * 0.075, -0.006 * i * i + 0.01 * i, 0)
		)
	end
	local mouth = G.part(G.merge(table.unpack(mouthGeos)), GRILL, { name = "mouth" })
	mouth.position:set(0.02, 0.58, 0.005)
	face:add(mouth)
	face:add(F.bolts({
		{ -0.33, 1.05, 0.01 },
		{ 0.33, 1.05, 0.01 },
		{ -0.33, 0.58, 0.01 },
	}, BOLT))

	-- A patch riveted over a leak on his right side, still dripping.
	local patch = G.group("patch")
	patch.position:set(W / 2 + 0.008, 0.8, FRONT - D / 2)
	patch.rotation:set(0, math.pi / 2, 0.25)
	patch:add(G.part(G.box(0.28, 0.22, 0.025), PATCH, { flat = true }))
	patch:add(F.bolts({
		{ -0.1, 0.07, 0.02 },
		{ 0.1, 0.07, 0.02 },
		{ 0.1, -0.07, 0.02 },
	}, BOLT))
	torso:add(patch)

	-- Arms: copper-jointed pipes. A valve wheel for the left hand; the right one holds the spray gun.
	local SHOULDER_Y = 0.86
	local arms = {}
	for _, side in { -1, 1 } do
		local a = G.group(if side < 0 then "arm-left" else "arm-right")
		a.position:set(side * (W / 2 - 0.02), SHOULDER_Y, 0.12)
		local elbow = G.v3(side * 0.18, -0.16, 0.06)
		local wrist = G.v3(side * 0.16, -0.12, 0.34)
		a:add(P.limb(G.v3(0, 0, 0), elbow, 0.04, PIPE))
		a:add(P.limb(elbow, wrist, 0.04, PIPE))
		local joint = G.part(G.sphere(0.06), FITTING, { flat = true })
		joint.position:copy(elbow)
		local shoulder = G.part(G.sphere(0.07), FITTING, { flat = true })
		a:add(joint, shoulder)
		local hand = G.group(if side < 0 then "hand-left" else "hand-right")
		hand.position:copy(wrist)
		a:add(hand)
		torso:add(a)
		table.insert(arms, { group = a, hand = hand })
	end
	-- The valve wheel.
	local wheel = G.part(
		G.merge(
			G.torus(0.11, 0.025, 4, 10),
			G.box(0.22, 0.025, 0.025),
			G.box(0.025, 0.22, 0.025),
			G.cylinder(0.035, 0.035, 0.06, 6):rotateX(math.pi / 2)
		),
		BRASS_DARK,
		{ flat = true }
	)
	wheel.position:set(0, 0, 0.04)
	wheel.rotation.y = 0.3
	arms[1].hand:add(wheel)
	-- The spray gun: an orange pistol nozzle aimed forward, its hose running back to the housing.
	local gun = G.group("gun")
	arms[2].hand:add(gun)
	gun:add(
		G.part(
			G.box(0.08, 0.2, 0.1):rotateX(0.35):translate(0, -0.08, -0.02),
			GUN_GRIP,
			{ flat = true }
		)
	)
	gun:add(
		G.part(
			G.cylinder(0.055, 0.06, 0.3, 6):rotateX(math.pi / 2):translate(0, 0.02, 0.1),
			GUN,
			{ flat = true }
		)
	)
	gun:add(
		G.part(
			G.cylinder(0.09, 0.055, 0.1, 8):rotateX(math.pi / 2):translate(0, 0.02, 0.29),
			GUN,
			{ flat = true }
		)
	)
	gun:add(
		G.part(
			G.cylinder(0.075, 0.075, 0.02, 8):rotateX(math.pi / 2):translate(0, 0.02, 0.345),
			BRASS_DARK
		)
	)
	-- TS: TubeGeometry(curve, 8 segments); 5 segments through 6 points of the same curve here.
	local hoseCurve = {
		G.v3(0, -0.17, -0.06),
		G.v3(0.05, -0.3, -0.15),
		G.v3(0.02, -0.25, -0.38),
		G.v3(-0.1, -0.1, -0.45),
	}
	local hosePoints = {}
	for k = 0, 5 do
		hosePoints[k + 1] = catmullRom(G, hoseCurve, k / 5)
	end
	gun:add(G.part(G.tube(hosePoints, 0.03), HOSE))

	-- Drips: one from the tap, one from the patch, one from a knee. They fall, and start over.
	local dripGeometry = dropGeometry(0.035)
	local drips = G.group("drips")
	torso:add(drips)
	local dripFrom = {}
	for _, from in
		{
			G.v3(0.03, 0.6, FRONT + 0.19),
			G.v3(W / 2 + 0.04, 0.68, FRONT - D / 2 - 0.05),
			G.v3(-0.17, 0.3, 0.14),
		}
	do
		local drop = G.part(dripGeometry, DROP)
		drips:add(drop)
		table.insert(dripFrom, { drop = drop, from = from })
	end

	-- The spray: drops thrown from the head's nozzle in an arc (turning with it), and a burst out of
	-- the gun when he fires.
	local spray = G.group("spray")
	headSpin:add(spray)
	local sprayDrops = {}
	for k = 1, 5 do
		local drop = G.part(dropGeometry(0.045), DROP)
		spray:add(drop)
		sprayDrops[k] = drop
	end
	local burst = G.group()
	gun:add(burst)
	local burstDrops = {}
	for k = 1, 6 do
		local drop = G.part(dropGeometry(0.05), DROP)
		burst:add(drop)
		burstDrops[k] = drop
	end
	local nozzleTip = G.v3(0.06 + math.sin(1.0) * 0.46, 0.08 + math.cos(1.0) * 0.46, 0)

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
		for idx, leg in legs do
			local i = idx - 1 -- TS index
			leg.rotation.x = if moving then (if i ~= 0 then -phase else phase) * 0.45 else 0
		end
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
		headSpin.rotation.y = if spinning or dashing
			then time * 12
			else ratchet * 0.6 + (if firing then attackAge * 30 else 0)
		arm.rotation.y = math.sin(time * 9) * 0.25
		arm.rotation.z = math.max(0, math.sin(time * 9)) * 0.2
		head.position.y = HY + kick * 0.08

		-- The spray from the head: drops along an arc, out from the nozzle.
		for idx, drop in sprayDrops do
			local i = idx - 1 -- TS index
			local u = (((time * 1.4 + i / #sprayDrops) % 1) + 1) % 1
			local reach = 0.12 + u * (if firing then 1.1 else 0.7)
			drop.position:set(
				nozzleTip.x + reach,
				nozzleTip.y + reach * 0.9 - reach * reach * (if firing then 0.7 else 1.4),
				0
			)
			drop.scale:setScalar((1 - u) * (if firing then 1.3 else 0.8) + 0.2)
		end

		-- Gauges: the needles twitch with the pressure, and jump to the top when he fires.
		for idx, needle in needleArms do
			local i = idx - 1 -- TS index
			needle.rotation.z = (if i ~= 0 then -0.5 else 0.6)
				+ math.sin(time * (7 + i * 3)) * 0.12
				- kick * (if i ~= 0 then -1.1 else 1.3)
		end
		for _, e in eyes do
			e.ball.scale:set(1 + kick * 0.15, 1 + kick * 0.15, 0.65)
		end

		-- Arms: swinging while he walks; the gun jerks up with the jets.
		for idx, a in arms do
			local i = idx - 1 -- TS index
			local swing = if moving
				then (if i ~= 0 then phase else -phase) * 0.35
				else math.sin(time * 2 + i * 1.5) * 0.04
			a.group.rotation:set(swing - (if i ~= 0 then kick * 0.5 else 0), 0, 0)
		end
		wheel.rotation.z = time * (if moving then 3 else 0.8)
		burst.visible = firing
		for idx, drop in burstDrops do
			local i = idx - 1 -- TS index
			local spread = (i % 3) - 1
			local u = if firing then attackAge / 0.35 else 0
			local reach = 0.36 + u * (0.9 + (if i > 2 then 0.25 else 0))
			drop.position:set(spread * u * 0.35, 0.02 + u * 0.12 - u * u * 0.2, reach)
			drop.scale:setScalar(1.2 - u * 0.6)
		end

		-- Drips fall from the leaks, each at its own pace.
		for idx, d in dripFrom do
			local i = idx - 1 -- TS index
			local from = d.from
			local u = (((time * (0.9 + i * 0.25) + i * 0.37) % 1) + 1) % 1
			d.drop.position:set(from.x, from.y - u * u * (from.y - 0.04), from.z)
			d.drop.scale:setScalar(if u < 0.12 then u / 0.12 else 1)
		end
		coil.rotation.x = if moving then math.sin(time * freq - 0.7) * 0.12 else 0
	end

	-- The resting pose is set here, so the model is whole even if nobody animates it.
	animate({
		time = 0,
		moving = false,
		attackAge = math.huge,
		superAge = math.huge,
		dashing = false,
		spinning = false,
		form = "normal",
		heat = 0,
		dizzy = false,
		cloaked = false,
	})
	return { root = root, animate = animate }
end

return setmetatable(M, {
	__call = function(_, G, P)
		return create(G, P)
	end,
})
