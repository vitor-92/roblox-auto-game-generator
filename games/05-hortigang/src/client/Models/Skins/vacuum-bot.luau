--!nocheck
-- Port of packages/client/src/models/skins/vacuum-bot.ts
--
-- Skins of the Robô Aspirador. Colors and part names come from Models/vacuum-bot.luau.
-- 'torso' holds the drum (VACUUM_DRUM: its wall goes from 0.3 to 1.2; `vacuumDrumSurface`), the two
-- warning hoops around it (VACUUM_HOOPS) and the lid (`vacuumLidSurface` for its sloping band); the
-- motor cap on top, from 1.55 up, is where hats sit, so skins leave it alone. The hose leaves the
-- right of the back and arcs over the right shoulder to the nozzle in front. 'bag' is the cloth
-- sack behind (`vacuumBagSurface`): it puffs up when he gulps, and 'bag-tail' on it wags (its +Y
-- points out of the sack, up and back; +Z up and forward).
--
-- Approximations: the slanted hazard stripes are stepped panels; the glass dome of the ghost trap
-- is a whole stretched glass sphere (its lower half sinks into the sack); the ghost's sheet is a
-- stack of cylinders.

local Models = script.Parent.Parent
local vac = require(Models["vacuum-bot"])
local toaster = require(Models["toaster-bot"])
local C = vac.VACUUM_COLORS
local VACUUM_HOOPS = vac.VACUUM_HOOPS

local TURN = math.pi * 2

local WHITE = 0xfdfdfd
local CREAM = 0xfff3d6 -- PALETTE.cream

-- Carona do Gato.
local FUR = 0xff8a1f -- PALETTE.carrot500
local FUR_DARK = 0xd96a0a
local CAT_EYE = 0xc5e86c
local CAT_NOSE = 0xf48fb1

-- Caça-Assombração.
local SOOT = 0x2a2d31
local HAZARD = 0xffd600
local HAZARD_BLACK = 0x1a1a1a -- PALETTE.outline
local ECTO = 0x7dff8f
local ECTO_DEEP = 0x35d45a

local function vec(v)
	return Vector3.new(v.x, v.y, v.z)
end

-- A paw print: a pad and three toes ahead of it. Flat on a surface that faces `normal`, walking toward `ahead`.
local function pawPrint(G, at, normal, ahead)
	local function disc(radius, x, y)
		return G.cylinder(radius, radius, 0.02, 7):rotateX(math.pi / 2):translate(x, y, 0)
	end
	-- TS scales the pad by (1.15, 0.9, 1) after placing it: a round pad of the mean radius here.
	local geo = G.merge(disc(0.058 * 1.025, 0, -0.03 * 0.9), disc(0.027, -0.062, 0.05), disc(0.029, 0, 0.078), disc(0.027, 0.062, 0.05))
	local forward = ahead:clone():addScaledVector(normal, -(ahead.x * normal.x + ahead.y * normal.y + ahead.z * normal.z)):normalize()
	local f, n = vec(forward), vec(normal)
	local side = f:Cross(n)
	return vac.applyCFrame(geo, CFrame.fromMatrix(vec(at), side, f, n))
end

