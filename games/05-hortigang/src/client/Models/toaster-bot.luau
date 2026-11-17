--!nocheck
-- Port of packages/client/src/models/toaster-bot.ts
--
-- Robô Torradeira: an old chrome toaster, proud and grumpy, that got up and walks. A wide, low box
-- on two short spring legs, thin wire arms in oven mitts, the power cord dragging behind like a
-- tail. The face is on the front: two knobs for eyes (one bigger), heavy brows and the vent grill
-- for a frown. The two slots on the lid are the cannon: when he fires, the lever on his side slams
-- down and both toasts jump out.
--
-- Named parts (skins hang on them): body, torso, shell, base, lid, slots, glow, toasts, toast-front,
-- toast-back, lever, face, eye-left, eye-right, brow-left, brow-right, mouth, shine, patch, vents,
-- arm-left, arm-right, hand-left, hand-right, leg-left, leg-right, cord, cord-tip, plug, sparkles.
--
-- The module is a callable table: `require(script)(G, P)` builds the model; the fields are the
-- exports of the TS file (colors, dimensions, coilGeometry, toastSlice) for the skins and the
-- toast turret. Approximations: RoundedBoxGeometry -> box; the bread's domed top is a round
-- cylinder (the TS one is squashed by ~5%); the four-pointed glints are two thin crossed boxes.

local M = {}

local PALETTE = {
	carrot500 = 0xff8a1f,
	superGold = 0xffb300,
	robotSteel = 0xb0bec5,
	outline = 0x1a1a1a,
	cream = 0xfff3d6,
}

-- Each logical part has its own hex, so a skin can repaint one without touching the others.
local CHROME = PALETTE.robotSteel
local CHROME_LIGHT = 0xe3e9ec
local SHINE = 0xeef3f5
local CHROME_DARK = 0x78909c
local PATCH = 0x9fb0b8
local BOLT = 0x607d8b
local BASE = 0x3e2723
local SLOT = 0x20262a
local HEAT = PALETTE.carrot500
local TOAST = 0xd9a05b
local CRUMB = 0xf3d98b
local EYE_RING = 0x4e342e
local DIAL = PALETTE.cream
local PUPIL = PALETTE.outline
local POINTER = 0xffffff
local BROW = 0x33251f
local GRILL = 0x263238
local LEVER = 0x5d4037
local LEVER_ARM = 0x8a9aa3
local WIRE = 0x546e7a
local MITT = PALETTE.superGold
local MITT_THUMB = 0xf2a400
local CUFF = 0xf7ecd0
local SPRING = 0x90a4ae
local FOOT = 0x455a64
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
	eyeRing = EYE_RING,
	dial = DIAL,
	pupil = PUPIL,
	pointer = POINTER,
	brow = BROW,
	grill = GRILL,
	lever = LEVER,
	leverArm = LEVER_ARM,
	wire = WIRE,
	mitt = MITT,
	mittThumb = MITT_THUMB,
	cuff = CUFF,
	spring = SPRING,
	foot = FOOT,
	cord = CORD,
	plug = PLUG,
	prong = PRONG,
	sparkle = SPARKLE,
}

