--!nocheck
-- Port of packages/client/src/models/skins/seeder-bot.ts
--
-- Skins of the Robô Semeadeira. Colors and part names come from Models/seeder-bot.luau.
-- 'hopper' is the seed funnel (SEEDER_HOPPER): its group's origin is the middle of its bottom, it
-- goes up 0.72 to the rim and the seeds; `seederFaceZ(y)` is how far out its walls are at height y.
-- The face is on its front: eyes at (-0.17, 0.46) and (0.19, 0.49), the mouth at y 0.22, a burlap
-- patch on the left wall. 'arm' is the catapult's arm (it swings over the hopper when she throws),
-- 0.8 long up its +Y, with the 'cup' and the 'mine' seed at its end. 'torso' holds the frame
-- (a deck at y 0.42 to 0.58).
--
-- Approximations: the carved triangles (3-sided cylinders) are two stacked boxes each (eyes) or a
-- box turned 45 degrees (nose); the bat's triangle wings are thin boxes; icosahedra are spheres.

local seeder = require(script.Parent.Parent["seeder-bot"])
local C = seeder.SEEDER_COLORS
local HOP = seeder.SEEDER_HOPPER
local seederFaceZ = seeder.seederFaceZ

-- Semeadeira Antiga.
local PLANK = 0xb07f52
local PLANK_DARK = 0x7a5232
local GROOVE = 0x5a3b22
local IRON = 0x3b3b3b
local IRON_GREEN = 0x4a5a48

-- Girassol.
local PETAL = 0xffd23f
local PETAL_DEEP = 0xf5b700
local STALK = 0x7cb342
local STALK_DARK = 0x558b2f
local LEAF = 0x689f38
local DISC_BROWN = 0x5d3a1a

-- Abóbora Assombrada.
local PUMPKIN = 0xf07a1a
local PUMPKIN_STEM = 0x6b5a2b
local VINE = 0x4f7a2a
local CARVED_GLOW = 0xffd54f
local NIGHT = 0x3b2a4f
local NIGHT_DARK = 0x2a1d38
local ECTO = 0x7dff8f
local SPOOK = 0x9c4dcc
local BAT = 0x2a1d38

-- Horizontal grooves between the planks on the side and back walls of the hopper.
local function plankGrooves(G)
	local geos = {}
	for wall = 1, 3 do
		for _, y in { 0.24, 0.5 } do
			table.insert(
				geos,
				G.box(2 * seederFaceZ(y) - 0.08, 0.02, 0.016)
					:translate(0, y, seederFaceZ(y) + 0.004)
					:rotateY((wall * math.pi) / 2)
			)
		end
	end
	return G.merge(table.unpack(geos))
end

-- A ring of petals around the mouth of the hopper, every other one in a deeper yellow.
local function petals(G, deep)
	local COUNT = 20
	local geos = {}
	for k = 0, COUNT / 2 - 1 do -- TS index
		local i = k * 2 + (if deep then 1 else 0)
		local a = (i / COUNT) * math.pi * 2
		local reach = if deep then 0.56 else 0.64
		table.insert(
			geos,
			G.sphere(0.12)
				:scale(0.95, 0.3, 1.6)
				:rotateX(if deep then -0.45 else -0.25)
				:translate(0, 0, reach)
				:rotateY(a)
				:translate(0, HOP.height + (if deep then 0.04 else 0.0), 0)
		)
	end
	return G.merge(table.unpack(geos))
end

local PUMPKIN_SIZE = { radius = 0.5, height = 0.74 }
-- The front lobe of the pumpkin: its middle's z, its half-width and half-height.
local PUMPKIN_FRONT =
	{ z = PUMPKIN_SIZE.radius * 0.54, r = PUMPKIN_SIZE.radius * 0.46, h = PUMPKIN_SIZE.height / 2 }

-- A pumpkin of eight lobes, its middle at y = 0, `radius` wide and `height` tall.
local function pumpkinGeometry(G, radius, height)
	local lobe = radius * 0.46
	local geos = {}
	for i = 0, 7 do -- TS index
		geos[i + 1] = G.sphere(lobe)
			:scale(1, height / 2 / lobe, 1)
			:translate(0, 0, radius - lobe)
			:rotateY((i / 8) * math.pi * 2)
	end
	return G.merge(table.unpack(geos))
end

-- TS: a 3-sided CylinderGeometry(size) facing +Z, its tip up (circumradius `size`). Here two
-- stacked boxes as wide as the triangle at their middles: a stepped triangle.
local function triangle(G, size)
	return G.merge(
		G.box(1.3 * size, 0.75 * size, 0.02):translate(0, -0.125 * size, 0),
		G.box(0.45 * size, 0.75 * size, 0.02):translate(0, 0.625 * size, 0)
	)
end

