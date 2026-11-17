--!nocheck
-- Port of packages/client/src/models/toast-turret.ts
--
-- Torradeira de Guarda: the turret the Robô Torradeira plants. A small one-slot toaster with a
-- single knob eye, wobbling on a fat spring over a round base. The base, the lid, the band around
-- its foot and the lamp on its antenna are in the team's color, so anyone can tell whose it is from
-- above. Standing guard, the lamp blinks slowly; when it fires, a toast jumps out of the slot.
--
-- Callable table: `require(script)(G, P, team)` builds the model; `.TOAST_TURRET_DEBRIS` is the
-- debris palette. RoundedBoxGeometry -> box; the lamp's unlit material -> neon (its outline dropped).

local M = {}

local PALETTE = {
	carrot500 = 0xff8a1f,
	robotSteel = 0xb0bec5,
	outline = 0x1a1a1a,
	cream = 0xfff3d6,
	teamBlue = 0x3d8bff,
	tomato500 = 0xff4d4d,
}

local CHROME = PALETTE.robotSteel
local CHROME_DARK = 0x78909c
local BOLT = 0x455a64
local SLOT = 0x20262a
local HEAT = PALETTE.carrot500
local TOAST = 0xd9a05b
local EYE_RING = 0x4e342e
local DIAL = PALETTE.cream
local PUPIL = PALETTE.outline
local BROW = 0x33251f
local GRILL = 0x263238
local SPRING = 0x90a4ae
local BAKELITE = 0x3e2723

M.TOAST_TURRET_DEBRIS = { CHROME, TOAST, BAKELITE }

local BASE_TOP = 0.16
local SPRING_HEIGHT = 0.7
local HEAD = { width = 0.9, height = 0.6, depth = 0.58, radius = 0.12 }
local SLICE = { width = 0.44, height = 0.46, thick = 0.11 }
local TOAST_TIP = 0.12

-- THREE.Color math (three r152+ works in linear sRGB: hex in and out are sRGB).
local function toLinear(c)
	c /= 255
	return if c < 0.04045 then c * 0.0773993808 else (c * 0.9478672986 + 0.0521327014) ^ 2.4
end
local function toSrgb(c)
	return if c < 0.0031308 then c * 12.92 else 1.055 * c ^ 0.41666 - 0.055
end
local function linear(hex)
	return {
		toLinear(bit32.band(bit32.rshift(hex, 16), 255)),
		toLinear(bit32.band(bit32.rshift(hex, 8), 255)),
		toLinear(bit32.band(hex, 255)),
	}
end
local function toHex(c)
	local function ch(v)
		return math.floor(math.clamp(toSrgb(v) * 255, 0, 255) + 0.5)
	end
	return ch(c[1]) * 65536 + ch(c[2]) * 256 + ch(c[3])
end
local function lerpColor(a, b, t)
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end

