--!nocheck
-- Robô Torradeira, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/toaster-bot.ts).
--
-- A big white toaster that got up and walks, proud and grumpy: a wide box body with an angry grin
-- on the front, two slices of toast peeking out of the glowing slots on the lid, a glowing vent on
-- the -X end and the lever on the +X end, chunky grey arms with cube fists in red cuffs, short grey
-- block legs, and the power cord dragging behind like a tail. The slots are the cannon: when he
-- fires, the lever slams down and both toasts jump out.
--
-- Rig contract (skins and animate use these): body, torso, shell, base, skirt, lid, slots, glow,
-- toasts, toast-front, toast-back, lever, face, eye-left, eye-right, brow-left, brow-right, mouth,
-- shine, patch, bolts, vents, sparkles, arm-left, arm-right, hand-left, hand-right, leg-left,
-- leg-right, cord, cord-tip, plug.
--
-- The module is a callable table: `require(script)(G, P)` builds the model; the fields (colors,
-- dimensions, toastSlice) are for the skins and the toast turret.

local M = {}

-- Each logical part has its own hex, so a skin can repaint one without touching the others.
local CHROME = 0xeef0f2 -- the white shell
local CHROME_LIGHT = 0xc9d1d8 -- lid plate
local SHINE = 0xffffff
local CHROME_DARK = 0x9aa5b1 -- band around the foot of the shell
local PATCH = 0xb8c4cc
local BOLT = 0x6b7884
local BASE = 0x3e3a38
local SLOT = 0x20262a
local HEAT = 0xff8a1f -- PALETTE.carrot500
local TOAST = 0xd9a05b
local CRUMB = 0xf3d98b
local GRILL = 0x37414a -- vent frame
local LEVER = 0xe53935
local LEVER_ARM = 0x8a9aa3
local WIRE = 0x8f9aa6 -- arms
local MITT = 0xa3afbf -- fists
local CUFF = 0xe53935
local SPRING = 0x7d8894 -- legs
local FOOT = 0x4f5964
local CORD = 0x37474f
local PLUG = 0xf5f0e1
local PRONG = 0xcfd8dc
local SPARKLE = 0xfffdf5

-- The model's colors by part, for the skins to repaint (Skins/toaster-bot.luau).
M.TOASTER_COLORS = {
	chrome = CHROME,
	chromeLight = CHROME_LIGHT,
	shine = SHINE,
	chromeDark = CHROME_DARK,
	patch = PATCH,
	bolt = BOLT,
	base = BASE,
	slot = SLOT,
	heat = HEAT,
	toast = TOAST,
	crumb = CRUMB,
	grill = GRILL,
	lever = LEVER,
	leverArm = LEVER_ARM,
	wire = WIRE,
	mitt = MITT,
	cuff = CUFF,
	spring = SPRING,
	foot = FOOT,
	cord = CORD,
	plug = PLUG,
	prong = PRONG,
	sparkle = SPARKLE,
}

