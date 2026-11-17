--!nocheck
-- Robô Enfardadeira, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/baler-bot.ts).
--
-- An old hay baler, patched up and greedy for straw, who spits the bales he presses. A bright red
-- block chamber on two chunky lugged tires; the face on its front (box eyes, thick angry brows) over
-- a square mouth that always has a bale in it, a steel lip over the mouth and a grass stem in its
-- corner like a farmer. Under the mouth the pickup (a drum of spring teeth that spins like a
-- chewing jaw); a flywheel on his right side, the knotter's needles and the twine spool on the lid,
-- the bale chute behind and straw escaping from the seams.
--
-- His attack presses (the chamber squashes), then spits the bale and rocks back; a new one slides
-- into his mouth. The super is the same spit, harder.
--
-- Rig contract (skins and animate use these): body, torso, chamber, skirt, lid, face, mouth,
-- bale-front, grass-stem, eye-left, eye-right, brow-left, brow, pickup, pickup-reel, pickup-guard,
-- flywheel, needles, spool, chute, bale-back, patch, straw, wheel-left, wheel-right (each turns its
-- 'wheel-left-spin' / 'wheel-right-spin' child; a skin may move the wheel and put another tire in
-- the spin group), plus the color constants below (BALER_COLORS).
--
-- The module is a callable table: `require(script)(G, P)` builds the model; the fields
-- (BALER_COLORS, BALER_BOX, hayBale) are for the skins.

local M = {}

-- One hex per role (skins recolor by value).
local SHEET = 0xe8452f -- chamber
local SHEET_DARK = 0xb83424 -- skirt, pickup guard
local FRAME = 0xa3afbf -- lid, lip over the mouth
local FRAME_DARK = 0x5f6b78 -- under-frame, axle, needles, chute rails
local PLATE = 0x9fb0b8 -- the patch on his left side
local TIRE = 0x33393d
local HUB = 0xffe08a
local HAY = 0xf7cf4f
local STRAW = 0xffe38a
local TWINE = 0x8d5a3b
local MOUTH = 0x2a1f1a
local REEL = 0x55626a
local TINE = 0xdfe6f0
local FLYWHEEL = 0x3f4a52
local FLY_FACE = 0xd94a33 -- the flywheel's painted disc
local WEIGHT = 0xfff3d6

M.BALER_COLORS = {
	sheet = SHEET,
	sheetDark = SHEET_DARK,
	frame = FRAME,
	frameDark = FRAME_DARK,
	plate = PLATE,
	tire = TIRE,
	hub = HUB,
	hay = HAY,
	straw = STRAW,
	twine = TWINE,
	mouth = MOUTH,
	reel = REEL,
	tine = TINE,
	flywheel = FLYWHEEL,
	flyFace = FLY_FACE,
	weight = WEIGHT,
}

-- The bale chamber, in the 'torso' group (model units; feet on y = 0, front +Z): a box `width`
-- along X from `bottom` to `top`, from `back` to `front` along Z. The face is on the front.
M.BALER_BOX = { width = 1.08, bottom = 0.4, top = 1.38, back = -0.6, front = 0.46 }
local W, B0, TOP, BACK, FRONT =
	M.BALER_BOX.width, M.BALER_BOX.bottom, M.BALER_BOX.top, M.BALER_BOX.back, M.BALER_BOX.front
local MID_Z = (BACK + FRONT) / 2
local DEPTH = FRONT - BACK
local WHEEL_R, WHEEL_X, WHEEL_Z = 0.36, 0.68, -0.2
local FACE_Y = 1.14 -- the eyes
local MOUTH_Y = 0.72

-- A square bale of hay centered on its origin with two bands of twine (3 Parts).
function M.hayBale(G, P, width, height, depth, colors)
	colors = colors or { hay = HAY, twine = TWINE }
	return require(script.Parent["style-farm"])(G, P).hayBale(width, height, depth, colors.hay, colors.twine)
end