return {
	-- A seed drill from grandpa's barn: a wooden hopper of planks on green-painted cast iron.
	["seeder-vintage"] = {
		recolor = {
			[C.hopper] = PLANK,
			[C.hopperDark] = PLANK_DARK,
			[C.rim] = IRON,
			[C.frame] = IRON_GREEN,
			[C.frameDark] = 0x323d31,
			[C.hub] = 0xc8a24a,
			[C.tube] = 0x6d4c41,
			[C.armBand] = IRON,
			[C.cup] = 0x5a5a5a,
			[C.disc] = 0x9e9e9e,
			[C.housing] = 0xc8a24a,
		},
		extras = function(rig, G)
			rig.node("hopper"):add(G.part(plankGrooves(G), GROOVE))
		end,
	},

	-- A sunflower: petals all around the brim, the seeds turned into its dark middle, a green head
	-- and two big leaves out of the frame. The seed in the catapult is a sunflower seed.
	["seeder-sunflower"] = {
		recolor = {
			[C.hopper] = STALK,
			[C.hopperDark] = STALK_DARK,
			[C.rim] = PETAL_DEEP,
			[C.seeds] = DISC_BROWN,
			[C.seedDot] = 0x3e2510,
			[C.bigSeed] = 0x4a4540,
			[C.sack] = 0xa5d16c,
			[C.tube] = STALK_DARK,
		},
		extras = function(rig, G)
			local hopper = rig.node("hopper")
			hopper:add(
				G.part(petals(G, false), PETAL, { flat = true }),
				G.part(petals(G, true), PETAL_DEEP, { flat = true })
			)
			for _, side in { -1, 1 } do
				local leaf = G.part(
					G.sphere(0.16):scale(1.9, 0.18, 0.9):translate(0.28, 0, 0),
					LEAF,
					{ flat = true }
				)
				leaf.position:set(side * 0.3, 0.55, 0.05)
				leaf.rotation:set(0, if side > 0 then 0.3 else math.pi - 0.3, 0.45)
				rig.node("torso"):add(leaf)
			end
		end,
	},

	-- A haunted jack-o'-lantern: the hopper is a carved pumpkin glowing inside, with a curly stem,
	-- on a frame painted night purple; the seed-mine glows green and a little bat hangs from the arm.
	["seeder-pumpkin"] = {
		hide = {
			"hopper-shell",
			"hopper-rim",
			"seeds",
			"eye-left",
			"eye-right",
			"mouth",
			"tooth",
			"sack-patch",
		},
		recolor = {
			[C.hopperDark] = 0xb8520f,
			[C.frame] = NIGHT,
			[C.frameDark] = NIGHT_DARK,
			[C.arm] = 0x4e342e,
			[C.armBand] = NIGHT_DARK,
			[C.cup] = NIGHT,
			[C.bigSeed] = ECTO,
			[C.sprout] = SPOOK,
			[C.hub] = SPOOK,
			[C.tube] = 0x5e3d7a,
			[C.disc] = 0xe8e0c8,
			[C.tire] = 0x241b2e,
		},
		extras = function(rig, G)
			local hopper = rig.node("hopper")
			local pumpkin = G.group("pumpkin")
			pumpkin.position.y = 0.42
			pumpkin:add(
				G.part(
					pumpkinGeometry(G, PUMPKIN_SIZE.radius, PUMPKIN_SIZE.height),
					PUMPKIN,
					{ flat = true }
				)
			)
			-- A crooked stem and a curl of vine.
			local stem = G.part(
				G.cylinder(0.05, 0.08, 0.22, 6):translate(0, 0.11, 0):rotateZ(-0.35),
				PUMPKIN_STEM,
				{ flat = true }
			)
			stem.position.y = 0.33
			local vine = G.part(G.torus(0.09, 0.02, 4, 10, math.pi * 1.6):rotateY(0.6), VINE)
			vine.position:set(-0.1, 0.42, 0.04)
			pumpkin:add(stem, vine)
			-- The carved face, lit from inside: triangle eyes (one bigger) and a jagged grin.
			-- How far out the front lobe of the pumpkin is at (x, y), so the carving sits on it.
			local function front(x, y)
				return PUMPKIN_FRONT.z
					+ PUMPKIN_FRONT.r * math.sqrt(
						math.max(0, 1 - (x / PUMPKIN_FRONT.r) ^ 2 - (y / PUMPKIN_FRONT.h) ^ 2)
					)
					+ 0.012
			end
			local carving = {
				triangle(G, 0.1):translate(-0.14, 0.1, front(-0.14, 0.1)),
				triangle(G, 0.08):translate(0.15, 0.12, front(0.15, 0.12)),
				-- TS: a small triangle (r 0.04); a box turned 45 degrees here.
				G.box(0.05, 0.05, 0.02):rotateZ(math.pi / 4):translate(0, -0.01, front(0, -0.01)),
			}
			for i = -2, 2 do
				local odd = i % 2 ~= 0
				local y = -0.15 + (if odd then 0.02 else 0) + math.abs(i) * 0.018
				table.insert(
					carving,
					G.box(0.075, if odd then 0.06 else 0.1, 0.02)
						:translate(i * 0.065, y, front(i * 0.065, y))
				)
			end
			local face = G.part(G.merge(table.unpack(carving)), CARVED_GLOW, { neon = true })
			face.name = "carved-face"
			pumpkin:add(face)
			hopper:add(pumpkin)
			-- A little bat hanging upside down from the catapult arm.
			local bat = G.group("bat")
			bat.position:set(0.07, 0.42, 0.02)
			bat.rotation.z = math.pi
			bat:add(G.part(G.icosahedron(0.06):scale(1, 1.3, 0.9), BAT, { flat = true }))
			-- TS: flat triangles (r 0.1, stretched 1.2 x 0.7); thin boxes here.
			bat:add(
				G.part(
					G.merge(
						G.box(0.2, 0.09, 0.012):translate(-0.1, 0.01, -0.02),
						G.box(0.2, 0.09, 0.012):translate(0.1, 0.01, -0.02)
					),
					BAT,
					{ flat = true }
				)
			)
			bat:add(
				G.part(
					G.merge(
						G.cone(0.02, 0.05, 3):translate(-0.03, -0.09, 0):rotateZ(math.pi),
						G.cone(0.02, 0.05, 3):translate(0.03, -0.09, 0):rotateZ(math.pi)
					),
					BAT
				)
			)
			bat:add(
				G.part(
					G.merge(
						G.sphere(0.012):translate(-0.022, -0.025, 0.05),
						G.sphere(0.012):translate(0.022, -0.025, 0.05)
					),
					CARVED_GLOW,
					{ neon = true }
				)
			)
			rig.node("arm"):add(bat)
		end,
	},
}
