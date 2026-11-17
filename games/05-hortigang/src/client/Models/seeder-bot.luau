--!nocheck
-- Port of packages/client/src/models/seeder-bot.ts
--
-- Robô Semeadeira: an old seed drill on a little cart, busy and sneaky, who plants trouble. A big
-- orange hopper (an upside-down funnel, a little crooked, full of seeds to the brim) is her head:
-- headlight eyes on its front, the seed meter's slot for a mouth with one seed stuck in it like a
-- buck tooth, and a burlap patch on her cheek. Below, a steel frame on two press wheels behind and
-- two disc openers in front, the drop tubes running down to them. On her back, a wooden catapult
-- arm, cocked, with a big sprouting seed (the seed-mine) in its cup.
--
-- Her attack flings the arm over her head and the seed is gone; a new one pops up in the cup. The
-- super is the same throw.
--
-- Named parts (skins hang on them): body, torso, frame, hopper, hopper-shell, hopper-rim, seeds,
-- face, eye-left, eye-right, mouth, tooth, sack-patch, tubes, disc-left, disc-right, wheel-left,
-- wheel-right, catapult, catapult-frame, arm, cup, mine, spring, crank.
--
-- The module is a callable table: `require(script)(G, P)` builds the model; the fields are the
-- exports of the TS file (SEEDER_COLORS, SEEDER_HOPPER, SEEDER_CATAPULT, seederFaceZ, seedMine)
-- for the skins.
--
-- Approximations (Scene3 has only blocks, spheres and cylinders):
--   * the square funnel (a 4-sided CylinderGeometry) is four walls of tilted slabs, three per wall,
--     each as wide as the funnel at its middle, plus a lid under the seeds; the darker band is one
--     ring of four slabs. The funnel's bottom cap (sitting on the deck) is left out.
--   * icosahedra are spheres; the cup's half-sphere bowl is a flattened sphere sunk under its rim.
--   * the drop tubes run straight through the four points of the TS curve (3 cylinders each).
--   * the sprout's stalk is a straight cylinder (TS tapers it from 0.1 to 0.08 of the size).
--   * outlines and `flat` shading are dropped.

local M = {}

local PALETTE = {
	carrot500 = 0xff8a1f,
	robotSteel = 0xb0bec5,
	wood500 = 0x9c6b43,
	leaf500 = 0x4caf50,
}

-- Each logical part has its own hex, so a skin can repaint one without touching the others.
local HOPPER = PALETTE.carrot500
local HOPPER_DARK = 0xd4691a
local RIM = 0x8a9aa3
local SEEDS = 0xd9b26a
local SEED_DOT = 0x8d6e3f
local FRAME = PALETTE.robotSteel
local FRAME_DARK = 0x6f828c
local DISC = 0xcfd8dc
local DISC_HUB = 0x5f7480
local TIRE = 0x2f3437
local HUB = 0xffa040
local TUBE = 0x7d929c
local ARM = PALETTE.wood500
local ARM_BAND = 0x4b5a62
local CUP = 0x9fb0b8
local SPRING = 0x90a4ae
local BIG_SEED = 0xb5793a
local SPROUT = PALETTE.leaf500
local HOUSING = 0x7f9099
local LENS = 0xfff8e1
local SLOT = 0x2a1f1a
local TOOTH = 0xf2e6c4
local SACK = 0xc8ad7f
local STITCH = 0x4e342e
local BOLT = 0x5f7480

-- The colors of the original model, by part (skins repaint them: Skins/seeder-bot.luau).
M.SEEDER_COLORS = {
	hopper = HOPPER,
	hopperDark = HOPPER_DARK,
	rim = RIM,
	seeds = SEEDS,
	seedDot = SEED_DOT,
	frame = FRAME,
	frameDark = FRAME_DARK,
	disc = DISC,
	discHub = DISC_HUB,
	tire = TIRE,
	hub = HUB,
	tube = TUBE,
	arm = ARM,
	armBand = ARM_BAND,
	cup = CUP,
	spring = SPRING,
	bigSeed = BIG_SEED,
	sprout = SPROUT,
	housing = HOUSING,
	lens = LENS,
	slot = SLOT,
	tooth = TOOTH,
	sack = SACK,
	stitch = STITCH,
	bolt = BOLT,
}

