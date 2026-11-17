--!nocheck
-- Robô Semeadeira, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/seeder-bot.ts).
--
-- An old seed drill on a little cart, busy and sneaky, who plants trouble. A big orange hopper is
-- her head: a wide block on a narrow neck (the funnel), full of seeds to the brim, a little
-- crooked, with the face on its front (box eyes, angry brows, the seed meter's slot for a mouth
-- with one seed stuck in it like a buck tooth) and a burlap patch on her cheek. Below, a steel cart
-- on two press wheels behind and two disc openers in front, the drop tubes running down to them.
-- On her back, a wooden catapult arm, cocked, with a big sprouting seed (the seed-mine) in its cup.
--
-- Her attack flings the arm over her head and the seed is gone; a new one pops up in the cup. The
-- super is the same throw.
--
-- Rig contract (skins and animate use these): body, torso, frame, hopper, hopper-neck,
-- hopper-shell, hopper-rim, seeds, face, eye-left, eye-right, brow-left, brow, mouth, tooth,
-- sack-patch, tubes, disc-left, disc-right, wheel-left, wheel-right, catapult, catapult-frame, arm,
-- cup, mine, spring, crank, plus the color constants below (SEEDER_COLORS).
--
-- The module is a callable table: `require(script)(G, P)` builds the model; the fields
-- (SEEDER_COLORS, SEEDER_HOPPER, SEEDER_CATAPULT, seedMine) are for the skins.

local M = {}

-- One hex per role (skins recolor by value).
local HOPPER = 0xff7f1f
local HOPPER_DARK = 0xd9621a
local RIM = 0x8a9aa3
local SEEDS = 0xe8c070
local SEED_DOT = 0x9a6a3a
local FRAME = 0xb4bec8
local FRAME_DARK = 0x5f6b78
local DISC = 0xdfe6ea
local DISC_HUB = 0x4b5a62
local TIRE = 0x33393d
local HUB = 0xffa040
local TUBE = 0x7d929c
local ARM = 0xb07a48
local ARM_BAND = 0x44525c
local CUP = 0xa3afbf
local SPRING = 0x90a4ae
local BIG_SEED = 0xc0803a
local SPROUT = 0x5cc23a
local SLOT = 0x2a1f1a
local TOOTH = 0xf2e6c4
local SACK = 0xd2b583
local STITCH = 0x5d3a22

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
	slot = SLOT,
	tooth = TOOTH,
	sack = SACK,
	stitch = STITCH,
}

-- The seed hopper, in the 'hopper' group (origin at the middle of its bottom, in the 'torso' group
-- at `y`, `z`, leaning back a little): a narrow neck `neck` wide up to `neckTop`, then the head
-- block `width` x `depth` up to `height`; the face is on its front (z = depth / 2), the eyes at
-- `eyeY`, the mouth slot at `mouthY`.
M.SEEDER_HOPPER = { y = 0.62, z = -0.04, neck = 0.56, neckTop = 0.16, width = 0.96, depth = 0.84, height = 0.82, eyeY = 0.6, mouthY = 0.34 }
-- The catapult's pivot, in the 'torso' group, and the arm's length to the middle of the cup.
M.SEEDER_CATAPULT = { pivot = { 0, 1.1, -0.66 }, length = 0.9 }
local ARM_REST = -0.42
local ARM_THROWN = 0.55
local HOPPER_TILT = -0.14

local HOP = M.SEEDER_HOPPER

-- A big seed: a fat blocky almond with a little green sprout (its fuse) on top. Centered on its origin.
function M.seedMine(G, _P, size, colors)
	colors = colors or { seed = BIG_SEED, sprout = SPROUT }
	local g = G.group()
	local seed = G.part(G.box(size * 1.3, size * 1.8, size * 1.3):rotateY(math.pi / 4), colors.seed, { flat = true })
	g:add(seed)
	g:add(G.part(
		G.merge(
			G.box(size * 0.24, size * 0.7, size * 0.24):translate(0, size * 1.2, 0),
			G.box(size * 0.7, size * 0.16, size * 0.36):rotateZ(0.5):translate(size * 0.3, size * 1.55, 0),
			G.box(size * 0.6, size * 0.16, size * 0.32):rotateZ(-0.6):translate(-size * 0.26, size * 1.45, 0)
		),
		colors.sprout,
		{ flat = true }
	))
	return g
