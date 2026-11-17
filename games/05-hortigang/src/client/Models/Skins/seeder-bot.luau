--!nocheck
-- Skins of the Robô Semeadeira (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/seeder-bot.ts). Colors and node names come from Models/seeder-bot.luau.
--
-- Geometry the extras use: 'hopper' is the seed hopper (SEEDER_HOPPER); its group's origin is the
-- middle of its bottom: a neck 0.56 wide up to y 0.16, then the head block 0.96 wide x 0.84 deep up
-- to y 0.82, where the rim and the seeds sit. The face is on its front (z = 0.42): eyes at y 0.6,
-- 0.44 apart (0.22 wide), the mouth slot at y 0.34, a burlap patch on the left wall. 'arm' is the
-- catapult's arm (it swings over the hopper when she throws), 0.9 long up its +Y, with the 'cup' and
-- the 'mine' seed at its end. 'torso' holds the cart (a deck at y 0.46 to 0.6, x ±0.36).

local seeder = require(script.Parent.Parent["seeder-bot"])
local C = seeder.SEEDER_COLORS
local HOP = seeder.SEEDER_HOPPER

-- Semeadeira Antiga.
local PLANK = 0xc08a58
local PLANK_DARK = 0x8a5a36
local GROOVE = 0x5a3b22
local IRON = 0x3b3b3b
local IRON_GREEN = 0x4f6b4a

-- Girassol.
local PETAL = 0xffd23f
local PETAL_DEEP = 0xf5b700
local STALK = 0x7cc242
local STALK_DARK = 0x55902f
local LEAF = 0x5fa83a
local DISC_BROWN = 0x5d3a1a

-- Abóbora Assombrada.
local PUMPKIN = 0xf47a1a
local PUMPKIN_DARK = 0xc95c10
local PUMPKIN_STEM = 0x6b5a2b
local VINE = 0x4f8a2a
local CARVED_GLOW = 0xffd54f
local NIGHT = 0x4b3366
local NIGHT_DARK = 0x2a1d38
local ECTO = 0x7dff8f
local SPOOK = 0x9c4dcc
local BAT = 0x2a1d38

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

