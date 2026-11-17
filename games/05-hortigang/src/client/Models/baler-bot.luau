--!nocheck
-- Port of packages/client/src/models/baler-bot.ts
--
-- Robô Enfardadeira: an old hay baler, patched up and greedy for straw, who spits the bales he
-- presses. A red sheet-metal chamber on two lugged tires; the square mouth in front always has a
-- bale in it, over the pickup (a drum of spring teeth that spins like a chewing jaw). Headlights for
-- eyes (one smaller, under a bent visor), a straw in the corner of the mouth like a farmer's grass
-- stem, a big flywheel on his right side, the knotter's curved needles on his back and the bale
-- chute behind. Straw escapes from every seam.
--
-- His attack presses (the chamber squashes), then spits the bale and rocks back; a new one slides
-- into his mouth. The super is the same spit, harder.
--
-- Named parts (skins hang on them): body, torso, chamber, skirt, lid, face, mouth, bale-front,
-- grass-stem, eye-left, eye-right, visor, pickup, pickup-reel, pickup-guard, flywheel, needles,
-- spool, chute, bale-back, patch, straw, wheel-left, wheel-right (each turns its 'wheel-left-spin' /
-- 'wheel-right-spin' child; a skin may move the wheel and put another tire in the spin group).
--
-- The module is a callable table: `require(script)(G, P)` builds the model; the fields are the
-- exports of the TS file (BALER_COLORS, BALER_BOX, hayBale) for the skins.
--
-- Approximations (Roblox mobile part budget): RoundedBoxGeometry -> box; the pickup's spring teeth
-- are one straight tine each (TS: a tapered tine plus a bent tip, 4 Parts per tooth here); the
-- grass stem is a straight cylinder (TS tapers it); the open half-cylinder guard over the pickup is
-- three curved plates along its arc.

local M = {}

local PALETTE = {
	robotSteel = 0xb0bec5,
	cream = 0xfff3d6,
	tractorRed = 0xb8432f,
	hay = 0xe8c35a,
}

-- Each logical part has its own hex, so a skin can repaint one without touching the others.
local SHEET = PALETTE.tractorRed
local SHEET_DARK = 0x8e3324
local FRAME = PALETTE.robotSteel
local FRAME_DARK = 0x6f828c
local PLATE = 0x9fb0b8
local BOLT = 0x5f7480
local TIRE = 0x2f3437
local HUB = 0xf2e3c2
local HAY = PALETTE.hay
local STRAW = 0xf3d98b
local TWINE = 0x6b4a2b
local MOUTH = 0x2a1f1a
local LENS = 0xfff3b0
local HOUSING = 0x7f9099
local VISOR = 0x4b5a62
local REEL = 0x55626a
local TINE = 0xd7dde0
local FLYWHEEL = 0x3c474d
local WEIGHT = PALETTE.cream

-- The colors of the original model, by part (skins repaint them: Skins/baler-bot.luau).
M.BALER_COLORS = {
	sheet = SHEET,
	sheetDark = SHEET_DARK,
	frame = FRAME,
	frameDark = FRAME_DARK,
	plate = PLATE,
	bolt = BOLT,
	tire = TIRE,
	hub = HUB,
	hay = HAY,
	straw = STRAW,
	twine = TWINE,
	mouth = MOUTH,
	lens = LENS,
	housing = HOUSING,
	visor = VISOR,
	reel = REEL,
	tine = TINE,
	flywheel = FLYWHEEL,
	weight = WEIGHT,
}