-- The seed hopper, in the 'hopper' group (origin at the middle of its bottom, in the 'torso' group
-- at `y`, `z`): an upside-down square funnel, `bottom` wide below and `top` wide at its open mouth,
-- `height` tall. Its faces are square to the axes; the face is on the front one.
M.SEEDER_HOPPER = { y = 0.6, z = -0.02, bottom = 0.42, top = 0.86, height = 0.72 }
-- The catapult's pivot, in the 'torso' group, and the arm's length to the middle of the cup.
M.SEEDER_CATAPULT = { pivot = { 0, 1.0, -0.58 }, length = 0.8 }
local SCALE = 1.15
local ARM_REST = -0.42
-- The hopper leans back a little, so its face looks up at the game camera.
local HOPPER_TILT = -0.16
local ARM_THROWN = 0.55

local HOP = M.SEEDER_HOPPER

-- Where a point at height `y` over the hopper's bottom sits on its front face (z), in the 'hopper' group.
function M.seederFaceZ(y)
	return (HOP.bottom + ((HOP.top - HOP.bottom) * y) / HOP.height) / 2
end
local seederFaceZ = M.seederFaceZ
-- The outward tilt of the hopper's walls.
local WALL_TILT = math.atan((HOP.top - HOP.bottom) / 2 / HOP.height)

-- A big seed: a fat almond with a little green sprout (its fuse) on top. Centered on its origin.
function M.seedMine(G, _P, size, colors)
	colors = colors or { seed = BIG_SEED, sprout = SPROUT }
	local g = G.group()
	g:add(G.part(G.icosahedron(size, 1):scale(0.8, 1.15, 0.8), colors.seed, { flat = true }))
	local sprout = G.part(
		G.merge(
			-- TS: tapered from size * 0.08 to size * 0.1; straight here (one Part).
			G.cylinder(size * 0.09, size * 0.09, size * 0.6, 4):translate(0, size * 1.3, 0),
			G.sphere(size * 0.3)
				:scale(1.4, 0.4, 0.7)
				:rotateZ(0.5)
				:translate(size * 0.25, size * 1.6, 0),
			G.sphere(size * 0.26)
				:scale(1.4, 0.4, 0.7)
				:rotateZ(-0.6)
				:translate(-size * 0.22, size * 1.5, 0)
		),
		colors.sprout,
		{ flat = true }
	)
	g:add(sprout)
	return g
end

-- The four walls of a square funnel (faces square to the axes) from `y0` to `y1`, the outer faces
-- `half0` and `half1` out from the axis there. Stands in for a 4-sided CylinderGeometry rotated by
-- 45 degrees: each wall is `steps` tilted slabs lying on the true face, each as wide as the funnel at
-- its middle, so the corners are off by a little at the ends of each slab.
local function funnelWalls(G, y0, y1, half0, half1, thickness, steps)
	local tilt = math.atan((half1 - half0) / (y1 - y0))
	local geos = {}
	for s = 0, steps - 1 do
		local ya = y0 + (y1 - y0) * s / steps
		local yb = y0 + (y1 - y0) * (s + 1) / steps
		local ym = (ya + yb) / 2
		local half = half0 + (half1 - half0) * (ym - y0) / (y1 - y0)
		for wall = 0, 3 do
			table.insert(
				geos,
				G
					.box(2 * half, (yb - ya) / math.cos(tilt), thickness)
					:rotateX(tilt)
					-- Sunk by half its thickness along the face's normal, so its outside is the face.
					:translate(
						0,
						ym + math.sin(tilt) * thickness / 2,
						half - math.cos(tilt) * thickness / 2
					)
					:rotateY((wall * math.pi) / 2)
			)
		end
	end
	return G.merge(table.unpack(geos))
end