-- The toaster box, in the 'torso' group (its origin is the middle of the box's underside): the
-- chrome shell goes from `bottom` to `top`, `width` along X and `depth` along Z, with corners
-- rounded by `radius`. The face is on the front (+Z), the lever on the +X end. Skins dress it.
M.TOASTER_BODY = { width = 1.26, depth = 0.8, bottom = 0.07, top = 0.91, radius = 0.15 }
-- The two slots on the lid: each `length` along X and `width` along Z, centered at z = ±`z`.
M.TOASTER_SLOT = { length = 0.64, width = 0.17, z = 0.15 }
-- A slice of toast in its slot (its origin is its middle).
M.TOASTER_TOAST = { width = 0.5, height = 0.56, thick = 0.115 }

local W, D, B0, TOP = M.TOASTER_BODY.width, M.TOASTER_BODY.depth, M.TOASTER_BODY.bottom, M.TOASTER_BODY.top
local TOASTER_SLOT = M.TOASTER_SLOT
local HIP = 0.46
-- The whole robot is built at toaster size and scaled up to stand beside the rest of the cast.
local SCALE = 1.1
local TOAST_SIZE = M.TOASTER_TOAST
-- How much of a slice shows out of its slot at rest: just the tip, so hats have room.
local TOAST_TIP = 0.09
local LEVER_UP = 0.67
local LEVER_DOWN = 0.26

local function jsRound(x)
	return math.floor(x + 0.5)
end

-- THREE.CatmullRomCurve3 (open, 'centripetal', the default) over a list of G.v3 points, with
-- getPoint(t), getPointAt(u) (arc-length parametrized, 200 divisions like Three) and getTangentAt(u).
function M.catmullRom(G, points)
	local l = #points
	local curve = {}

	function curve.getPoint(t)
		local p = (l - 1) * t
		local intPoint = math.floor(p) -- 0-based segment index, as in Three
		local weight = p - intPoint
		if weight == 0 and intPoint == l - 1 then
			intPoint = l - 2
			weight = 1
		end
		local p0, p3
		if intPoint > 0 then
			p0 = points[intPoint] -- points[intPoint - 1] in 0-based terms
		else
			p0 = G.v3():subVectors(points[1], points[2]):add(points[1])
		end
		local p1 = points[intPoint + 1]
		local p2 = points[intPoint + 2]
		if intPoint + 2 < l then
			p3 = points[intPoint + 3]
		else
			p3 = G.v3():subVectors(points[l], points[l - 1]):add(points[l])
		end
		local function d2(a, b)
			local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
			return dx * dx + dy * dy + dz * dz
		end
		local dt0 = d2(p0, p1) ^ 0.25
		local dt1 = d2(p1, p2) ^ 0.25
		local dt2 = d2(p2, p3) ^ 0.25
		if dt1 < 1e-4 then
			dt1 = 1
		end
		if dt0 < 1e-4 then
			dt0 = dt1
		end
		if dt2 < 1e-4 then
			dt2 = dt1
		end
		local w = weight
		local function calc(x0, x1, x2, x3)
			local t1 = (x1 - x0) / dt0 - (x2 - x0) / (dt0 + dt1) + (x2 - x1) / dt1
			local t2 = (x2 - x1) / dt1 - (x3 - x1) / (dt1 + dt2) + (x3 - x2) / dt2
			t1 *= dt1
			t2 *= dt1
			local c2 = -3 * x1 + 3 * x2 - 2 * t1 - t2
			local c3 = 2 * x1 - 2 * x2 + t1 + t2
			return x1 + t1 * w + c2 * w * w + c3 * w * w * w
		end
		return G.v3(calc(p0.x, p1.x, p2.x, p3.x), calc(p0.y, p1.y, p2.y, p3.y), calc(p0.z, p1.z, p2.z, p3.z))
	end

	local DIVISIONS = 200
	local lengths = { 0 }
	do
		local last = curve.getPoint(0)
		local sum = 0
		for p = 1, DIVISIONS do
			local current = curve.getPoint(p / DIVISIONS)
			sum += G.v3():subVectors(current, last):length()
			lengths[p + 1] = sum
			last = current
		end
	end

	local function uToT(u)
		local target = u * lengths[DIVISIONS + 1]
		-- Largest i (0-based) with lengths[i] <= target.
		local i = 0
		for k = DIVISIONS, 0, -1 do
			if lengths[k + 1] <= target then
				i = k
				break
			end
		end
		if lengths[i + 1] == target or i >= DIVISIONS then
			return i / DIVISIONS
		end
		local before = lengths[i + 1]
		local after = lengths[i + 2]
		return (i + (target - before) / (after - before)) / DIVISIONS
	end

	function curve.getPointAt(u)
		return curve.getPoint(uToT(u))
	end

	function curve.getTangentAt(u)
		local t = uToT(u)
		local t1, t2 = t - 0.0001, t + 0.0001
		if t1 < 0 then
			t1 = 0
		end
		if t2 > 1 then
			t2 = 1
		end
		return G.v3():subVectors(curve.getPoint(t2), curve.getPoint(t1)):normalize()
	end

	-- Like curve.getSpacedPoints(divisions).
	function curve.getSpacedPoints(divisions)
		local out = {}
		for i = 0, divisions do
			out[i + 1] = curve.getPointAt(i / divisions)
		end
		return out
	end

	return curve
end

-- TubeGeometry(curve, segments, radius): one cylinder per step of the curve (arc-length spaced).
function M.tubeAlong(G, curve, segments, radius)
	return G.tube(curve.getSpacedPoints(segments), radius)
end

-- A coil spring standing on y = 0, `height` tall (TubeGeometry along a helix).
function M.coilGeometry(G, radius, height, turns, wire)
	local segments = jsRound(turns * 9)
	local points = {}
	for i = 0, segments do
		local t = i / segments
		local angle = t * turns * math.pi * 2
		points[i + 1] = G.v3(math.cos(angle) * radius, t * height, math.sin(angle) * radius)
	end
	return G.tube(points, wire)
end

-- The outline of a slice of bread (square with a domed top), centered on its origin, facing ±Z.
local function breadGeometry(G, width, height, thick)
	local dome = height * 0.36
	local loaf = G.box(width * 0.9, height - dome, thick):translate(0, -dome / 2, 0)
	-- TS: an octagonal cylinder squashed by (dome * 2) / width + 0.2 in Y (~1 for every slice used).
	local top = G.cylinder(width / 2, width / 2, thick, 8):rotateX(math.pi / 2):translate(0, height / 2 - dome - 0.02, 0)
	return G.merge(loaf, top)
end

-- A slice of toast standing up, centered on its origin: brown crust around, lighter crumb on both
-- faces. The same colors as the toasts that fly.
function M.toastSlice(G, width, height, thick)
	local g = G.group()
	local crust = G.part(breadGeometry(G, width, height, thick), TOAST, { flat = true })
	local crumb = G.part(breadGeometry(G, width * 0.78, height * 0.8, thick * 1.12), CRUMB, { flat = true })
	g:add(crust, crumb)
	return g
end

local function create(G, P)
	-- A knob for an eye: dark ring, cream dial and a knob in the middle (the pupil) with a pointer.
	local function knobEye(radius)
		local g = G.group()
		local ring = G.part(G.cylinder(radius, radius * 1.06, 0.08, 10):rotateX(math.pi / 2), EYE_RING, { flat = true })
		local dial = G.part(G.cylinder(radius * 0.8, radius * 0.8, 0.05, 10):rotateX(math.pi / 2), DIAL)
		dial.position.z = 0.025
		local pupil = G.group()
		pupil.position.z = 0.05
		local knob = G.part(G.cylinder(radius * 0.4, radius * 0.48, 0.09, 6):rotateX(math.pi / 2), PUPIL, { flat = true })
		knob.position.z = 0.04
		local pointer = G.part(G.box(radius * 0.13, radius * 0.36, 0.03), POINTER)
		pointer.position:set(0, radius * 0.22, 0.085)
		pupil:add(knob, pointer)
		g:add(ring, dial, pupil)
		return g, pupil
	end

	-- A four-pointed glint, the cartoon shine of polished chrome. Faces +Z. (TS: two flattened octahedra.)
	local function sparkle(size)
		local geometry = G.merge(G.box(size * 1.7, size * 0.2, size * 0.12), G.box(size * 0.2, size * 1.7, size * 0.12))
		return G.part(geometry, SPARKLE, { neon = true })
	end

	-- Thin wire arm with an elbow, ending in a big oven mitt. The hand group is where things are held.
	local function arm(side)
		local group = G.group()
		local elbow = G.v3(side * 0.22, -0.12, 0.08)
		local wrist = G.v3(side * 0.17, -0.02, 0.4)
		group:add(P.limb(G.v3(0, 0, 0), elbow, 0.035, WIRE))
		group:add(P.limb(elbow, wrist, 0.035, WIRE))
		local joint = G.part(G.sphere(0.055), WIRE, { flat = true })
		joint.position:copy(elbow)
		group:add(joint)
		local hand = G.group()
		hand.position:copy(wrist)
		hand.rotation:set(-0.35, side * -0.25, 0)
		local cuff = G.part(G.cylinder(0.115, 0.13, 0.1, 7):rotateX(math.pi / 2), CUFF, { flat = true })
		cuff.position.z = 0.03
		local mitt = G.part(G.dodecahedron(0.19), MITT, { flat = true })
		mitt.scale:set(0.9, 0.78, 1.2)
		mitt.position.z = 0.25
		local thumb = G.part(G.dodecahedron(0.085), MITT_THUMB, { flat = true })
		thumb.scale:set(0.9, 0.9, 1.3)
		thumb.position:set(-side * 0.17, 0.02, 0.16)
		thumb.rotation.y = -side * 0.5
		hand:add(cuff, mitt, thumb)
		group:add(hand)
		return group, hand
	end

	local root = G.group("toaster-bot")

	local body = G.group("body")
	body.scale:setScalar(SCALE)
	root:add(body)

	-- Short spring legs on round metal feet.
	local springLength = HIP - 0.13
	local legs = {}
	for _, side in { -1, 1 } do
		local l = G.group(if side < 0 then "leg-left" else "leg-right")
		l.position:set(side * 0.31, HIP, 0)
		local spring = G.part(M.coilGeometry(G, 0.085, springLength + 0.06, 3.5, 0.026), SPRING)
		spring.position.y = -springLength
		local foot = G.part(G.cylinder(0.11, 0.17, 0.13, 8), FOOT, { flat = true })
		foot.scale.z = 1.3
		foot.position:set(0, -HIP + 0.065, 0.04)
		l:add(spring, foot)
		body:add(l)
		table.insert(legs, l)
	end

	-- The toaster box. It leans a little to one side, nose up (proud, and broken on purpose).
	local TILT = 0.035
	local NOSE_UP = -0.04
	local torso = G.group("torso")
	torso.position.y = HIP
	body:add(torso)

	local base = G.part(G.box(W - 0.1, 0.12, D - 0.1), BASE, { flat = true, name = "base" })
	base.position.y = 0.06
	torso:add(base)
	local shell = G.part(G.box(W, TOP - B0, D), CHROME, { flat = true, name = "shell" })
	shell.position.y = (B0 + TOP) / 2
	torso:add(shell)
	-- A dark band around the foot of the shell.
	local skirt = G.part(G.box(W - 0.03, 0.09, D - 0.03), CHROME_DARK, { flat = true, name = "skirt" })
	skirt.position.y = B0 + 0.055
	torso:add(skirt)

	-- The lid: a brighter plate around the two slots, glowing inside.
	local lid = G.part(G.box(W - 0.36, 0.03, D - 0.3), CHROME_LIGHT, { flat = true, name = "lid" })
	lid.position.y = TOP + 0.008
	torso:add(lid)
	local function slotBox(z)
		return G.box(TOASTER_SLOT.length, 0.02, TOASTER_SLOT.width):translate(0, TOP + 0.02, z)
	end
	local slots = G.part(G.merge(slotBox(TOASTER_SLOT.z), slotBox(-TOASTER_SLOT.z)), SLOT, { name = "slots" })
	torso:add(slots)
	-- The heating wires, seen as a glowing line along each side of each slot.
	local glowPieces = {}
	for _, slot in { -1, 1 } do
		for _, edge in { -1, 1 } do
			table.insert(
				glowPieces,
				G.box(TOASTER_SLOT.length - 0.04, 0.012, 0.028):translate(0, TOP + 0.031, slot * TOASTER_SLOT.z + edge * (TOASTER_SLOT.width / 2 - 0.018))
			)
		end
	end
	local glow = G.part(G.merge(table.unpack(glowPieces)), HEAT, { neon = true, name = "glow" })
	torso:add(glow)

	-- Two slices of toast, only the tips out of the slots; a little crooked, one higher than the other.
	local toasts = G.group("toasts")
	torso:add(toasts)
	local toastRest = TOP + TOAST_TIP - TOAST_SIZE.height / 2
	local slices = {}
	for _, def in {
		{ "toast-front", TOASTER_SLOT.z, 0.03, 0.05, 0 },
		{ "toast-back", -TOASTER_SLOT.z, -0.04, -0.06, 0.02 },
	} do
		local name, z, x, tilt, lift = def[1], def[2], def[3], def[4], def[5]
		local slice = M.toastSlice(G, TOAST_SIZE.width, TOAST_SIZE.height, TOAST_SIZE.thick)
		slice.name = name
		slice.position:set(x, toastRest + lift, z)
		slice.rotation.z = tilt
		toasts:add(slice)
		table.insert(slices, { slice = slice, x = x, z = z, tilt = tilt, rest = toastRest + lift })
	end

	-- The lever on the +X end: a dark track, and the handle that slams down and springs back.
	local track = G.part(G.box(0.03, 0.56, 0.08), SLOT)
	track.position:set(W / 2, 0.47, 0.14)
	torso:add(track)
	local lever = G.group("lever")
	lever.position:set(W / 2, LEVER_UP, 0.14)
	lever.rotation.x = 0.18 -- Crooked handle.
	local leverArm = G.part(G.box(0.12, 0.07, 0.09), LEVER_ARM, { flat = true })
	leverArm.position.x = 0.04
	local leverKnob = G.part(G.box(0.11, 0.13, 0.28), LEVER, { flat = true })
	leverKnob.position.x = 0.125
	lever:add(leverArm, leverKnob)
	torso:add(lever)

	-- Face on the front: knob eyes (one bigger), heavy brows, the vent grill for a frown.
	local face = G.group("face")
	face.position.z = D / 2
	torso:add(face)
	local eyes = {}
	for _, def in {
		{ "eye-left", -0.27, 0.56, 0.2, 0.03, -0.02 },
		{ "eye-right", 0.31, 0.6, 0.135, -0.02, -0.015 },
	} do
		local e, pupil = knobEye(def[4])
		e.name = def[1]
		e.position:set(def[2], def[3], 0.03)
		pupil.position.x = def[5]
		pupil.position.y = def[6]
		face:add(e)
		table.insert(eyes, pupil)
	end
	local brows = {}
	for _, def in {
		{ "brow-left", -0.27, 0.77, 0.42, -0.24 },
		{ "brow-right", 0.31, 0.755, 0.3, 0.3 },
	} do
		local b = G.part(G.box(def[4], 0.1, 0.1), BROW, { flat = true, name = def[1] })
		b.position:set(def[2], def[3], 0.09)
		b.rotation:set(0.25, 0, def[5])
		face:add(b)
		table.insert(brows, { mesh = b, y = def[3] })
	end
	local mouthPieces = {}
	for i = -3, 3 do
		table.insert(mouthPieces, G.box(0.06, 0.15 - math.abs(i) * 0.012, 0.04):rotateZ(-i * 0.13):translate(i * 0.088, -0.011 * i * i, 0))
	end
	local mouth = G.part(G.merge(table.unpack(mouthPieces)), GRILL, { name = "mouth" })
	mouth.position:set(0.03, 0.29, 0.005)
	mouth.rotation.z = -0.05
	face:add(mouth)

	-- Bolts at the corners of the face (one is missing), and a riveted patch on the back.
	local function boltAt(x, y, z, facing)
		return G.cylinder(0.035, 0.035, 0.03, 6):rotateX(math.pi / 2):rotateY(facing):translate(x, y, z)
	end
	local patch = G.part(G.box(0.4, 0.3, 0.025), PATCH, { flat = true, name = "patch" })
	patch.position:set(0.3, 0.42, -D / 2 - 0.006)
	patch.rotation.z = 0.2
	torso:add(patch)
	local function patchCorner(x, y)
		-- Vector3(x, y, 0).applyEuler(patch.rotation (0, 0, 0.2)).add(patch.position)
		local a = patch.rotation.z
		return G.v3(x * math.cos(a) - y * math.sin(a) + patch.position.x, x * math.sin(a) + y * math.cos(a) + patch.position.y, patch.position.z)
	end
	local boltPieces = {
		boltAt(0.51, 0.74, D / 2, 0),
		boltAt(0.51, 0.25, D / 2, 0),
		boltAt(-0.51, 0.25, D / 2, 0),
	}
	for _, xy in { { -0.15, 0.1 }, { 0.15, 0.1 }, { -0.15, -0.1 }, { 0.15, -0.1 } } do
		local at = patchCorner(xy[1], xy[2])
		table.insert(boltPieces, boltAt(at.x, at.y, at.z - 0.012, 0))
	end
	table.insert(boltPieces, boltAt(-W / 2, 0.24, 0.24, math.pi / 2))
	table.insert(boltPieces, boltAt(-W / 2, 0.24, -0.24, math.pi / 2))
	local bolts = G.part(G.merge(table.unpack(boltPieces)), BOLT, { name = "bolts" })
	torso:add(bolts)
	-- Vent slits on the back.
	local ventPieces = {}
	for i = 0, 2 do
		table.insert(ventPieces, G.box(0.34, 0.04, 0.02):translate(-0.3, 0.69 - i * 0.09, -D / 2))
	end
	local vents = G.part(G.merge(table.unpack(ventPieces)), GRILL, { name = "vents" })
	torso:add(vents)

	-- The shine of polished chrome: slanted streaks on the front and the back, and glints that twinkle.
	local function streak(x, y, z, length, width)
		return G.box(width or 0.07, length, 0.012):rotateZ(-0.5):translate(x, y, z)
	end
	local shine = G.part(
		G.merge(streak(0.5, 0.48, D / 2, 0.24), streak(0.42, 0.39, D / 2, 0.13, 0.04), streak(-0.05, 0.56, -D / 2, 0.42), streak(-0.17, 0.5, -D / 2, 0.24, 0.04)),
		SHINE,
		{ name = "shine" }
	)
	torso:add(shine)
	local sparkles = G.group("sparkles")
	torso:add(sparkles)
	local glints = {}
	for _, def in {
		{ 0.52, TOP - 0.04, D / 2 - 0.05, 0.17, -0.75 },
		{ -0.53, TOP + 0.03, -D / 2 + 0.1, 0.11, -0.9 },
	} do
		local glint = sparkle(def[4])
		glint.position:set(def[1], def[2], def[3])
		glint.rotation.x = def[5] -- Leaning back, to face the game camera.
		sparkles:add(glint)
		table.insert(glints, glint)
	end

	-- Wire arms in oven mitts, fists up in front of him. The lever side's arm comes out behind the track.
	local arms = {}
	for _, side in { -1, 1 } do
		local group, hand = arm(side)
		group.name = if side < 0 then "arm-left" else "arm-right"
		hand.name = if side < 0 then "hand-left" else "hand-right"
		group.position:set(side * (W / 2 - 0.03), 0.3, -0.12)
		torso:add(group)
		table.insert(arms, group)
	end

	-- The power cord, dragging behind like a tail: it droops from the back to the ground, and the
	-- last stretch, with the plug, trails after it.
	local cord = G.group("cord")
	cord.position:set(0.12, HIP + 0.17, -D / 2 + 0.02)
	body:add(cord)
	local socket = G.part(G.cylinder(0.075, 0.085, 0.06, 7):rotateX(math.pi / 2), BASE, { flat = true })
	cord:add(socket)
	local drop = cord.position.y - 0.05
	local cordEnd = G.v3(0.03, -drop, -0.44)
	local droop = M.catmullRom(G, {
		G.v3(0, 0, 0),
		G.v3(0, -0.05, -0.14),
		G.v3(-0.03, -drop * 0.7, -0.26),
		cordEnd,
	})
	cord:add(G.part(M.tubeAlong(G, droop, 10, 0.034), CORD))
	local cordTip = G.group("cord-tip")
	cordTip.position:copy(cordEnd)
	cord:add(cordTip)
	local trail = M.catmullRom(G, {
		G.v3(0, 0, 0),
		G.v3(-0.07, 0, -0.14),
		G.v3(0.03, 0, -0.3),
	})
	cordTip:add(G.part(M.tubeAlong(G, trail, 6, 0.034), CORD))
	local plug = G.group("plug")
	plug.position:set(0.03, 0.02, -0.3)
	plug.rotation.y = -0.35
	local plugBody = G.part(G.box(0.17, 0.11, 0.18), PLUG, { flat = true })
	plugBody.position.z = -0.07
	local prongs = G.part(
		G.merge(
			G.box(0.03, 0.05, 0.13):translate(-0.045, 0, -0.21),
			G.box(0.03, 0.05, 0.13):rotateY(0.45):translate(0.06, 0, -0.2) -- One prong is bent.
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

		-- Waddle: the box rocks from side to side over the bouncing springs.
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
			l.scale.y = 1 - math.max(0, swing) * 0.14 + (jolt - 1) * 0.4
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

		-- The knobs turn slowly, each at its own pace; the brows come down when he fires.
		eyes[1].rotation.z = math.sin(time * 0.9) * 0.5 + kick * 1.2
		eyes[2].rotation.z = math.sin(time * 1.4 + 1) * 0.8 - kick * 1.6
		for idx, b in brows do
			local i = idx - 1
			b.mesh.position.y = b.y - kick * 0.035 + (if moving then 0 else math.sin(time * 1.1 + i) * 0.004)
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