-- The bale chamber, in the 'torso' group (before the model's scale): a box `width` along X from
-- `bottom` to `top`, from `back` to `front` along Z. The face is on the front.
M.BALER_BOX = { width = 1.0, bottom = 0.36, top = 1.2, back = -0.56, front = 0.42 }
-- The whole robot is built at this size and scaled up to stand beside the rest of the cast.
local SCALE = 1.16
local W, B0, TOP, BACK, FRONT =
	M.BALER_BOX.width, M.BALER_BOX.bottom, M.BALER_BOX.top, M.BALER_BOX.back, M.BALER_BOX.front
local MID_Z = (BACK + FRONT) / 2

-- A square bale of hay centered on its origin, with two bands of twine around it (along X).
function M.hayBale(G, _P, width, height, depth, colors)
	colors = colors or { hay = HAY, straw = STRAW, twine = TWINE }
	local g = G.group()
	g:add(G.part(G.box(width, height, depth), colors.hay, { flat = true }))
	-- Bands of twine around the bale, and loose ends of straw on its faces.
	local bands = {}
	for i, side in { -1, 1 } do
		bands[i] = G.box(0.035, height + 0.02, depth + 0.02):translate(side * width * 0.24, 0, 0)
	end
	g:add(G.part(G.merge(table.unpack(bands)), colors.twine))
	g:add(
		G.part(
			G.merge(
				G.box(width * 0.3, 0.02, 0.012)
					:rotateZ(0.2)
					:translate(-0.05, height * 0.18, depth / 2),
				G.box(width * 0.22, 0.02, 0.012)
					:rotateZ(-0.15)
					:translate(0.08, -height * 0.15, depth / 2),
				G.box(width * 0.26, 0.02, 0.012)
					:rotateZ(0.1)
					:translate(0.02, height * 0.05, -depth / 2),
				G.box(width * 0.3, 0.012, 0.02)
					:rotateY(0.2)
					:translate(-0.04, height / 2, depth * 0.15)
			),
			colors.straw
		)
	)
	return g
end

local function create(G, P)
	local F = require(script.Parent["farm-parts"])(G, P)

	local root = G.group("baler-bot")

	local body = G.group("body")
	body.scale:setScalar(SCALE)
	root:add(body)

	-- Two fat lugged tires a little behind the middle.
	local WHEEL_R = 0.31
	local wheels = {}
	for _, side in { -1, 1 } do
		local wheel = G.group(if side < 0 then "wheel-left" else "wheel-right")
		wheel.position:set(side * 0.62, WHEEL_R, -0.2)
		local spin = G.group(wheel.name .. "-spin")
		spin:add(F.tractorTire(WHEEL_R, 0.2, { tire = TIRE, hub = HUB, bolt = BOLT }))
		wheel:add(spin)
		body:add(wheel)
		table.insert(wheels, spin)
	end

	-- Everything above the axle rocks together. It leans a little to the left (broken on purpose).
	local torso = G.group("torso")
	body:add(torso)

	-- A steel frame under the chamber, and the axle.
	local frame = G.part(
		G.merge(
			G.box(W - 0.12, 0.1, FRONT - BACK - 0.1):translate(0, B0 - 0.03, MID_Z),
			G.cylinder(0.06, 0.06, 1.2, 6):rotateZ(math.pi / 2):translate(0, WHEEL_R, -0.2)
		),
		FRAME_DARK,
		{ flat = true }
	)
	torso:add(frame)

	local chamber = G.part(G.box(W, TOP - B0, FRONT - BACK), SHEET, { flat = true })
	chamber.name = "chamber"
	chamber.position:set(0, (B0 + TOP) / 2, MID_Z)
	torso:add(chamber)
	-- A darker band around the foot of the chamber.
	local skirt = G.part(G.box(W + 0.02, 0.1, FRONT - BACK + 0.02), SHEET_DARK, { flat = true })
	skirt.name = "skirt"
	skirt.position:set(0, B0 + 0.06, MID_Z)
	torso:add(skirt)

	-- A steel lid bolted on top, crooked and too small.
	local lid = G.group("lid")
	lid.position:set(0.04, TOP + 0.02, MID_Z - 0.02)
	lid.rotation.y = 0.07
	lid:add(G.part(G.box(W - 0.14, 0.05, FRONT - BACK - 0.2), FRAME, { flat = true }))
	lid:add(F.bolts({
		{ -0.38, 0.03, 0.33 },
		{ 0.38, 0.03, 0.33 },
		{ -0.38, 0.03, -0.33 },
		{ 0.38, 0.03, -0.33 },
		{ 0, 0.03, 0.34 },
	}, BOLT, G.v3(0, 1, 0)))
	torso:add(lid)

	-- The knotter's two curved needles, arched over the back of the lid, and the spool of twine.
	local needleArcs = {}
	for i, x in { -0.24, 0.2 } do
		needleArcs[i] =
			G.torus(0.2, 0.035, 5, 10, math.pi * 0.95):rotateY(math.pi / 2):translate(x, 0, 0)
	end
	local needles = G.part(G.merge(table.unpack(needleArcs)), FRAME_DARK, { flat = true })
	needles.name = "needles"
	needles.position:set(0, TOP + 0.04, MID_Z - 0.06)
	torso:add(needles)
	local spool = G.group("spool")
	spool.position:set(-0.02, TOP + 0.13, BACK + 0.17)
	spool:add(G.part(G.cylinder(0.11, 0.11, 0.2, 8):rotateZ(math.pi / 2), TWINE, { flat = true }))
	spool:add(
		G.part(
			G.cylinder(0.14, 0.14, 0.03, 8):rotateZ(math.pi / 2):translate(0.11, 0, 0),
			FRAME_DARK
		)
	)
	spool:add(
		G.part(
			G.cylinder(0.14, 0.14, 0.03, 8):rotateZ(math.pi / 2):translate(-0.11, 0, 0),
			FRAME_DARK
		)
	)
	torso:add(spool)

	-- The face, on the front of the chamber.
	local face = G.group("face")
	face.position.z = FRONT
	torso:add(face)
	-- The square mouth, with a steel lip over it and a bale always in it.
	local MOUTH_Y = 0.63
	local mouth = G.part(G.box(0.7, 0.36, 0.04), MOUTH)
	mouth.name = "mouth"
	mouth.position:set(0, MOUTH_Y, 0.005)
	face:add(mouth)
	local lip = G.part(G.box(0.82, 0.08, 0.08), FRAME, { flat = true })
	lip.position:set(0, MOUTH_Y + 0.22, 0.03)
	lip.rotation.z = -0.03
	lip:add(F.bolts({ { -0.33, 0, 0.045 }, { 0.33, 0, 0.045 } }, BOLT))
	face:add(lip)
	local BALE = { width = 0.6, height = 0.28, depth = 0.5 }
	local baleRest = G.v3(0.01, MOUTH_Y - 0.02, -BALE.depth / 2 + 0.13)
	local baleFront = M.hayBale(G, P, BALE.width, BALE.height, BALE.depth)
	baleFront.name = "bale-front"
	face:add(baleFront)
	-- A long stem of grass in the corner of the mouth, like a farmer chewing (straight here: the TS
	-- stem tapers from 0.018 to 0.012, which would be two Parts).
	local stem = G.group("grass-stem")
	stem.position:set(0.3, MOUTH_Y - 0.1, 0.06)
	stem:add(
		G.part(
			G.cylinder(0.015, 0.015, 0.42, 4):translate(0, 0.21, 0):rotateZ(-1.1):rotateY(-0.5),
			STRAW
		)
	)
	face:add(stem)

	-- Headlights for eyes: a big one, and a small one under a bent visor.
	local eyes = {}
	for _, spec in { { "eye-left", -0.25, 0.99, 0.15 }, { "eye-right", 0.28, 1.02, 0.105 } } do
		local name, x, y, size = spec[1], spec[2], spec[3], spec[4]
		local light = F.headlight(size, { housing = HOUSING, lens = LENS })
		light.group.name = name
		light.group.position:set(x, y, -0.03)
		-- Tilted up a little: the camera of the game looks down on him.
		light.group.rotation.x = -0.25
		face:add(light.group)
		table.insert(eyes, light)
	end
	local visor = G.part(G.box(0.32, 0.06, 0.22), VISOR, { flat = true })
	visor.name = "visor"
	visor.position:set(0, 0.16, 0.12)
	visor.rotation:set(0.25, 0, 0.32)
	eyes[2].group:add(visor)

	-- The pickup under the mouth: a drum with rows of spring teeth that turns up into the mouth.
	local pickup = G.group("pickup")
	pickup.position:set(0, 0.24, FRONT + 0.2)
	torso:add(pickup)
	local reel = G.group("pickup-reel")
	pickup:add(reel)
	reel:add(G.part(G.cylinder(0.1, 0.1, 0.96, 8):rotateZ(math.pi / 2), REEL, { flat = true }))
	local ROWS = 5
	local TEETH = 6
	local teeth = {}
	for i = 0, ROWS * TEETH - 1 do
		local row = math.floor(i / TEETH)
		local x = -0.4 + ((i % TEETH) / (TEETH - 1)) * 0.8 + (row % 2) * 0.05
		-- TS: a tapered tine (0.02 to 0.016) with its tip bent back; one straight tine here (the
		-- bent tip and the taper would make 4 Parts per tooth, 120 for the drum).
		teeth[i + 1] = G.cylinder(0.018, 0.018, 0.15, 4)
			:translate(0, 0.16, 0)
			:translate(x, 0, 0)
			:rotateX((row / ROWS) * math.pi * 2)
	end
	reel:add(G.part(G.merge(table.unpack(teeth)), TINE))
	-- The guard over the pickup, open at the front, with the side plates that hold the drum.
	-- TS: an open cylinder of radius 0.3 (thetaStart 1.45, thetaLength 1.7) turned along X, which
	-- covers the drum from the top round to the back; three curved plates along that arc here.
	local guardPieces = {}
	local GUARD_PLATES = 3
	for k = 0, GUARD_PLATES - 1 do
		local theta = 1.45 + (k + 0.5) / GUARD_PLATES * 1.7
		local width = 0.3 * 1.7 / GUARD_PLATES * 1.08
		table.insert(
			guardPieces,
			G.box(1.0, 0.02, width)
				:rotateX(math.pi / 2 - theta)
				:translate(0, 0.3 * math.sin(theta), 0.3 * math.cos(theta))
		)
	end
	for _, side in { -1, 1 } do
		table.insert(guardPieces, G.box(0.04, 0.22, 0.3):translate(side * 0.5, 0.08, -0.12))
	end
	local guard = G.part(G.merge(table.unpack(guardPieces)), SHEET_DARK, { flat = true })
	guard.name = "pickup-guard"
	pickup:add(guard)

	-- The flywheel on his right side: a heavy spoked wheel with a cream counterweight, always turning.
	local flywheel = G.group("flywheel")
	flywheel.position:set(W / 2 + 0.07, 0.86, 0.04)
	torso:add(flywheel)
	local FLY_R = 0.31
	local wheelParts = G.group()
	flywheel:add(wheelParts)
	wheelParts:add(
		G.part(G.torus(FLY_R, 0.055, 5, 14):rotateY(math.pi / 2), FLYWHEEL, { flat = true })
	)
	local spokes = { G.cylinder(0.08, 0.08, 0.12, 8):rotateZ(math.pi / 2) }
	for i = 0, 3 do
		table.insert(spokes, G.box(0.04, FLY_R * 2, 0.05):rotateX((i * math.pi) / 4))
	end
	wheelParts:add(G.part(G.merge(table.unpack(spokes)), FLYWHEEL, { flat = true }))
	local weight = G.part(G.box(0.1, 0.12, 0.2), WEIGHT, { flat = true })
	weight.position:set(0, FLY_R - 0.02, 0)
	wheelParts:add(weight)

	-- The bale chute behind: two rails sloping down, a bale halfway out on them.
	local chute = G.group("chute")
	chute.position:set(0, 0.55, BACK)
	torso:add(chute)
	local rails = {}
	for i, side in { -1, 1 } do
		rails[i] = G.box(0.06, 0.06, 0.5):translate(side * 0.3, 0, -0.22)
	end
	chute:add(G.part(G.merge(table.unpack(rails)), FRAME_DARK, { flat = true }))
	chute.rotation.x = -0.45
	local baleBack = M.hayBale(G, P, 0.54, 0.26, 0.42)
	baleBack.name = "bale-back"
	baleBack.position:set(0, 0.17, -0.16)
	chute:add(baleBack)

	-- A plate riveted crooked over a hole in his left side.
	local patch = G.group("patch")
	patch.position:set(-W / 2 - 0.012, 0.78, -0.1)
	patch.rotation:set(0.18, -math.pi / 2, 0)
	patch:add(G.part(G.box(0.36, 0.3, 0.03), PLATE, { flat = true }))
	patch:add(F.bolts({
		{ -0.14, 0.11, 0.02 },
		{ 0.14, 0.11, 0.02 },
		{ -0.14, -0.11, 0.02 },
	}, BOLT))
	torso:add(patch)
	-- Bolts at the corners of the face and along the sides.
	torso:add(F.bolts({
		{ -0.44, 1.14, FRONT + 0.01 },
		{ 0.44, 1.14, FRONT + 0.01 },
		{ -0.44, 0.44, FRONT + 0.01 },
		{ 0.44, 0.44, FRONT + 0.01 },
	}, BOLT))

	-- Straw escaping from the seams (it shivers when he moves).
	local straw = G.group("straw")
	torso:add(straw)
	local tufts = {}
	for _, spec in
		{
			{ -0.36, MOUTH_Y + 0.18, FRONT + 0.03, { -0.6, 1, 0.5 }, 6, 0.24 },
			{ 0.36, MOUTH_Y - 0.17, FRONT + 0.03, { 0.7, -0.4, 0.6 }, 5, 0.2 },
			{ -W / 2, 0.98, 0.25, { -1, 0.5, 0.2 }, 5, 0.22 },
			{ W / 2, 0.5, -0.36, { 1, 0.2, -0.3 }, 4, 0.18 },
			{ 0.3, TOP + 0.02, -0.35, { 0.4, 1, -0.4 }, 5, 0.2 },
			{ -0.25, B0 + 0.1, BACK, { -0.3, -0.1, -1 }, 5, 0.2 },
		}
	do
		local dir = spec[4]
		local tuft = G.part(
			F.pointAlong(F.strawGeometry(spec[5], spec[6]), G.v3(dir[1], dir[2], dir[3])),
			STRAW
		)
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
		local recoil = if firing and attackAge >= 0.08
			then math.sin(((attackAge - 0.08) / 0.27) * math.pi)
			else 0

		local roll = if spinning
			then time * 16
			elseif moving or dashing then time * (if dashing then 16 else 9)
			else 0
		for _, wheel in wheels do
			wheel.rotation.x = roll
		end
		body.position.y = if moving then math.abs(phase) * 0.05 else 0
		body.rotation.y = if spinning then time * 14 else 0

		local breathe = if moving then 0 else math.sin(time * 2) * 0.012
		torso.scale:set(
			1 + press * 0.07 - recoil * 0.03,
			1 - press * 0.1 + recoil * 0.06 + breathe,
			1 + press * 0.04
		)
		torso.rotation:set(
			(if moving then 0.04 + phase * 0.03 else 0)
				- recoil * 0.16
				+ (if dashing then 0.14 else 0),
			0,
			0.035
				+ (
					if moving
						then math.sin(time * freq * 0.5) * 0.05
						else math.sin(time * 1.1) * 0.01
				)
		)
		torso.position.z = -recoil * 0.06

		-- The bale in the mouth: pushed out by the press, gone while it flies, then a new one slides in.
		local reload = if attackAge >= 0.35 and attackAge < 0.7
			then 1 - (attackAge - 0.35) / 0.35
			else 0
		baleFront.visible = not (attackAge >= 0.12 and attackAge < 0.35)
		local shove = if firing and attackAge < 0.12 then (attackAge / 0.12) * 0.35 else 0
		baleFront.position:set(
			baleRest.x,
			baleRest.y,
			baleRest.z + shove - reload * 0.32 + (if moving then math.abs(phase) * 0.015 else 0)
		)
		baleFront.rotation.z = if moving then math.sin(time * freq + 1) * 0.03 else 0

		-- The pickup chews: slow at rest, fast on the move and when he presses.
		reel.rotation.x = -time * (if dashing or spinning then 20 elseif moving then 12 else 3)
			- press * 1.2
		flywheel.rotation.x = time * (if dashing or spinning then 14 elseif moving then 8 else 2.2)
			+ recoil * 2
		stem.rotation.z = math.sin(time * (if moving then 9 else 2.5)) * 0.12 - recoil * 0.3

		-- Eyes pop when he spits; the visor jumps.
		local stare = 1 + recoil * 0.18 - press * 0.25
		for _, eye in eyes do
			eye.ball.scale:set(stare, stare * (1 - press * 0.3), 0.65)
		end
		visor.rotation.z = 0.32 - recoil * 0.3

		local shiver = if moving or firing then 0.14 else 0.05
		for idx, tuft in tufts do
			local i = idx - 1 -- TS index
			tuft.rotation:set(
				math.sin(time * (if moving then 13 else 3) + i * 1.7) * shiver,
				0,
				math.cos(time * (if moving then 11 else 2.6) + i) * shiver
			)
		end
		baleBack.rotation.z = if moving then math.sin(time * freq - 1) * 0.06 else 0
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