-- The kitten, in the 'bag' group: flat on its belly on top of the sack, claws in, looking ahead over the lid.
local function kitten(G, P)
	local UP = G.v3(0, 1, 0)
	local cat = G.group("cat")

	local seat = vac.vacuumBagSurface(G, math.pi, 1.02, 0.1)
	-- The trunk and the haunches at its sides are one piece.
	local trunk = G.part(
		G.merge(
			G.icosahedron(1):scale(0.21, 0.17, 0.29),
			G.icosahedron(0.11):translate(-0.19, -0.05, -0.15),
			G.icosahedron(0.11):translate(0.19, -0.05, -0.15)
		),
		FUR,
		{ flat = true }
	)
	trunk.position:copy(seat.at)
	trunk:setRotationFromUnitVectors(UP, seat.normal)
	-- Tabby stripes across the back.
	local stripeGeos = {}
	for _, z in { -0.13, -0.01, 0.11 } do
		table.insert(stripeGeos, G.box(0.25, 0.04, 0.05):translate(0, 0.148 - math.abs(z) * 0.12, z))
	end
	trunk:add(G.part(G.merge(table.unpack(stripeGeos)), FUR_DARK))
	cat:add(trunk)

	-- Head, low between the shoulders: big scared eyes, ears flat out.
	local head = G.group()
	head.position:copy(vac.vacuumBagSurface(G, math.pi, 1.42, 0.16).at):add(G.v3(0, 0, 0.1))
	head.rotation:set(0.12, 0, -0.1)
	head:add(G.part(
		G.merge(
			G.icosahedron(0.19):scale(1.12, 0.92, 0.95),
			G.cone(0.075, 0.14, 4):rotateZ(0.5):translate(-0.14, 0.17, -0.01),
			G.cone(0.075, 0.14, 4):rotateZ(-0.5):translate(0.14, 0.17, -0.01)
		),
		FUR,
		{ flat = true }
	))
	for _, side in { -1, 1 } do
		local e = P.eye(0.065, { iris = CAT_EYE, pupilScale = 0.62 })
		e.position:set(side * 0.085, 0.03, 0.15)
		e.rotation.y = side * 0.25
		head:add(e)
	end
	local muzzle = G.part(G.sphere(0.075):scale(1.25, 0.75, 0.8), CREAM, { flat = true })
	muzzle.position:set(0, -0.065, 0.15)
	local nose = G.part(G.sphere(0.024), CAT_NOSE)
	nose.position:set(0, -0.035, 0.215)
	head:add(muzzle, nose)
	cat:add(head)

	-- Front legs stretched ahead, paws dug into the sack.
	for _, side in { -1, 1 } do
		local shoulder = seat.at:clone():add(G.v3(side * 0.15, 0.05, 0.17))
		local grip = vac.vacuumBagSurface(G, math.pi - side * 2.2, 1.12, 0.035).at
		cat:add(P.limb(shoulder, grip, 0.05, FUR))
		local paw = G.part(G.sphere(0.07):scale(1, 0.75, 1.15), CREAM, { flat = true })
		paw.position:copy(grip)
		cat:add(paw)
	end
	return cat
end

-- The kitten's tail, in the 'bag-tail' group (which wags): up from its base and curled forward at the tip.
local function kittenTail(G)
	local tail = G.group("cat-tail")
	local path = toaster.catmullRom(G, {
		G.v3(0, 0.02, 0.03),
		G.v3(0, 0.26, 0),
		G.v3(0.02, 0.45, 0.06),
		G.v3(0.05, 0.56, 0.2),
	})
	local fur = G.part(toaster.tubeAlong(G, path, 8, 0.05), FUR, { flat = true })
	local tip = G.part(G.sphere(0.068), CREAM, { flat = true })
	tip.position:copy(path.getPoint(1))
	tail:add(fur, tip)
	return tail
end

-- Black slanted stripes over a hoop of the drum (danger tape), in the 'torso' group: each stripe is
-- two panels, the upper one shifted around the hoop (TS: a slanted strip of quads).
local function hazardStripes(G, hoop, count)
	local r = hoop.radius + 0.008
	local height = hoop.top - hoop.bottom
	local width = TURN / count / 2
	local slant = height / r
	local ROWS = 2
	local geos = {}
	for n = 0, count - 1 do
		for row = 0, ROWS - 1 do
			local azimuth = (n / count) * TURN + width / 2 + ((row + 0.5) / ROWS) * slant
			local y = hoop.bottom + ((row + 0.5) / ROWS) * height
			table.insert(
				geos,
				G.box(width * r, height / ROWS, 0.012):rotateY(azimuth):translate(math.sin(azimuth) * r, y, math.cos(azimuth) * r)
			)
		end
	end
	return G.merge(table.unpack(geos))