end

local function create(G, P)
	local S = require(script.Parent["style-farm"])(G, P)
	local function box(w, h, d, color, x, y, z)
		local m = G.part(G.box(w, h, d), color, { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	local root = G.group("seeder-bot")
	local body = G.group("body")
	root:add(body)

	-- Two press wheels behind.
	local WHEEL_R = 0.28
	local wheels = {}
	for _, side in { -1, 1 } do
		local wheel = G.group(if side < 0 then "wheel-left" else "wheel-right")
		wheel.position:set(side * 0.46, WHEEL_R, -0.34)
		local spin = S.tire(WHEEL_R, 0.18, TIRE, HUB, 4)
		wheel:add(spin)
		body:add(wheel)
		table.insert(wheels, spin)
	end
	-- Two disc openers in front, slanted into a V (the right one wobbles: bent on purpose).
	local discs = {}
	for _, side in { -1, 1 } do
		local disc = G.group(if side < 0 then "disc-left" else "disc-right")
		disc.position:set(side * 0.22, 0.22, 0.34)
		disc.rotation:set(0, side * 0.22, side * 0.18)
		local spin = G.group()
		disc:add(spin)
		spin:add(G.part(G.cylinder(0.22, 0.22, 0.04, 12):rotateZ(math.pi / 2), DISC))
		spin:add(G.part(G.cylinder(0.08, 0.08, 0.09, 8):rotateZ(math.pi / 2), DISC_HUB))
		body:add(disc)
		table.insert(discs, spin)
	end

	local torso = G.group("torso")
	body:add(torso)

	-- The steel cart: a deck, the axle and the struts down to the discs and wheels.
	local frame = G.part(
		G.merge(
			G.box(0.72, 0.14, 0.92):translate(0, 0.53, -0.04),
			G.box(0.92, 0.1, 0.1):translate(0, WHEEL_R, -0.34),
			G.box(0.08, 0.3, 0.08):translate(-0.32, 0.36, -0.34),
			G.box(0.08, 0.3, 0.08):translate(0.32, 0.36, -0.34),
			G.box(0.08, 0.34, 0.08):rotateX(-0.3):translate(-0.22, 0.36, 0.32),
			G.box(0.08, 0.34, 0.08):rotateX(-0.3):translate(0.22, 0.36, 0.32)
		),
		FRAME,
		{ flat = true, name = "frame" }
	)
	torso:add(frame)
	torso:add(box(0.76, 0.06, 0.96, FRAME_DARK, 0, 0.44, -0.04))

	-- A crank handle on her left side.
	local crank = G.group("crank")
	crank.position:set(-0.36, 0.53, 0.14)
	crank:add(G.part(
		G.merge(
			G.box(0.1, 0.05, 0.05):translate(-0.05, 0, 0),
			G.box(0.05, 0.2, 0.05):translate(-0.1, -0.08, 0),
			G.box(0.1, 0.06, 0.06):translate(-0.15, -0.17, 0)
		),
		FRAME_DARK,
		{ flat = true }
	))
	torso:add(crank)

	-- The hopper: a head block on a narrow neck, a little crooked, full to the brim.
	local hopper = G.group("hopper")
	hopper.position:set(0, HOP.y, HOP.z)
	hopper.rotation:set(HOPPER_TILT, 0, 0.05)
	torso:add(hopper)
	local neck = box(HOP.neck, HOP.neckTop + 0.02, HOP.neck * 0.85, HOPPER_DARK, 0, HOP.neckTop / 2, 0)
	neck.name = "hopper-neck"
	hopper:add(neck)
	local shellH = HOP.height - HOP.neckTop
	local shell = box(HOP.width, shellH, HOP.depth, HOPPER, 0, HOP.neckTop + shellH / 2, 0)
	shell.name = "hopper-shell"
	hopper:add(shell)
	local rimGeos = {}
	for i = 0, 3 do
		local along = if i % 2 == 0 then HOP.width else HOP.depth
		local out = if i % 2 == 0 then HOP.depth else HOP.width
		rimGeos[i + 1] = G.box(along + 0.1, 0.08, 0.08):translate(0, HOP.height + 0.02, out / 2):rotateY((i * math.pi) / 2)
	end
	hopper:add(G.part(G.merge(table.unpack(rimGeos)), RIM, { flat = true, name = "hopper-rim" }))
	-- The seeds heaped over the brim: a flat layer and a few fat seeds, two darker ones among them.
	local seeds = G.group("seeds")
	seeds.position.y = HOP.height
	hopper:add(seeds)
	local heap = {}
	for i, s in { { 0, 0.12, 0, 0.3 }, { -0.22, 0.08, 0.14, 0.9 }, { 0.2, 0.08, -0.12, 2.1 }, { 0.16, 0.09, 0.18, 1.4 } } do
		heap[i] = G.box(0.2, 0.12, 0.26):rotateY(s[4]):translate(s[1], s[2], s[3])
	end
	seeds:add(box(HOP.width - 0.04, 0.08, HOP.depth - 0.04, SEEDS, 0, 0.03, 0))
	seeds:add(G.part(G.merge(table.unpack(heap)), SEEDS, { flat = true }))
	seeds:add(G.part(
		G.merge(G.box(0.18, 0.1, 0.22):rotateY(0.6):translate(-0.12, 0.12, -0.16), G.box(0.18, 0.1, 0.22):rotateY(-0.4):translate(0.28, 0.08, 0.04)),
		SEED_DOT,
		{ flat = true }
	))

	-- The face on the front of the hopper: box eyes, angry brows, the meter's slot and a buck tooth.
	local face = G.group("face")
	face.position.z = HOP.depth / 2
	hopper:add(face)
	local features = P.faceKit({ width = 0.44, eye = 0.22, mood = "angry", mouth = "none", browTilt = 0.4 })
	features.position.y = HOP.eyeY
	face:add(features)
	local eyes = { features:getObjectByName("eye-left"), features:getObjectByName("eye-right") }
	local mouth = box(0.38, 0.09, 0.04, SLOT, 0.02, HOP.mouthY, 0.01)
	mouth.name = "mouth"
	mouth.rotation.z = -0.06
	face:add(mouth)
	local tooth = G.part(G.box(0.09, 0.11, 0.04):translate(0, -0.055, 0), TOOTH, { flat = true, name = "tooth" })
	tooth.position:set(-0.05, HOP.mouthY - 0.02, 0.03)
	face:add(tooth)

	-- A burlap patch sewn on her left cheek.
	local sackPatch = G.group("sack-patch")
	sackPatch.position:set(-HOP.width / 2 - 0.016, 0.5, 0.06)
	sackPatch.rotation:set(0, -math.pi / 2, 0.2)
	sackPatch:add(box(0.3, 0.26, 0.03, SACK))
	sackPatch:add(G.part(
		G.merge(G.box(0.03, 0.12, 0.02):translate(-0.15, 0, 0.02), G.box(0.12, 0.03, 0.02):translate(0.02, 0.13, 0.02)),
		STITCH,
		{ flat = true }
	))
	hopper:add(sackPatch)

	-- Drop tubes from under the hopper down to the discs.
	local tubes = G.group("tubes")
	torso:add(tubes)
	for _, side in { -1, 1 } do
		local a, b, c = G.v3(side * 0.14, 0.62, 0.14), G.v3(side * 0.22, 0.5, 0.44), G.v3(side * 0.24, 0.26, 0.38)
		tubes:add(P.blockLimb(a, b, 0.08, 0.08, TUBE), P.blockLimb(b, c, 0.08, 0.08, TUBE))
	end

	-- The catapult on her back: an A-frame, a torsion spring on the axle and the wooden arm.
	local PX, PY, PZ = M.SEEDER_CATAPULT.pivot[1], M.SEEDER_CATAPULT.pivot[2], M.SEEDER_CATAPULT.pivot[3]
	local catapultFrame = G.part(
		G.merge(
			G.box(0.08, PY - 0.5, 0.08):rotateZ(-0.14):translate(PX - 0.18, (PY + 0.5) / 2, PZ),
			G.box(0.08, PY - 0.5, 0.08):rotateZ(0.14):translate(PX + 0.18, (PY + 0.5) / 2, PZ),
			G.box(0.44, 0.08, 0.08):translate(PX, PY, PZ),
			G.box(0.08, 0.08, 0.34):translate(PX, 0.62, PZ + 0.14)
		),
		FRAME_DARK,
		{ flat = true, name = "catapult-frame" }
	)
	torso:add(catapultFrame)
	local catapult = G.group("catapult")
	catapult.position:set(PX, PY, PZ)
	torso:add(catapult)
	local springGeos = {}
	for k = 0, 2 do
		springGeos[k + 1] = G.cylinder(0.09, 0.09, 0.05, 8):rotateZ(math.pi / 2):translate(0.08 + k * 0.07, 0, 0)
	end
	local spring = G.part(G.merge(table.unpack(springGeos)), SPRING, { name = "spring" })
	catapult:add(spring)
	local arm = G.group("arm")
	catapult:add(arm)
	local L = M.SEEDER_CATAPULT.length
	arm:add(box(0.11, L, 0.08, ARM, 0, L / 2, 0))
	arm:add(G.part(
		G.merge(G.box(0.14, 0.06, 0.11):translate(0, 0.14, 0), G.box(0.14, 0.06, 0.11):translate(0, L * 0.55, 0)),
		ARM_BAND,
		{ flat = true }
	))
	-- The cup, a steel tray at the end, facing back and up (the way it throws).
	local cup = G.group("cup")
	cup.position:set(0, L, 0.02)
	cup.rotation.x = 0.55
	arm:add(cup)
	cup:add(G.part(
		G.merge(
			G.box(0.32, 0.05, 0.32),
			G.box(0.32, 0.1, 0.04):translate(0, 0.05, 0.16),
			G.box(0.32, 0.1, 0.04):translate(0, 0.05, -0.16),
			G.box(0.04, 0.1, 0.32):translate(0.16, 0.05, 0),
			G.box(0.04, 0.1, 0.32):translate(-0.16, 0.05, 0)
		),
		CUP,
		{ flat = true }
	))
	local mine = M.seedMine(G, P, 0.15)
	mine.name = "mine"
	mine.position:set(0, 0.15, 0)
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
			swing = if attackAge < 0.08 then attackAge / 0.08 elseif attackAge < 0.16 then 1 else 1 - (attackAge - 0.16) / 0.34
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
			(if moving then 0.04 + phase * 0.02 else 0) + recoil * 0.1 + (if dashing then 0.12 else 0),
			0,
			if moving then math.sin(time * freq * 0.5) * 0.04 else math.sin(time * 1.2) * 0.01
		)

		-- The hopper jiggles on the frame, and the seeds bounce in it.
		local jiggle = if moving then math.sin(time * freq - 0.8) else math.sin(time * 2.3) * 0.4
		hopper.scale:set(1 + jiggle * 0.025 + recoil * 0.04, 1 - jiggle * 0.03 - recoil * 0.06, 1 + jiggle * 0.025)
		hopper.rotation.z = 0.05 + (if moving then math.sin(time * freq * 0.5 + 1) * 0.04 else 0)
		seeds.position.y = HOP.height + (if moving then math.abs(math.sin(time * freq - 1.5)) * 0.03 else 0)

		arm.rotation.x = ARM_REST
			+ swing * (ARM_THROWN - ARM_REST)
			+ (if moving then math.sin(time * freq - 1) * 0.06 else math.sin(time * 1.6) * 0.03)
		local reload = if attackAge >= 0.5 and attackAge < 0.75 then (attackAge - 0.5) / 0.25 else 1
		mine.visible = not (attackAge >= 0.08 and attackAge < 0.5)
		mine.scale:setScalar(reload)
		mine.rotation.y = time * 0.8
		spring.scale:set(1 + swing * 0.2, 1 + swing * 0.2, 1 + swing * 0.2)

		-- Eyes squeeze with the effort of the throw and pop after it.
		local squint = if throwing and attackAge < 0.1 then 0.5 else 1 + recoil * 0.15
		for _, e in eyes do
			e.scale:set(1 + recoil * 0.1, squint, 1)
		end
		tooth.rotation.z = 0.12 + (if moving then math.sin(time * freq) * 0.1 else 0)
		crank.rotation.x = if moving then time * 6 else 0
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