local function create(G, _P, team)
	local toaster = require(script.Parent["toaster-bot"])
	local TEAM_COLORS = G.TEAM_COLORS or { blue = PALETTE.teamBlue, red = PALETTE.tomato500 }

	local root = G.group("toast-turret")
	local color = TEAM_COLORS[team] or TEAM_COLORS.blue
	local white = linear(0xffffff)
	local base0 = linear(color)
	local light = lerpColor(base0, white, 0.55)
	local dim = { base0[1] * 0.45, base0[2] * 0.45, base0[3] * 0.45 }

	-- Round base bolted to the ground, in the team's color, with a dark hub for the spring.
	local base = G.part(G.cylinder(0.5, 0.58, BASE_TOP, 10), color, { flat = true })
	base.position.y = BASE_TOP / 2
	root:add(base)
	local hub = G.part(G.cylinder(0.24, 0.3, 0.1, 8), BAKELITE, { flat = true })
	hub.position.y = BASE_TOP + 0.04
	root:add(hub)
	local boltPieces = {}
	for i = 0, 4 do
		local angle = (i / 5) * math.pi * 2 + 0.3
		table.insert(boltPieces, G.cylinder(0.045, 0.045, 0.05, 6):translate(math.cos(angle) * 0.41, BASE_TOP + 0.01, math.sin(angle) * 0.41))
	end
	local bolts = G.part(G.merge(table.unpack(boltPieces)), BOLT)
	root:add(bolts)

	-- Everything above the base wobbles on the spring.
	local neck = G.group()
	neck.position.y = BASE_TOP
	root:add(neck)
	local spring = G.part(toaster.coilGeometry(G, 0.17, SPRING_HEIGHT + 0.1, 4, 0.045), SPRING)
	neck:add(spring)

	local head = G.group()
	head.position.y = SPRING_HEIGHT
	neck:add(head)
	local plate = G.part(G.box(HEAD.width - 0.12, 0.1, HEAD.depth - 0.12), BAKELITE, { flat = true })
	plate.position.y = 0.04
	head:add(plate)
	local shell = G.part(G.box(HEAD.width, HEAD.height, HEAD.depth), CHROME, { flat = true })
	shell.position.y = 0.06 + HEAD.height / 2
	head:add(shell)
	local top = 0.06 + HEAD.height
	-- Team color: a band around the foot of the shell, and the lid around the slot.
	local band = G.part(G.box(HEAD.width + 0.03, 0.12, HEAD.depth + 0.03), color, { flat = true })
	band.position.y = 0.2
	head:add(band)
	local lid = G.part(G.box(HEAD.width - 0.2, 0.035, HEAD.depth - 0.2), color, { flat = true })
	lid.position.y = top + 0.008
	head:add(lid)
	local slot = G.part(G.box(SLICE.width + 0.12, 0.02, 0.17), SLOT)
	slot.position.y = top + 0.025
	head:add(slot)
	local glow = G.part(
		G.merge(
			G.box(SLICE.width + 0.08, 0.012, 0.028):translate(0, top + 0.037, -0.067),
			G.box(SLICE.width + 0.08, 0.012, 0.028):translate(0, top + 0.037, 0.067)
		),
		HEAT,
		{ neon = true }
	)
	head:add(glow)
	local sliceRest = top + TOAST_TIP - SLICE.height / 2
	local slice = toaster.toastSlice(G, SLICE.width, SLICE.height, SLICE.thick)
	slice.position.y = sliceRest
	slice.rotation.z = -0.06
	head:add(slice)

	-- One big knob eye under a heavy brow, and a little vent grill for a mouth.
	local eye = G.group()
	eye.position:set(-0.03, 0.42, HEAD.depth / 2 + 0.03)
	head:add(eye)
	local ring = G.part(G.cylinder(0.17, 0.18, 0.08, 10):rotateX(math.pi / 2), EYE_RING, { flat = true })
	local dial = G.part(G.cylinder(0.135, 0.135, 0.05, 10):rotateX(math.pi / 2), DIAL)
	dial.position.z = 0.025
	local pupil = G.group()
	pupil.position:set(0, -0.015, 0.05)
	local knob = G.part(G.cylinder(0.07, 0.085, 0.09, 6):rotateX(math.pi / 2), PUPIL, { flat = true })
	knob.position.z = 0.04
	local pointer = G.part(G.box(0.024, 0.06, 0.03), 0xffffff)
	pointer.position:set(0, 0.04, 0.085)
	pupil:add(knob, pointer)
	eye:add(ring, dial, pupil)
	local brow = G.part(G.box(0.42, 0.09, 0.09), BROW, { flat = true })
	brow.position:set(-0.03, 0.6, HEAD.depth / 2 + 0.09)
	brow.rotation:set(0.25, 0, 0.12)
	head:add(brow)
	local mouthPieces = {}
	for _, i in { -1, 0, 1 } do
		table.insert(mouthPieces, G.box(0.05, 0.08, 0.03):translate(0.27 + i * 0.07, 0.36 - math.abs(i) * 0.012, HEAD.depth / 2))
	end
	local mouth = G.part(G.merge(table.unpack(mouthPieces)), GRILL)
	head:add(mouth)
	local ventPieces = {}
	for i = 0, 2 do
		table.insert(ventPieces, G.box(0.3, 0.035, 0.02):translate(0.12, 0.52 - i * 0.075, -HEAD.depth / 2))
	end
	local vents = G.part(G.merge(table.unpack(ventPieces)), GRILL)
	head:add(vents)

	-- Lever on the +X end.
	local track = G.part(G.box(0.03, 0.34, 0.07), SLOT)
	track.position:set(HEAD.width / 2, 0.42, 0.05)
	head:add(track)
	local LEVER_UP = 0.52
	local LEVER_DOWN = 0.3
	local lever = G.part(G.box(0.13, 0.1, 0.2), BAKELITE, { flat = true })
	lever.position:set(HEAD.width / 2 + 0.07, LEVER_UP, 0.05)
	lever.rotation.x = -0.15
	head:add(lever)

	-- Crooked antenna with the guard lamp on its tip. The lamp's color is the model's own.
	local antenna = G.group()
	antenna.position:set(-HEAD.width / 2 + 0.14, top - 0.02, -HEAD.depth / 2 + 0.12)
	antenna.rotation.z = 0.18
	head:add(antenna)
	local stalk = G.part(G.cylinder(0.02, 0.028, 0.26, 5), CHROME_DARK)
	stalk.position.y = 0.13
	local lamp = G.part(G.icosahedron(0.075), color, { neon = true })
	lamp.position.y = 0.3
	antenna:add(stalk, lamp)

	local function animate(state)
		local time, attackAge = state.time, state.attackAge
		local firing = attackAge < 0.2
		local kick = if firing then math.sin((attackAge / 0.2) * math.pi) else 0

		-- Standing guard: a slow wobble on the spring, breathing up and down a little.
		local squash = 1 + math.sin(time * 2.2) * 0.02 - kick * 0.16
		spring.scale.y = squash
		head.position.y = SPRING_HEIGHT * squash
		neck.rotation:set(math.sin(time * 1.3 + 1) * 0.035 - kick * 0.2, 0, math.sin(time * 1.7) * 0.05)
		antenna.rotation.z = 0.18 + math.sin(time * 1.7 - 0.8) * 0.12 + kick * 0.3
		pupil.rotation.z = math.sin(time * 0.8) * 0.9 + kick * 2

		-- The lamp blinks slowly, and flashes when it fires.
		local blink = math.max(0, math.sin(time * 2.6)) ^ 2
		lamp:setColor(toHex(lerpColor(dim, light, math.max(blink, kick))))
		lamp.scale:setScalar(1 + math.max(blink, kick) * 0.25)

		-- Fire: the lever drops, the toast jumps out and is gone; another one rises in its place.
		lever.position.y = LEVER_UP
			- (if firing then math.min(1, attackAge / 0.03) * (1 - math.max(0, (attackAge - 0.12) / 0.08)) else 0) * (LEVER_UP - LEVER_DOWN)
		local launched = attackAge < 0.13
		slice.visible = launched or attackAge >= 0.2
		local lift = math.sin(time * 2.2 + 1) * 0.008
		if launched then
			local u = attackAge / 0.13
			lift = (1 - (1 - u) * (1 - u)) * 0.75
		elseif attackAge >= 0.2 and attackAge < 0.6 then
			lift -= (1 - (attackAge - 0.2) / 0.4) * 0.22
		end
		slice.position.y = sliceRest + lift
		slice.rotation.z = -0.06 + (if launched then (attackAge / 0.13) * 0.35 else 0)
	end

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
	__call = function(_, G, P, team)
		return create(G, P, team)
	end,
})