-- The toaster box, in the 'torso' group (its origin is the middle of the box's underside): the
-- white shell goes from `bottom` to `top`, `width` along X and `depth` along Z. The face is on the
-- front (+Z), the lever on the +X end, the glowing vent on the -X end. Skins dress it.
M.TOASTER_BODY = { width = 1.3, depth = 0.84, bottom = 0.06, top = 1.05 }
-- The two slots on the lid: each `length` along X and `width` along Z, centered at z = ±`z`.
M.TOASTER_SLOT = { length = 0.7, width = 0.18, z = 0.17 }
-- A slice of toast in its slot (its origin is its middle).
M.TOASTER_TOAST = { width = 0.52, height = 0.58, thick = 0.12 }

local W, D, B0, TOP = M.TOASTER_BODY.width, M.TOASTER_BODY.depth, M.TOASTER_BODY.bottom, M.TOASTER_BODY.top
local TOASTER_SLOT = M.TOASTER_SLOT
local TOAST_SIZE = M.TOASTER_TOAST
local HIP = 0.45
-- How much of a slice shows out of its slot at rest.
local TOAST_TIP = 0.16
local LEVER_UP = 0.78
local LEVER_DOWN = 0.3

-- A slice of toast standing up, centered on its origin, facing ±Z: a blocky bread outline (a loaf
-- with a wider crown) in brown crust, lighter crumb on both faces. 4 parts.
function M.toastSlice(G, width, height, thick)
	local g = G.group()
	local crust = G.part(
		G.merge(
			G.box(width * 0.86, height * 0.7, thick):translate(0, -height * 0.15, 0),
			G.box(width, height * 0.34, thick):translate(0, height * 0.33, 0)
		),
		TOAST,
		{ flat = true }
	)
	local crumb = G.part(
		G.merge(
			G.box(width * 0.68, height * 0.58, thick * 1.12):translate(0, -height * 0.15, 0),
			G.box(width * 0.82, height * 0.22, thick * 1.12):translate(0, height * 0.29, 0)
		),
		CRUMB,
		{ flat = true }
	)
	g:add(crust, crumb)
	return g
end

local function create(G, P)
	-- A four-pointed glint, the cartoon shine of the enamel. Faces +Z.
	local function sparkle(size)
		local geometry = G.merge(G.box(size * 1.7, size * 0.22, size * 0.12), G.box(size * 0.22, size * 1.7, size * 0.12))
		return G.part(geometry, SPARKLE, { neon = true })
	end

	-- Chunky arm from the shoulder (the group's origin): upper arm out and down, forearm forward,
	-- a red cuff and a cube fist. The hand group is where things are held (+Z along the fist).
	local function arm(side)
		local group = G.group()
		local elbow = G.v3(side * 0.16, -0.24, 0.06)
		local wrist = G.v3(side * 0.14, -0.18, 0.38)
		group:add(P.blockLimb(G.v3(0, 0, 0), elbow, 0.16, 0.16, WIRE))
		group:add(P.blockLimb(elbow, wrist, 0.15, 0.15, WIRE))
		local hand = G.group()
		hand.position:copy(wrist)
		local cuff = G.part(G.box(0.2, 0.2, 0.08), CUFF, { flat = true })
		local fist = P.blockHand(0.24, MITT)
		fist.position.z = 0.14
		hand:add(cuff, fist)
		group:add(hand)
		return group, hand
	end

	local root = G.group("toaster-bot")

	local body = G.group("body")
	root:add(body)

	-- Short grey block legs.
	local legs = {}
	for _, side in { -1, 1 } do
		local l = P.blockLeg(HIP, 0.2, SPRING, FOOT, { name = if side < 0 then "leg-left" else "leg-right", bootHeight = 0.18, bootWidth = 0.3, bootLength = 0.4 })
		l.position:set(side * 0.32, HIP, 0)
		body:add(l)
		table.insert(legs, l)
	end

	-- The toaster box. It leans a little to one side, nose up (proud).
	local TILT = 0.035
	local NOSE_UP = -0.04
	local torso = G.group("torso")
	torso.position.y = HIP
	body:add(torso)

	local base = G.part(G.box(W - 0.1, 0.1, D - 0.1), BASE, { flat = true, name = "base" })
	base.position.y = 0.05
	torso:add(base)
	local shell = G.part(G.box(W, TOP - B0, D), CHROME, { flat = true, name = "shell" })
	shell.position.y = (B0 + TOP) / 2
	torso:add(shell)
	-- A grey band around the foot of the shell.
	local skirt = G.part(G.box(W + 0.03, 0.12, D + 0.03), CHROME_DARK, { flat = true, name = "skirt" })
	skirt.position.y = B0 + 0.07
	torso:add(skirt)

	-- The lid: a grey plate around the two slots, glowing inside.
	local lid = G.part(G.box(W - 0.24, 0.04, D - 0.16), CHROME_LIGHT, { flat = true, name = "lid" })
	lid.position.y = TOP + 0.02
	torso:add(lid)
	local function slotBox(z, h, inset)
		return G.box(TOASTER_SLOT.length - inset, h, TOASTER_SLOT.width - inset):translate(0, TOP + 0.03, z)
	end
	local slots = G.part(G.merge(slotBox(TOASTER_SLOT.z, 0.03, 0), slotBox(-TOASTER_SLOT.z, 0.03, 0)), SLOT, { name = "slots" })
	local glow = G.part(G.merge(slotBox(TOASTER_SLOT.z, 0.036, 0.05), slotBox(-TOASTER_SLOT.z, 0.036, 0.05)), HEAT, { neon = true, name = "glow" })
	torso:add(slots, glow)

	-- Two slices of toast peeking out of the slots, a little crooked, one higher than the other.
	local toasts = G.group("toasts")
	torso:add(toasts)
	local toastRest = TOP + TOAST_TIP - TOAST_SIZE.height / 2
	local slices = {}
	for _, def in {
		{ "toast-front", TOASTER_SLOT.z, 0.03, 0.05, 0 },
		{ "toast-back", -TOASTER_SLOT.z, -0.04, -0.06, 0.03 },
	} do
		local name, z, x, tilt, lift = def[1], def[2], def[3], def[4], def[5]
		local slice = M.toastSlice(G, TOAST_SIZE.width, TOAST_SIZE.height, TOAST_SIZE.thick)
		slice.name = name
		slice.position:set(x, toastRest + lift, z)
		slice.rotation.z = tilt
		toasts:add(slice)
		table.insert(slices, { slice = slice, x = x, z = z, tilt = tilt, rest = toastRest + lift })
	end

	-- The lever on the +X end: a dark track, and the red handle that slams down and springs back.
	local track = G.part(G.box(0.04, 0.6, 0.1), SLOT, { flat = true })
	track.position:set(W / 2 + 0.01, 0.55, 0.1)
	torso:add(track)
	local lever = G.group("lever")
	lever.position:set(W / 2, LEVER_UP, 0.1)
	local leverArm = G.part(G.box(0.12, 0.08, 0.1), LEVER_ARM, { flat = true })
	leverArm.position.x = 0.05
	local leverKnob = G.part(G.box(0.12, 0.14, 0.3), LEVER, { flat = true })
	leverKnob.position.x = 0.15
	lever:add(leverArm, leverKnob)
	torso:add(lever)

	-- The glowing vent on the -X end: three hot bars in a dark frame.
	local vents = G.group("vents")
	vents.position:set(-W / 2, 0.6, 0)
	torso:add(vents)
	local frame = G.part(G.box(0.04, 0.34, 0.44), GRILL, { flat = true })
	local bars = {}
	for i = -1, 1 do
		table.insert(bars, G.box(0.03, 0.24, 0.07):translate(-0.015, 0, i * 0.13))
	end
	vents:add(frame, G.part(G.merge(table.unpack(bars)), HEAT, { neon = true }))

	-- Face on the front: big angry eyes and a grin.
	local face = P.faceKit({ width = 0.46, eye = 0.24, mood = "angry", mouth = "grin", mouthY = -0.26, browTilt = 0.3 })
	face.position:set(0, 0.6, D / 2)
	torso:add(face)
	local browRight = face:getObjectByName("brow")
	browRight.name = "brow-right"
	local brows = {}
	for _, b in { face:getObjectByName("brow-left"), browRight } do
		table.insert(brows, { mesh = b, y = b.position.y })
	end
	local eyes = { face:getObjectByName("eye-left"), face:getObjectByName("eye-right") }

	-- Bolts at the corners of the face, and a riveted patch on the back.
	local boltPieces = {}
	for _, xy in { { -0.56, 0.95 }, { 0.56, 0.95 }, { -0.56, 0.27 } } do
		table.insert(boltPieces, G.box(0.06, 0.06, 0.03):translate(xy[1], xy[2], D / 2 + 0.01))
	end
	local bolts = G.part(G.merge(table.unpack(boltPieces)), BOLT, { name = "bolts" })
	torso:add(bolts)
	local patch = G.part(G.box(0.42, 0.32, 0.03), PATCH, { flat = true, name = "patch" })
	patch.position:set(0.3, 0.5, -D / 2 - 0.012)
	patch.rotation.z = 0.2
	for _, xy in { { -0.16, 0.11 }, { 0.16, -0.11 } } do
		local rivet = G.part(G.box(0.05, 0.05, 0.02), BOLT, { flat = true })
		rivet.position:set(xy[1], xy[2], -0.02)
		patch:add(rivet)
	end
	torso:add(patch)

	-- The shine of the enamel: slanted streaks on the front corner, and glints that twinkle.
	local shine = G.part(
		G.merge(
			G.box(0.07, 0.26, 0.012):rotateZ(-0.5):translate(0.5, 0.5, D / 2 + 0.006),
			G.box(0.04, 0.14, 0.012):rotateZ(-0.5):translate(0.41, 0.4, D / 2 + 0.006)
		),
		SHINE,
		{ name = "shine" }
	)
	torso:add(shine)
	local sparkles = G.group("sparkles")
	torso:add(sparkles)
	local glints = {}
	for _, def in {
		{ 0.55, TOP - 0.05, D / 2 + 0.02, 0.17, -0.75 },
		{ -0.56, TOP + 0.04, -D / 2 + 0.08, 0.11, -0.9 },
	} do
		local glint = sparkle(def[4])
		glint.position:set(def[1], def[2], def[3])
		glint.rotation.x = def[5] -- Leaning back, to face the game camera.
		sparkles:add(glint)
		table.insert(glints, glint)
	end

	-- Chunky arms with cube fists up in front of him.
	local arms = {}
	for _, side in { -1, 1 } do
		local group, hand = arm(side)
		group.name = if side < 0 then "arm-left" else "arm-right"
		hand.name = if side < 0 then "hand-left" else "hand-right"
		group.position:set(side * (W / 2 + 0.06), 0.5, -0.06)
		torso:add(group)
		table.insert(arms, group)
	end

	-- The power cord, dragging behind like a tail: it droops from the back to the ground, and the
	-- last stretch, with the plug, trails after it.
	local cord = G.group("cord")
	cord.position:set(0.14, HIP + 0.22, -D / 2 - 0.02)
	body:add(cord)
	local socket = G.part(G.box(0.16, 0.16, 0.08), BASE, { flat = true })
	cord:add(socket)
	local drop = cord.position.y - 0.04
	local cordEnd = G.v3(0.03, -drop, -0.42)
	local mid = G.v3(-0.02, -drop * 0.6, -0.2)
	cord:add(P.blockLimb(G.v3(0, 0, -0.02), mid, 0.07, 0.07, CORD), P.blockLimb(mid, cordEnd, 0.07, 0.07, CORD))
	local cordTip = G.group("cord-tip")
	cordTip.position:copy(cordEnd)
	cord:add(cordTip)
	cordTip:add(P.blockLimb(G.v3(0, 0, 0), G.v3(-0.04, 0, -0.3), 0.07, 0.07, CORD))
	local plug = G.group("plug")
	plug.position:set(-0.04, 0.02, -0.3)
	plug.rotation.y = -0.35
	local plugBody = G.part(G.box(0.18, 0.12, 0.18), PLUG, { flat = true })
	plugBody.position.z = -0.08
	local prongs = G.part(
		G.merge(
			G.box(0.03, 0.05, 0.13):translate(-0.045, 0, -0.22),
			G.box(0.03, 0.05, 0.13):rotateY(0.45):translate(0.06, 0, -0.21) -- One prong is bent.
		),
		PRONG
	)
	plug:add(plugBody, prongs)
	cordTip:add(plug)

	local function animate(state)
		local time, moving, attackAge = state.time, state.moving, state.attackAge
		local freq = if moving then 10 else 2
		local phase = math.sin(time * freq)

		-- Firing (the attack and the super alike): the lever slams down, the box squashes and then
		-- jumps, both toasts shoot out of the slots, and the whole thing rocks back.
		local firing = attackAge < 0.3
		local kick = if firing then math.sin((attackAge / 0.3) * math.pi) else 0
		local slam
		if not firing then
			slam = 0
		elseif attackAge < 0.04 then
			slam = attackAge / 0.04
		elseif attackAge < 0.16 then
			slam = 1
		else
			slam = 1 - (attackAge - 0.16) / 0.14
		end
		local jolt
		if not firing then
			jolt = 1
		elseif attackAge < 0.04 then
			jolt = 1 - (attackAge / 0.04) * 0.14
		elseif attackAge < 0.12 then
			jolt = 0.86 + ((attackAge - 0.04) / 0.08) * 0.26
		else
			jolt = 1.12 - ((attackAge - 0.12) / 0.18) * 0.12
		end

		-- Waddle: the box rocks from side to side over the stomping legs.
		body.position.y = if moving then math.abs(phase) * 0.1 else 0
		local stretch = jolt * (if moving then 1 + (math.abs(phase) - 0.5) * 0.08 else 1 + phase * 0.015)
		local squeeze = 1 / math.sqrt(stretch)
		torso.scale:set(squeeze, stretch, squeeze)
		torso.rotation:set(
			NOSE_UP - kick * 0.2,
			if moving then phase * 0.07 else 0,
			TILT + (if moving then phase * 0.12 else math.sin(time * 1.1) * 0.012)
		)
		torso.position:set(0, HIP + (jolt - 1) * 0.3, -kick * 0.07)
		for i, l in legs do
			local swing = if moving then (if i == 2 then -phase else phase) else 0
			l.rotation.x = swing * 0.5
		end

		lever.position.y = LEVER_UP - slam * (LEVER_UP - LEVER_DOWN) + (if moving then math.abs(phase) * 0.015 else 0)

		-- Toasts: they jump out and are gone (they are flying now); new ones rise slowly into place.
		local launched = attackAge < 0.14
		local reloading = attackAge >= 0.3 and attackAge < 0.75
		for idx, s in slices do
			local i = idx - 1
			s.slice.visible = launched or attackAge >= 0.3
			local lift = if moving then math.abs(math.sin(time * freq - 0.9 - i)) * 0.035 else math.sin(time * 2 + i * 2) * 0.006
			local lean = s.tilt
			if launched then
				local u = attackAge / 0.14
				lift = (1 - (1 - u) * (1 - u)) * (0.72 + i * 0.12)
				lean = s.tilt + u * (if i ~= 0 then -0.45 else 0.4)
			elseif reloading then
				lift -= (1 - (attackAge - 0.3) / 0.45) * 0.24
			end
			s.slice.position.x = s.x
			s.slice.position.y = s.rest + lift
			s.slice.rotation.z = lean
		end

		-- He squints and the brows come down when he fires.
		for _, e in eyes do
			e.scale.y = 1 - kick * 0.45
		end
		for idx, b in brows do
			local i = idx - 1
			b.mesh.position.y = b.y - kick * 0.04 + (if moving then 0 else math.sin(time * 1.1 + i) * 0.004)
		end

		-- Arms: pumping while he walks, thrown up and apart by the recoil.
		for idx, a in arms do
			local i = idx - 1
			local side = if i ~= 0 then 1 else -1
			local swing = if moving then (if i ~= 0 then phase else -phase) * 0.45 else math.sin(time * 2 + i * 1.5) * 0.05
			a.rotation:set(swing - kick * 0.9, 0, side * kick * 0.45)
		end

		-- The cord swings behind, each stretch later than the one before.
		cord.rotation.y = math.sin(time * freq * 0.5 - 1.2) * (if moving then 0.38 else 0.05) + kick * 0.2
		cordTip.rotation.y = math.sin(time * freq * 0.5 - 2.4) * (if moving then 0.7 else 0.1) - kick * 0.4
		plug.rotation.z = if moving then math.sin(time * freq - 2.8) * 0.3 else 0

		for idx, glint in glints do
			local i = idx - 1
			local twinkle = math.abs(math.sin(time * 1.7 + i * 1.3))
			glint.scale:setScalar(0.55 + twinkle * 0.45 + kick * 0.3)
			glint.rotation.z = time * 0.6 + i
		end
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