end

-- The ghost trap, in the 'bag' group: a glass dome bolted to the top of the sack, a little ghost stuck inside.
local function ghostTrap(G)
	local UP = G.v3(0, 1, 0)
	local trap = G.group("ghost-trap")
	local seat = vac.vacuumBagSurface(G, math.pi, 1.3, -0.03)
	trap.position:copy(seat.at)
	trap:setRotationFromUnitVectors(UP, seat.normal)

	local RADIUS = 0.27
	local base = G.part(G.cylinder(RADIUS + 0.03, RADIUS + 0.06, 0.07, 12), HAZARD, { flat = true })
	base.position.y = 0.02
	-- The trap's own glowing floor (unlit material -> neon).
	local floor = G.part(G.circle(RADIUS - 0.02):rotateX(-math.pi / 2), ECTO_DEEP, { neon = true })
	floor.position.y = 0.06
	trap:add(base, floor)

	-- The ghost: a little sheet with a flared hem, leaning back to look up and out, mouth open.
	-- Its material: pale, a little see-through.
	local spirit = { transparency = 0.1, castShadow = false }
	local ghost = G.group("ghost")
	ghost.position:set(0, 0.07, -0.03)
	ghost.rotation.x = 0.6
	ghost.scale:setScalar(1.12)
	local sheet = G.part(
		vac.lathe(G, {
			{ 0.001, 0.25 },
			{ 0.05, 0.24 },
			{ 0.093, 0.2 },
			{ 0.11, 0.13 },
			{ 0.108, 0.06 },
			{ 0.13, 0.01 },
		}),
		0xffffff,
		spirit
	)
	local face = G.part(
		G.merge(
			G.sphere(0.03):scale(1, 1.5, 0.6):translate(-0.045, 0.175, -0.096),
			G.sphere(0.03):scale(1, 1.5, 0.6):translate(0.045, 0.175, -0.096),
			G.sphere(0.03):scale(1, 1.4, 0.6):translate(0, 0.1, -0.108)
		),
		SOOT
	)
	ghost:add(sheet, face)
	-- Its little arms, flat against the glass.
	for _, side in { -1, 1 } do
		local arm = G.part(G.sphere(0.035):scale(1, 1, 1.6):translate(side * 0.1, 0.13, -0.09), 0xffffff, spirit)
		ghost:add(arm)
	end
	trap:add(ghost)

	local glass = G.part(G.sphere(RADIUS):scale(1, 1.2, 1), 0xd9ffe4, { glass = true, transparency = 1 - 0.24, castShadow = false })
	glass.position.y = 0.05
	trap:add(glass)
	return trap
end

