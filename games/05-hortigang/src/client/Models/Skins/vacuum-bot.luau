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
-- The disco skin (vacuum-disco) replaced the cat skin on 2026-11-17: no animals in the game.
-- Approximations: the slanted hazard stripes are stepped panels; the glass dome of the ghost trap
-- is a whole stretched glass sphere (its lower half sinks into the sack); the ghost's sheet is a
-- stack of cylinders.

local Models = script.Parent.Parent
local vac = require(Models["vacuum-bot"])
local C = vac.VACUUM_COLORS
local VACUUM_HOOPS = vac.VACUUM_HOOPS

local TURN = math.pi * 2

local WHITE = 0xfdfdfd

-- Faxina Disco.
local DISCO_PURPLE = 0x6a1b9a
local DISCO_VIOLET = 0x8e24aa
local DISCO_GOLD = 0xffc107
local DISCO_PINK = 0xff4fd8
local DISCO_CYAN = 0x4fe3ff
local MIRROR = 0xd8dde3

-- Caça-Assombração.
local SOOT = 0x2a2d31
local HAZARD = 0xffd600
local HAZARD_BLACK = 0x1a1a1a -- PALETTE.outline
local ECTO = 0x7dff8f
local ECTO_DEEP = 0x35d45a

local function vec(v)
	return Vector3.new(v.x, v.y, v.z)
end

-- The mirror ball, in the 'bag' group: on a short gold stand on top of the sack, covered in
-- small mirror tiles, with a few of them lit (neon) in party colors.
local function discoBall(G)
	local UP = G.v3(0, 1, 0)
	local RADIUS = 0.24
	local ball = G.group("disco-ball")
	local seat = vac.vacuumBagSurface(G, math.pi, 1.02, 0.1)
	ball.position:copy(seat.at)
	ball:setRotationFromUnitVectors(UP, seat.normal)

	local stand = G.part(G.cylinder(0.05, 0.08, 0.16, 8), DISCO_GOLD)
	stand.position.y = 0.08
	ball:add(stand)

	local core = G.part(G.sphere(RADIUS), MIRROR)
	core.position.y = 0.16 + RADIUS
	ball:add(core)

	-- Tiles: 3 rings of 8, each a thin box flat on the sphere; one in three is lit.
	local plain, lit = {}, {}
	local colors = { DISCO_PINK, DISCO_CYAN, DISCO_GOLD }
	local index = 0
	for _, lat in { -0.55, 0, 0.55 } do
		for i = 0, 7 do
			local lon = (i + (if lat == 0 then 0 else 0.5)) * math.pi / 4
			local normal = Vector3.new(math.cos(lat) * math.sin(lon), math.sin(lat), math.cos(lat) * math.cos(lon))
			local at = normal * (RADIUS + 0.006)
			local right = Vector3.new(0, 1, 0):Cross(normal)
			right = if right.Magnitude > 1e-6 then right.Unit else Vector3.new(1, 0, 0)
			local up = normal:Cross(right).Unit
			local tile = vac.applyCFrame(G.box(0.1, 0.1, 0.014), CFrame.fromMatrix(at, right, up, normal))
			index += 1
			if index % 3 == 0 then
				table.insert(lit, { tile, colors[(index // 3 - 1) % 3 + 1] })
			else
				table.insert(plain, tile)
			end
		end
	end
	local tiles = G.part(G.merge(table.unpack(plain)), 0xf5f7fa, { name = "mirror-tiles" })
	tiles.position.y = core.position.y
	ball:add(tiles)
	for _, entry in lit do
		local light = G.part(entry[1], entry[2], { neon = true })
		light.position.y = core.position.y
		ball:add(light)
	end
	return ball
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

	-- Disco night cleanup: purple enamel with gold trim, a neon pink hose and a mirror ball spinning
	-- party lights on top of the dust bag. The whirlwind of the turbo goes pink and gold.
	["vacuum-disco"] = {
		recolor = {
			[C.drum] = DISCO_PURPLE,
			[C.lid] = DISCO_VIOLET,
			[C.cap] = DISCO_GOLD,
			[C.vent] = DISCO_PINK,
			[C.stripe] = DISCO_GOLD,
			[C.housing] = DISCO_GOLD,
			[C.hub] = DISCO_GOLD,
			[C.hose] = DISCO_PINK,
			[C.hoseRib] = DISCO_GOLD,
			[C.cuff] = DISCO_GOLD,
			[C.bag] = 0x311b92,
			[C.patchA] = DISCO_PINK,
			[C.patchB] = DISCO_CYAN,
			[C.stitch] = DISCO_GOLD,
			[C.vortexFill] = 0xff80e5,
			[C.vortexRim] = DISCO_GOLD,
			[C.vortexSpeck] = 0xfff8e1,
		},
		extras = function(rig, G, _P)
			rig.node("bag"):add(discoBall(G))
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