return {
	-- A seed drill from grandpa's barn: a wooden hopper of planks on green-painted cast iron.
	["seeder-vintage"] = {
		recolor = {
			[C.hopper] = PLANK,
			[C.hopperDark] = PLANK_DARK,
			[C.rim] = IRON,
			[C.frame] = IRON_GREEN,
			[C.frameDark] = 0x33402f,
			[C.hub] = 0xc8a24a,
			[C.tube] = 0x6d4c41,
			[C.armBand] = IRON,
			[C.cup] = 0x5a5a5a,
			[C.disc] = 0x9e9e9e,
		},
		extras = function(rig, G)
			-- Grooves between the planks on the sides and the back of the hopper.
			local geos = {}
			for _, y in { 0.38, 0.6 } do
				table.insert(geos, G.box(HOP.width - 0.06, 0.035, 0.02):translate(0, y, -HOP.depth / 2 - 0.005))
				for _, side in { -1, 1 } do
					table.insert(geos, G.box(0.02, 0.035, HOP.depth - 0.06):translate(side * (HOP.width / 2 + 0.005), y, 0))
				end
			end
			rig.node("hopper"):add(G.part(G.merge(table.unpack(geos)), GROOVE, { flat = true }))
		end,
	},

	-- A sunflower: petals all around the brim, the seeds turned into its dark middle, a green head
	-- and two big leaves out of the cart. The seed in the catapult is a sunflower seed.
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
			-- Petals around the brim, tipped up so the face stays clear from above.
			for k, color in { PETAL, PETAL_DEEP } do
				local geos = {}
				for i = 0, 5 do
					local a = (i + (k - 1) * 0.5) / 6 * math.pi * 2
					table.insert(
						geos,
						G.box(0.2, 0.05, 0.34)
							:translate(0, 0, 0.17)
							:rotateX(-1.1 + (k - 1) * 0.15)
							:translate(0, 0, 0.5 - (k - 1) * 0.06)
							:rotateY(a)
					)
				end
				local petals = G.part(G.merge(table.unpack(geos)), color, { flat = true })
				petals.position.y = HOP.height + 0.02
				hopper:add(petals)
			end
			for _, side in { -1, 1 } do
				local leaf = box(G, 0.46, 0.05, 0.24, LEAF, side * 0.5, 0.56, 0.06)
				leaf.rotation:set(0, side * 0.3, side * 0.45)
				rig.node("torso"):add(leaf)
			end
		end,
	},

	-- A haunted jack-o'-lantern: the hopper is a carved pumpkin glowing inside, with a crooked stem,
	-- on a cart painted night purple; the seed-mine glows green and a little bat hangs from the arm.
	["seeder-pumpkin"] = {
		hide = {
			"hopper-shell",
			"hopper-rim",
			"seeds",
			"eye-left",
			"eye-right",
			"brow-left",
			"brow",
			"mouth",
			"tooth",
			"sack-patch",
		},
		recolor = {
			[C.hopperDark] = PUMPKIN_DARK,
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
			pumpkin.position.y = 0.5
			-- Lobes: a tall middle block and a lower one on each side.
			pumpkin:add(box(G, 0.56, 0.76, 0.9, PUMPKIN))
			pumpkin:add(G.part(
				G.merge(G.box(0.26, 0.66, 0.8):translate(-0.38, -0.02, 0), G.box(0.26, 0.66, 0.8):translate(0.38, -0.02, 0)),
				PUMPKIN_DARK,
				{ flat = true }
			))
			-- A crooked stem and a curl of vine.
			local stem = box(G, 0.12, 0.24, 0.12, PUMPKIN_STEM, 0, 0.48, -0.04)
			stem.rotation.z = -0.35
			local vine = box(G, 0.22, 0.05, 0.08, VINE, -0.16, 0.42, 0.06)
			vine.rotation.z = 0.4
			pumpkin:add(stem, vine)
			-- The carved face, lit from inside: stepped triangle eyes, a diamond nose and a jagged grin.
			local z = 0.46
			local carving = {
				G.box(0.2, 0.08, 0.02):translate(-0.15, 0.1, z),
				G.box(0.1, 0.08, 0.02):translate(-0.15, 0.18, z),
				G.box(0.18, 0.07, 0.02):translate(0.15, 0.11, z),
				G.box(0.08, 0.07, 0.02):translate(0.15, 0.18, z),
				G.box(0.07, 0.07, 0.02):rotateZ(math.pi / 4):translate(0, 0.0, z),
			}
			for i = -2, 2 do
				local odd = i % 2 ~= 0
				table.insert(carving, G.box(0.08, if odd then 0.06 else 0.11, 0.02):translate(i * 0.075, -0.17 + (if odd then 0.025 else 0), z))
			end
			local glow = G.part(G.merge(table.unpack(carving)), CARVED_GLOW, { neon = true })
			glow.name = "carved-face"
			pumpkin:add(glow)
			hopper:add(pumpkin)
			-- A little bat hanging upside down from the catapult arm.
			local bat = G.group("bat")
			bat.position:set(0.1, 0.46, 0.02)
			bat.rotation.z = math.pi
			bat:add(box(G, 0.1, 0.13, 0.09, BAT))
			bat:add(G.part(
				G.merge(G.box(0.18, 0.1, 0.02):rotateZ(0.3):translate(-0.13, 0.02, -0.02), G.box(0.18, 0.1, 0.02):rotateZ(-0.3):translate(0.13, 0.02, -0.02)),
				BAT,
				{ flat = true }
			))
			bat:add(G.part(
				G.merge(G.box(0.025, 0.025, 0.02):translate(-0.025, -0.02, 0.05), G.box(0.025, 0.025, 0.02):translate(0.025, -0.02, 0.05)),
				CARVED_GLOW,
				{ neon = true }
			))
			rig.node("arm"):add(bat)
		end,
	},
}