local function create(G, P)
	local F = require(script.Parent["farm-parts"])(G, P)

	local root = G.group("seeder-bot")

	local body = G.group("body")
	body.scale:setScalar(SCALE)
	root:add(body)

	-- Two press wheels behind.
	local WHEEL_R = 0.26
	local wheels = {}
	for _, side in { -1, 1 } do
		local wheel = G.group(if side < 0 then "wheel-left" else "wheel-right")
		wheel.position:set(side * 0.42, WHEEL_R, -0.3)
		local spin = F.tractorTire(WHEEL_R, 0.15, { tire = TIRE, hub = HUB, bolt = BOLT }, 8)
		wheel:add(spin)
		body:add(wheel)
		table.insert(wheels, spin)
	end
	-- Two disc openers in front, slanted into a V (the right one wobbles: bent on purpose).
	local discs = {}
	for _, side in { -1, 1 } do
		local disc = G.group(if side < 0 then "disc-left" else "disc-right")
		disc.position:set(side * 0.2, 0.2, 0.3)
		disc.rotation:set(0, side * 0.22, side * 0.18)
		local spin = G.group()
		disc:add(spin)
		spin:add(
			G.part(G.cylinder(0.2, 0.2, 0.025, 12):rotateZ(math.pi / 2), DISC, { flat = true })
		)
		spin:add(
			G.part(G.cylinder(0.06, 0.06, 0.07, 6):rotateZ(math.pi / 2), DISC_HUB, { flat = true })
		)
		body:add(disc)
		table.insert(discs, spin)
	end

	local torso = G.group("torso")
	body:add(torso)

	-- The steel frame: a deck, the axle and the arms down to the discs.
	local frame = G.part(
		G.merge(
			G.box(0.66, 0.16, 0.86):translate(0, 0.5, -0.04),
			G.cylinder(0.05, 0.05, 0.84, 6):rotateZ(math.pi / 2):translate(0, WHEEL_R, -0.3),
			G.box(0.06, 0.3, 0.06):translate(-0.3, 0.33, -0.3),
			G.box(0.06, 0.3, 0.06):translate(0.3, 0.33, -0.3),
			G.box(0.06, 0.32, 0.06):rotateX(-0.3):translate(-0.2, 0.32, 0.3),
			G.box(0.06, 0.32, 0.06):rotateX(-0.3):translate(0.2, 0.32, 0.3)
		),
		FRAME,
		{ flat = true }
	)
	frame.name = "frame"
	torso:add(frame)
	torso:add(
		G.part(G.box(0.68, 0.05, 0.88):translate(0, 0.43, -0.04), FRAME_DARK, { flat = true })
	)
	torso:add(F.bolts({
		{ -0.28, 0.5, 0.39 },
		{ 0.28, 0.5, 0.39 },
		{ 0, 0.5, 0.39 },
	}, BOLT))

	-- A crank handle on her left side.
	local crank = G.group("crank")
	crank.position:set(-0.34, 0.5, 0.12)
	crank:add(
		G.part(
			G.merge(
				G.cylinder(0.025, 0.025, 0.1, 5):rotateZ(math.pi / 2):translate(-0.05, 0, 0),
				G.box(0.03, 0.18, 0.04):translate(-0.1, -0.08, 0),
				G.cylinder(0.03, 0.03, 0.1, 5):rotateZ(math.pi / 2):translate(-0.15, -0.16, 0)
			),
			FRAME_DARK,
			{ flat = true }
		)
	)
	torso:add(crank)

	-- The hopper: an upside-down funnel, a little crooked, full to the brim.
	local hopper = G.group("hopper")
	hopper.position:set(0, HOP.y, HOP.z)
	hopper.rotation:set(HOPPER_TILT, 0, 0.05)
	torso:add(hopper)
	local shell = G.part(
		G.merge(
			funnelWalls(G, 0, HOP.height, HOP.bottom / 2, HOP.top / 2, 0.04, 3),
			-- The funnel's top cap, under the seeds.
			G.box(HOP.top - 0.02, 0.02, HOP.top - 0.02):translate(0, HOP.height - 0.01, 0)
		),
		HOPPER,
		{ flat = true }
	)
	shell.name = "hopper-shell"
	hopper:add(shell)
	-- A darker band low on the funnel (TS: a 4-sided frustum 0.01 out from the shell, y 0.03 to 0.13).
	local BAND_OUT = 0.01 / math.sqrt(2)
	hopper:add(
		G.part(
			funnelWalls(
				G,
				0.03,
				0.13,
				HOP.bottom / 2 + BAND_OUT,
				(HOP.bottom + 0.11) / 2 + BAND_OUT,
				0.03,
				1
			),
			HOPPER_DARK,
			{ flat = true }
		)
	)
	local rimGeos = {}
	for i = 0, 3 do
		rimGeos[i + 1] = G.box(HOP.top + 0.08, 0.07, 0.07)
			:translate(0, HOP.height + 0.01, HOP.top / 2)
			:rotateY((i * math.pi) / 2)
	end
	local rim = G.part(G.merge(table.unpack(rimGeos)), RIM, { flat = true })
	rim.name = "hopper-rim"
	hopper:add(rim)
	-- The seeds heaped over the brim, speckled.
	local seeds = G.group("seeds")
	seeds.position.y = HOP.height - 0.01
	hopper:add(seeds)
	-- A lumpy heap of fat seeds, a few darker ones among them.
	local function heap(from, to)
		local geos = {}
		for i = from, to - 1 do -- TS index
			local ring = if i < 1 then 0 elseif i < 7 then 1 else 2
			local a = i * 2.39996
			local r = ({ 0, 0.15, 0.3 })[ring + 1]
			local y = ({ 0.17, 0.11, 0.03 })[ring + 1]
			table.insert(
				geos,
				G.icosahedron(0.09 - ring * 0.008, 0)
					:scale(0.8, 0.65, 1.15)
					:rotateY(a)
					:translate(math.cos(a) * r, y, math.sin(a) * r)
			)
		end
		return G.merge(table.unpack(geos))
	end
	seeds:add(
		G.part(
			G.icosahedron(1, 1):scale(HOP.top * 0.43, 0.1, HOP.top * 0.43),
			SEEDS,
			{ flat = true }
		)
	)
	seeds:add(G.part(heap(0, 16), SEEDS, { flat = true }))
	seeds:add(G.part(heap(16, 22), SEED_DOT, { flat = true }))

	-- The face on the front of the funnel: headlight eyes, the meter's slot for a mouth, a buck tooth.
	local face = G.group("face")
	hopper:add(face)
	local eyes = {}
	for _, e in
		{
			{ "eye-left", -0.17, 0.46, 0.14 },
			{ "eye-right", 0.19, 0.49, 0.11 },
		}
	do
		local name, x, y, size = e[1], e[2], e[3], e[4]
		local light = F.headlight(size, { housing = HOUSING, lens = LENS })
		light.group.name = name
		light.group.position:set(x, y, seederFaceZ(y) - 0.02)
		light.group.rotation.x = -0.12
		face:add(light.group)
		table.insert(eyes, light.ball)
	end
	local MOUTH_Y = 0.22
	local mouth = G.part(G.box(0.3, 0.07, 0.04), SLOT)
	mouth.name = "mouth"
	mouth.position:set(0.02, MOUTH_Y, seederFaceZ(MOUTH_Y) + 0.005)
	mouth.rotation:set(-WALL_TILT, 0, -0.06)
	face:add(mouth)
	local tooth = G.part(G.box(0.07, 0.09, 0.04):translate(0, -0.045, 0), TOOTH, { flat = true })
	tooth.name = "tooth"
	tooth.position:set(-0.04, MOUTH_Y - 0.01, seederFaceZ(MOUTH_Y) + 0.02)
	tooth.rotation:set(-WALL_TILT, 0, 0.12)
	face:add(tooth)

	-- A burlap patch sewn on her left cheek.
	local sackPatch = G.group("sack-patch")
	sackPatch.position:set(-seederFaceZ(0.42) - 0.005, 0.42, -0.02)
	-- TS: rotation (0, -PI/2, WALL_TILT) in Euler order 'YZX' (Ry * Rz * Rx); Scene3 nodes only do
	-- XYZ, so the rotation is set as a CFrame.
	sackPatch.quaternion = CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(0, 0, WALL_TILT)
	sackPatch:add(G.part(G.box(0.26, 0.22, 0.03):rotateZ(0.2), SACK, { flat = true }))
	local stitchGeos = {}
	for i, s in
		{
			{ -0.13, 0.05, 0.4 },
			{ -0.12, -0.06, 0.4 },
			{ 0.13, 0.06, 0.4 },
			{ 0.12, -0.05, 0.4 },
			{ 0.02, 0.12, 1.8 },
			{ -0.03, -0.12, 1.8 },
		}
	do
		stitchGeos[i] = G.box(0.09, 0.02, 0.02):rotateZ(s[3]):translate(s[1], s[2], 0.02)
	end
	sackPatch:add(G.part(G.merge(table.unpack(stitchGeos)), STITCH))
	hopper:add(sackPatch)

	-- Drop tubes from the bottom of the hopper down to the discs (TS: a CatmullRom TubeGeometry; here
	-- straight cylinders through the curve's four points).
	local tubeGeos = {}
	for _, side in { -1, 1 } do
		table.insert(
			tubeGeos,
			G.tube({
				G.v3(side * 0.12, 0.6, 0.1),
				G.v3(side * 0.2, 0.52, 0.34),
				G.v3(side * 0.23, 0.36, 0.42),
				G.v3(side * 0.22, 0.24, 0.36),
			}, 0.035)
		)
	end
	local tubes = G.part(G.merge(table.unpack(tubeGeos)), TUBE, { flat = true })
	tubes.name = "tubes"
	torso:add(tubes)

	-- The catapult on her back: an A-frame, a torsion spring on the axle and the wooden arm.
	local PX, PY, PZ =
		M.SEEDER_CATAPULT.pivot[1], M.SEEDER_CATAPULT.pivot[2], M.SEEDER_CATAPULT.pivot[3]
	local catapultFrame = G.part(
		G.merge(
			G.box(0.06, PY - 0.5, 0.07):rotateZ(-0.12):translate(PX - 0.16, (PY + 0.5) / 2, PZ),
			G.box(0.06, PY - 0.5, 0.07):rotateZ(0.12):translate(PX + 0.16, (PY + 0.5) / 2, PZ),
			G.cylinder(0.035, 0.035, 0.4, 6):rotateZ(math.pi / 2):translate(PX, PY, PZ),
			G.box(0.06, 0.06, 0.3):translate(PX, 0.6, PZ + 0.12)
		),
		FRAME_DARK,
		{ flat = true }
	)
	catapultFrame.name = "catapult-frame"
	torso:add(catapultFrame)
	local catapult = G.group("catapult")
	catapult.position:set(PX, PY, PZ)
	torso:add(catapult)
	local spring = G.part(
		P.coilGeometry(0.065, 0.2, 4, 0.018):rotateZ(math.pi / 2):translate(0.1, 0, 0),
		SPRING
	)
	spring.name = "spring"
	catapult:add(spring)
	local arm = G.group("arm")
	catapult:add(arm)
	local L = M.SEEDER_CATAPULT.length
	arm:add(G.part(G.box(0.09, L, 0.06):translate(0, L / 2, 0), ARM, { flat = true }))
	arm:add(
		G.part(
			G.merge(
				G.box(0.11, 0.05, 0.08):translate(0, 0.12, 0),
				G.box(0.11, 0.05, 0.08):translate(0, L * 0.55, 0)
			),
			ARM_BAND,
			{ flat = true }
		)
	)
	-- The cup, a steel bowl at the end, facing back and up (the way it throws).
	local cup = G.group("cup")
	cup.position:set(0, L, 0.02)
	cup.rotation.x = 0.55
	arm:add(cup)
	-- TS: the lower half of a sphere (r 0.15, squashed to 0.75); here a flattened sphere sunk under
	-- the rim so mostly its bottom shows.
	cup:add(G.part(G.sphere(0.15):scale(1, 0.5, 1):translate(0, -0.04, 0), CUP, { flat = true }))
	cup:add(G.part(G.cylinder(0.15, 0.15, 0.02, 8), CUP))
	local mine = M.seedMine(G, P, 0.11)
	mine.name = "mine"
	mine.position:set(0, 0.08, 0)
	cup:add(mine)

	local function animate(state)
		local time, moving, attackAge = state.time, state.moving, state.attackAge or math.huge
		local dashing, spinning = state.dashing, state.spinning
		local freq = if moving then 11 else 2.3
		local phase = math.sin(time * freq)
		-- The throw (attack and super alike): the arm snaps over her head and the seed is gone; the
		-- arm cranks back slowly and a new seed pops up in the cup.
		local throwing = attackAge >= 0 and attackAge < 0.5
		local swing = 0
		if throwing then
			swing = if attackAge < 0.08
				then attackAge / 0.08
				elseif attackAge < 0.16 then 1
				else 1 - (attackAge - 0.16) / 0.34
		end
		local recoil = if throwing then math.sin(math.min(1, attackAge / 0.25) * math.pi) else 0

		local roll = if moving or dashing then time * (if dashing then 16 else 10) else 0
		for _, w in wheels do
			w.rotation.x = roll
		end
		for _, d in discs do
			d.rotation.x = roll * 1.3
		end
		discs[2].parent.rotation.x = if moving then math.sin(time * 23) * 0.08 else 0
		body.position.y = if moving then math.abs(phase) * 0.04 else 0
		body.rotation.y = if spinning then time * 14 else 0
		torso.rotation:set(
			(if moving then 0.04 + phase * 0.02 else 0)
				+ recoil * 0.1
				+ (if dashing then 0.12 else 0),
			0,
			if moving then math.sin(time * freq * 0.5) * 0.04 else math.sin(time * 1.2) * 0.01
		)

		-- The hopper jiggles on the frame, and the seeds bounce in it.
		local jiggle = if moving then math.sin(time * freq - 0.8) else math.sin(time * 2.3) * 0.4
		hopper.scale:set(
			1 + jiggle * 0.025 + recoil * 0.04,
			1 - jiggle * 0.03 - recoil * 0.06,
			1 + jiggle * 0.025
		)
		hopper.rotation.z = 0.05 + (if moving then math.sin(time * freq * 0.5 + 1) * 0.04 else 0)
		seeds.position.y = HOP.height
			- 0.01
			+ (if moving then math.abs(math.sin(time * freq - 1.5)) * 0.03 else 0)

		arm.rotation.x = ARM_REST
			+ swing * (ARM_THROWN - ARM_REST)
			+ (if moving then math.sin(time * freq - 1) * 0.06 else math.sin(time * 1.6) * 0.03)
		local reload = if attackAge >= 0.5 and attackAge < 0.75 then (attackAge - 0.5) / 0.25 else 1
		mine.visible = not (attackAge >= 0.08 and attackAge < 0.5)
		mine.scale:setScalar(reload)
		mine.rotation.y = time * 0.8
		spring.scale:set(1, 1 + swing * 0.2, 1 + swing * 0.2)

		-- Eyes squeeze with the effort of the throw and pop after it.
		local squint = if throwing and attackAge < 0.1 then 0.6 else 1 + recoil * 0.12
		for _, ball in eyes do
			ball.scale:set(1 + recoil * 0.1, squint, 0.65)
		end
		tooth.rotation.z = 0.12 + (if moving then math.sin(time * freq) * 0.1 else 0)
		crank.rotation.x = if moving then time * 6 else 0
	end
	-- The resting pose is set here, so the model is whole even if nobody animates it.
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

return setmetatable(M, {
	__call = function(_, G, P)
		return create(G, P)
	end,
})
