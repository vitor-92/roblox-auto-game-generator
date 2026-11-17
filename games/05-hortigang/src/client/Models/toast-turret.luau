--!nocheck
-- Torradeira de Guarda, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/toast-turret.ts).
--
-- The turret the Robô Torradeira plants: a small white one-slot toaster with one big angry eye,
-- wobbling on a blocky spring over a square base. The base, the lid, the band around its foot and
-- the lamp on its antenna are in the team's color, so anyone can tell whose it is from above.
-- Standing guard, the lamp blinks slowly; when it fires, a toast jumps out of the slot.
--
-- Callable table: `require(script)(G, P, team)` builds the model; `.TOAST_TURRET_DEBRIS` is the
-- debris palette.

local M = {}

local PALETTE = {
	carrot500 = 0xff8a1f,
	outline = 0x1a1a1a,
	teamBlue = 0x3d8bff,
	tomato500 = 0xff4d4d,
}

local CHROME = 0xeef0f2 -- the white shell, as on the Robô Torradeira
local CHROME_DARK = 0x9aa5b1
local BOLT = 0x4f5964
local SLOT = 0x20262a
local HEAT = PALETTE.carrot500
local TOAST = 0xd9a05b
local SPRING = 0x8f9aa6
local SPRING_DARK = 0x5f6b78
local BAKELITE = 0x3e3a38
local LEVER = 0xe53935
local WHITE = 0xffffff
local BLACK = PALETTE.outline

M.TOAST_TURRET_DEBRIS = { CHROME, TOAST, BAKELITE }

local BASE_TOP = 0.18
local SPRING_HEIGHT = 0.62
local HEAD = { width = 0.9, height = 0.62, depth = 0.6 }
local SLICE = { width = 0.44, height = 0.48, thick = 0.11 }
local TOAST_TIP = 0.14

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

	local function box(w, h, d, c, x, y, z)
		local m = G.part(G.box(w, h, d), c, { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	-- Square base bolted to the ground, in the team's color, with a dark hub for the spring.
	root:add(box(1.0, BASE_TOP, 1.0, color, 0, BASE_TOP / 2))
	root:add(box(0.5, 0.08, 0.5, BAKELITE, 0, BASE_TOP + 0.04))
	local boltPieces = {}
	for _, xz in { { -0.38, -0.38 }, { 0.38, -0.38 }, { -0.38, 0.38 }, { 0.38, 0.38 } } do
		table.insert(boltPieces, G.box(0.09, 0.05, 0.09):translate(xz[1], BASE_TOP + 0.02, xz[2]))
	end
	root:add(G.part(G.merge(table.unpack(boltPieces)), BOLT))

	-- Everything above the base wobbles on the spring: a stack of square coils.
	local neck = G.group()
	neck.position.y = BASE_TOP
	root:add(neck)
	local spring = G.group()
	neck:add(spring)
	local COILS = 5
	for i = 0, COILS - 1 do
		local y = (i + 0.5) / COILS * SPRING_HEIGHT
		local big = i % 2 == 0
		spring:add(box(if big then 0.36 else 0.24, SPRING_HEIGHT / COILS * 1.02, if big then 0.36 else 0.24, if big then SPRING else SPRING_DARK, 0, y))
	end

	local head = G.group()
	head.position.y = SPRING_HEIGHT
	neck:add(head)
	head:add(box(HEAD.width - 0.12, 0.08, HEAD.depth - 0.12, BAKELITE, 0, 0.04))
	head:add(box(HEAD.width, HEAD.height, HEAD.depth, CHROME, 0, 0.06 + HEAD.height / 2))
	local top = 0.06 + HEAD.height
	-- Team color: a band around the foot of the shell, and the lid around the slot.
	head:add(box(HEAD.width + 0.03, 0.12, HEAD.depth + 0.03, color, 0, 0.16))
	head:add(box(HEAD.width - 0.16, 0.04, HEAD.depth - 0.16, color, 0, top + 0.02))
	head:add(box(SLICE.width + 0.12, 0.03, 0.18, SLOT, 0, top + 0.03))
	local glow = G.part(G.box(SLICE.width + 0.06, 0.036, 0.12), HEAT, { neon = true })
	glow.position.y = top + 0.031
	head:add(glow)
	local sliceRest = top + TOAST_TIP - SLICE.height / 2
	local slice = toaster.toastSlice(G, SLICE.width, SLICE.height, SLICE.thick)
	slice.position.y = sliceRest
	slice.rotation.z = -0.06
	head:add(slice)

	-- One big eye under a heavy angry brow, and a little grin.
	local front = HEAD.depth / 2
	local eye = box(0.3, 0.26, 0.05, WHITE, -0.08, 0.4, front + 0.025)
	local pupil = box(0.15, 0.17, 0.03, BLACK, 0.03, -0.02, 0.025)
	pupil:add(box(0.04, 0.04, 0.02, WHITE, 0.03, 0.04, 0.02))
	eye:add(pupil)
	head:add(eye)
	local brow = box(0.42, 0.1, 0.07, BLACK, -0.06, 0.58, front + 0.05)
	brow.rotation.z = 0.18
	head:add(brow)
	local mouth = box(0.18, 0.08, 0.04, BLACK, 0.25, 0.3, front + 0.02)
	mouth.rotation.z = 0.15
	mouth:add(box(0.14, 0.03, 0.02, WHITE, 0, 0.02, 0.02))
	head:add(mouth)

	-- Lever on the +X end.
	head:add(box(0.03, 0.36, 0.08, SLOT, HEAD.width / 2 + 0.01, 0.42, 0.06))
	local LEVER_UP = 0.54
	local LEVER_DOWN = 0.3
	local lever = box(0.14, 0.1, 0.2, LEVER, HEAD.width / 2 + 0.08, LEVER_UP, 0.06)
	head:add(lever)

	-- Crooked antenna with the guard lamp on its tip. The lamp's color is the model's own.
	local antenna = G.group()
	antenna.position:set(-HEAD.width / 2 + 0.14, top - 0.02, -HEAD.depth / 2 + 0.12)
	antenna.rotation.z = 0.18
	head:add(antenna)
	antenna:add(box(0.05, 0.26, 0.05, CHROME_DARK, 0, 0.13))
	local lamp = G.part(G.box(0.13, 0.13, 0.13), color, { neon = true })
	lamp.position.y = 0.3
	antenna:add(lamp)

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
		-- The eye looks around, and squints when it fires.
		pupil.position.x = 0.03 + math.sin(time * 0.8) * 0.05
		eye.scale.y = 1 - kick * 0.4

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