local function create(G, P)
	local S = require(script.Parent["style-farm"])(G, P)
	local function box(w, h, d, color, x, y, z)
		local m = G.part(G.box(w, h, d), color, { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	local root = G.group("baler-bot")
	local body = G.group("body")
	root:add(body)

	-- Two fat lugged tires a little behind the middle.
	local wheels = {}
	for _, side in { -1, 1 } do
		local wheel = G.group(if side < 0 then "wheel-left" else "wheel-right")
		wheel.position:set(side * WHEEL_X, WHEEL_R, WHEEL_Z)
		local spin = G.group(wheel.name .. "-spin")
		spin:add(S.tire(WHEEL_R, 0.26, TIRE, HUB, 6))
		wheel:add(spin)
		body:add(wheel)
		table.insert(wheels, spin)
	end

	-- Everything above the axle rocks together, leaning a little (broken on purpose).
	local torso = G.group("torso")
	body:add(torso)
	torso:add(G.part(
		G.merge(
			G.box(W - 0.16, 0.1, DEPTH - 0.12):translate(0, B0 - 0.04, MID_Z),
			G.box(WHEEL_X * 2, 0.1, 0.1):translate(0, WHEEL_R, WHEEL_Z)
		),
		FRAME_DARK,
		{ flat = true }
	))

	local chamber = box(W, TOP - B0, DEPTH, SHEET, 0, (B0 + TOP) / 2, MID_Z)
	chamber.name = "chamber"
	torso:add(chamber)
	local skirt = box(W + 0.04, 0.12, DEPTH + 0.04, SHEET_DARK, 0, B0 + 0.06, MID_Z)
	skirt.name = "skirt"
	torso:add(skirt)

	-- A steel lid on top, crooked and too small, with the knotter's needles and the twine spool.
	local lid = G.group("lid")
	lid.position:set(0.03, TOP, MID_Z - 0.02)
	lid.rotation.y = 0.06
	lid:add(box(W - 0.12, 0.08, DEPTH - 0.16, FRAME, 0, 0.04, 0))
	torso:add(lid)
	local needleGeos = {}
	for _, x in { -0.24, 0.22 } do
		table.insert(needleGeos, G.box(0.07, 0.3, 0.07):translate(x, 0.15, -0.12))
		table.insert(needleGeos, G.box(0.07, 0.07, 0.34):rotateX(-0.35):translate(x, 0.33, 0.02))
	end
	local needles = G.part(G.merge(table.unpack(needleGeos)), FRAME_DARK, { flat = true })
	needles.name = "needles"
	needles.position:set(0, TOP + 0.06, MID_Z - 0.08)
	torso:add(needles)
	local spool = G.group("spool")
	spool.position:set(-0.02, TOP + 0.2, BACK + 0.2)
	spool:add(G.part(G.cylinder(0.12, 0.12, 0.24, 8):rotateZ(math.pi / 2), TWINE))
	spool:add(G.part(
		G.merge(
			G.box(0.04, 0.3, 0.3):translate(0.14, 0, 0),
			G.box(0.04, 0.3, 0.3):translate(-0.14, 0, 0)
		),
		FRAME_DARK,
		{ flat = true }
	))
	torso:add(spool)

	-- The face on the front of the chamber.
	local face = G.group("face")
	face.position.z = FRONT
	torso:add(face)
	local features = P.faceKit({ width = 0.46, eye = 0.22, mood = "angry", mouth = "none", browTilt = 0.4 })
	features.position.y = FACE_Y
	face:add(features)
	local eyes = { features:getObjectByName("eye-left"), features:getObjectByName("eye-right") }
	local brows = { features:getObjectByName("brow-left"), features:getObjectByName("brow") }
	local browY = brows[1].position.y
	-- The square mouth with a steel lip over it and a bale always in it.
	local mouth = box(0.82, 0.42, 0.04, MOUTH, 0, MOUTH_Y, 0.005)
	mouth.name = "mouth"
	face:add(mouth)
	local lip = box(0.94, 0.1, 0.12, FRAME, 0, MOUTH_Y + 0.26, 0.05)
	lip.rotation.z = -0.04
	face:add(lip)
	local baleRest = G.v3(0.01, MOUTH_Y - 0.02, -0.12)
	local baleFront = S.hayBale(0.68, 0.32, 0.5, HAY, TWINE)
	baleFront.name = "bale-front"
	face:add(baleFront)
	-- A long stem of grass in the corner of the mouth, like a farmer chewing.
	local stem = G.group("grass-stem")
	stem.position:set(0.34, MOUTH_Y - 0.14, 0.08)
	stem:add(G.part(G.box(0.035, 0.48, 0.035):translate(0, 0.24, 0):rotateZ(-1.05):rotateY(-0.4), STRAW, { flat = true }))
	face:add(stem)

	-- The pickup under the mouth: a drum with rows of chunky spring teeth turning up into the mouth.
	local pickup = G.group("pickup")
	pickup.position:set(0, 0.28, FRONT + 0.18)
	torso:add(pickup)
	local reel = G.group("pickup-reel")
	pickup:add(reel)
	reel:add(G.part(G.cylinder(0.11, 0.11, 1.0, 8):rotateZ(math.pi / 2), REEL))
	local teeth = {}
	for row = 0, 2 do
		for _, x in { -0.34, 0, 0.34 } do
			table.insert(
				teeth,
				G.box(0.06, 0.16, 0.05):translate(x + (row - 1) * 0.06, 0.17, 0):rotateX((row / 3) * math.pi * 2)
			)
		end
	end
	reel:add(G.part(G.merge(table.unpack(teeth)), TINE, { flat = true }))
	local guard = G.part(
		G.merge(
			G.box(1.08, 0.06, 0.3):rotateX(0.5):translate(0, 0.22, -0.1),
			G.box(0.06, 0.28, 0.32):translate(-0.53, 0.04, -0.08),
			G.box(0.06, 0.28, 0.32):translate(0.53, 0.04, -0.08)
		),
		SHEET_DARK,
		{ flat = true }
	)
	guard.name = "pickup-guard"
	pickup:add(guard)

	-- The flywheel on his right side: a heavy wheel with a red face, spokes and a cream
	-- counterweight, always turning.
	local flywheel = G.group("flywheel")
	flywheel.position:set(W / 2 + 0.08, 1.0, 0.14)
	torso:add(flywheel)
	local FLY_R = 0.3
	flywheel:add(G.part(G.cylinder(FLY_R, FLY_R, 0.08, 12):rotateZ(math.pi / 2), FLYWHEEL))
	flywheel:add(G.part(G.cylinder(FLY_R * 0.72, FLY_R * 0.72, 0.1, 12):rotateZ(math.pi / 2), FLY_FACE))
	flywheel:add(G.part(
		G.merge(G.box(0.12, FLY_R * 1.5, 0.07), G.box(0.12, 0.07, FLY_R * 1.5)),
		FLYWHEEL,
		{ flat = true }
	))
	flywheel:add(G.part(G.cylinder(0.08, 0.08, 0.16, 8):rotateZ(math.pi / 2), WEIGHT))
	flywheel:add(box(0.14, 0.12, 0.18, WEIGHT, 0, FLY_R - 0.06, 0))

	-- The bale chute behind: two rails sloping down, a bale halfway out on them.
	local chute = G.group("chute")
	chute.position:set(0, 0.6, BACK)
	chute.rotation.x = -0.45
	torso:add(chute)
	chute:add(G.part(
		G.merge(G.box(0.08, 0.08, 0.52):translate(-0.32, 0, -0.22), G.box(0.08, 0.08, 0.52):translate(0.32, 0, -0.22)),
		FRAME_DARK,
		{ flat = true }
	))
	local baleBack = S.hayBale(0.58, 0.28, 0.42, HAY, TWINE)
	baleBack.name = "bale-back"
	baleBack.position:set(0, 0.18, -0.18)
	chute:add(baleBack)

	-- A plate riveted crooked over a hole in his left side.
	local patch = box(0.03, 0.3, 0.36, PLATE, -W / 2 - 0.015, 0.86, -0.12)
	patch.name = "patch"
	patch.rotation.x = 0.18
	torso:add(patch)

	-- Straw escaping from the seams (it shivers when he moves).
	local straw = G.group("straw")
	torso:add(straw)
	local tufts = {}
	for _, spec in {
		{ -0.42, MOUTH_Y + 0.2, FRONT + 0.03, 0.2, 0.7 },
		{ -W / 2, 1.06, 0.2, -0.2, 1.2 },
		{ 0.34, TOP + 0.04, -0.4, -0.3, -0.4 },
	} do
		local tuft = G.part(S.strawGeometry(3, 0.26, 1.0):rotateX(spec[4]):rotateZ(spec[5]), STRAW, { flat = true })
		tuft.position:set(spec[1], spec[2], spec[3])
		straw:add(tuft)
		table.insert(tufts, tuft)
	end

	local function animate(state)
		local time, moving, attackAge = state.time, state.moving, state.attackAge or math.huge
		local dashing, spinning = state.dashing, state.spinning
		local freq = if moving then 10 else 2
		local phase = math.sin(time * freq)
		-- Spitting a bale (attack and super alike): the chamber presses down, then bulges and spits,
		-- and he rocks back on his wheels. A new bale slides into the mouth from inside.
		local firing = attackAge >= 0 and attackAge < 0.35
		local press = if not firing
			then 0
			elseif attackAge < 0.08 then attackAge / 0.08
			else math.max(0, 1 - (attackAge - 0.08) / 0.12)
		local recoil = if firing and attackAge >= 0.08 then math.sin(((attackAge - 0.08) / 0.27) * math.pi) else 0

		local roll = if spinning then time * 16 elseif moving or dashing then time * (if dashing then 16 else 9) else 0
		for _, wheel in wheels do
			wheel.rotation.x = roll
		end
		body.position.y = if moving then math.abs(phase) * 0.05 else 0
		body.rotation.y = if spinning then time * 14 else 0

		local breathe = if moving then 0 else math.sin(time * 2) * 0.012
		torso.scale:set(1 + press * 0.07 - recoil * 0.03, 1 - press * 0.1 + recoil * 0.06 + breathe, 1 + press * 0.04)
		torso.rotation:set(
			(if moving then 0.04 + phase * 0.03 else 0) - recoil * 0.16 + (if dashing then 0.14 else 0),
			0,
			0.03 + (if moving then math.sin(time * freq * 0.5) * 0.05 else math.sin(time * 1.1) * 0.01)
		)
		torso.position.z = -recoil * 0.06

		-- The bale in the mouth: pushed out by the press, gone while it flies, then a new one slides in.
		local reload = if attackAge >= 0.35 and attackAge < 0.7 then 1 - (attackAge - 0.35) / 0.35 else 0
		baleFront.visible = not (attackAge >= 0.12 and attackAge < 0.35)
		local shove = if firing and attackAge < 0.12 then (attackAge / 0.12) * 0.35 else 0
		baleFront.position:set(
			baleRest.x,
			baleRest.y,
			baleRest.z + shove - reload * 0.32 + (if moving then math.abs(phase) * 0.015 else 0)
		)
		baleFront.rotation.z = if moving then math.sin(time * freq + 1) * 0.03 else 0

		-- The pickup chews: slow at rest, fast on the move and when he presses.
		reel.rotation.x = -time * (if dashing or spinning then 20 elseif moving then 12 else 3) - press * 1.2
		flywheel.rotation.x = time * (if dashing or spinning then 14 elseif moving then 8 else 2.2) + recoil * 2
		stem.rotation.z = math.sin(time * (if moving then 9 else 2.5)) * 0.12 - recoil * 0.3

		-- Eyes squeeze while he presses and pop when he spits; the brows jump.
		local stare = 1 + recoil * 0.2 - press * 0.15
		for _, eye in eyes do
			eye.scale:set(stare, stare * (1 - press * 0.45), 1)
		end
		for _, brow in brows do
			brow.position.y = browY + recoil * 0.05 - press * 0.03
		end

		local shiver = if moving or firing then 0.14 else 0.05
		for idx, tuft in tufts do
			tuft.rotation:set(
				math.sin(time * (if moving then 13 else 3) + idx * 1.7) * shiver,
				0,
				math.cos(time * (if moving then 11 else 2.6) + idx) * shiver
			)
		end
		baleBack.rotation.z = if moving then math.sin(time * freq - 1) * 0.06 else 0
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