return {
	-- Spring cleaning: bubblegum pink enamel with white trim, and a flowery lilac dust bag.
	["vacuum-pink"] = {
		recolor = {
			[C.drum] = 0xf48fb1,
			[C.lid] = 0xf8bbd0,
			[C.cap] = WHITE,
			[C.vent] = 0xec407a,
			[C.stripe] = WHITE,
			[C.plate] = 0xfce4ec,
			[C.housing] = WHITE,
			[C.visor] = 0xec407a,
			[C.tire] = 0xad1457,
			[C.hub] = WHITE,
			[C.hose] = 0xec407a,
			[C.hoseRib] = 0xfce4ec,
			[C.cuff] = WHITE,
			[C.tape] = 0xfff176,
			[C.nozzle] = 0xfce4ec,
			[C.lip] = 0xec407a,
			[C.mouth] = 0x880e4f,
			[C.bag] = 0xce93d8,
			[C.clamp] = WHITE,
			[C.knot] = 0xba68c8,
			[C.twine] = WHITE,
			[C.patchA] = 0xf8bbd0,
			[C.patchB] = 0xfff176,
			[C.stitch] = WHITE,
			[C.vortexFill] = 0xf8bbd0,
			[C.vortexRim] = 0xff80ab,
			[C.vortexSpeck] = 0xfce4ec,
		},
	},

	-- The cat that rides the robot vacuum: an orange kitten flat on the dust bag (a blanket for it),
	-- holding on for dear life, its tail wagging where the sack's knot was; paw prints across the lid
	-- and up the drum show the way it climbed.
	["vacuum-cat"] = {
		recolor = {
			[C.bag] = 0x8fbfa9,
			[C.patchA] = CREAM,
			[C.patchB] = 0xffd54f,
			[C.stitch] = 0x5f8f7b,
		},
		hide = { "bag-knot" },
		extras = function(rig, G, P)
			local UP = G.v3(0, 1, 0)
			rig.node("bag"):add(kitten(G, P))
			rig.node("bag-tail"):add(kittenTail(G))

			-- Paw prints: up the drum on his left, then around the lid to the back, where the cat is.
			local prints = {}
			local function side(azimuth)
				return G.v3(math.sin(azimuth), 0, math.cos(azimuth))
			end
			for _, def in { { -0.98, 0.78, 0.35 }, { -1.12, 1.03, -0.2 } } do
				local azimuth, y, lean = def[1], def[2], def[3]
				local ahead = UP:clone():addScaledVector(side(azimuth - math.pi / 2), lean)
				table.insert(prints, pawPrint(G, vac.vacuumDrumSurface(G, azimuth, y, 0.012), side(azimuth), ahead))
			end
			local step = TURN / 14
			for _, def in { { -2, 0.42 }, { -3, 0.6 }, { -4, 0.4 }, { -5, 0.6 } } do
				local azimuth = (def[1] + 0.5) * step
				local s = vac.vacuumLidSurface(G, azimuth, def[2], 0.006)
				table.insert(prints, pawPrint(G, s.at, s.normal, side(azimuth - math.pi / 2)))
			end
			local paws = G.part(G.merge(table.unpack(prints)), CREAM, { name = "paw-prints" })
			rig.node("torso"):add(paws)
		end,
	},

	-- Ghost hunting gear: black drum taped in yellow-and-black, ghost-green lights in the headlights
	-- and along the hose, and a little ghost caught under a glass dome on the bag. The whirlwind of
	-- the turbo is ghost-green too.
	["vacuum-ghost"] = {
		recolor = {
			[C.drum] = SOOT,
			[C.lid] = 0x3b4046,
			[C.cap] = 0x202326,
			[C.vent] = ECTO_DEEP,
			[C.stripe] = HAZARD,
			[C.plate] = 0x4a5057,
			[C.housing] = 0x555c63,
			[C.eye] = ECTO,
			[C.visor] = 0x202326,
			[C.tire] = 0x1c1e20,
			[C.hub] = HAZARD,
			[C.hose] = 0x1c1e20,
			[C.hoseRib] = ECTO,
			[C.cuff] = ECTO_DEEP,
			[C.tape] = HAZARD,
			[C.nozzle] = 0x3b4046,
			[C.lip] = HAZARD,
			[C.mouth] = 0x0f2415,
			[C.bristle] = 0xc8ffd0,
			[C.bag] = 0x33373c,
			[C.clamp] = 0x555c63,
			[C.knot] = 0x464b51,
			[C.twine] = HAZARD,
			[C.vortexFill] = 0x5dff8a,
			[C.vortexArm] = 0xd6ffe0,
			[C.vortexRim] = 0x39ff7a,
			[C.vortexSpeck] = 0xeafff0,
		},
		hide = { "bag-patches" },
		extras = function(rig, G, _P)
			local tape = G.part(G.merge(hazardStripes(G, VACUUM_HOOPS[1], 9), hazardStripes(G, VACUUM_HOOPS[2], 9)), HAZARD_BLACK, {
				flat = true,
				name = "hazard-stripes",
			})
			rig.node("torso"):add(tape)
			rig.node("bag"):add(ghostTrap(G))
		end,
	},
}
