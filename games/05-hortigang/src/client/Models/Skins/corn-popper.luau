--!nocheck
-- Skins of the Milho Pipoqueiro (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/corn-popper.ts). Colors and node names come from Models/corn-popper.luau.
-- "torso" has its origin at the hips: the chest spans y -0.02 to 0.44 (0.66 wide, front at z = 0.23),
-- the belt sits at y 0.04, the hopper ("tank") on the back. "head" (origin at the bottom of the cob,
-- y 0.42 in torso space) is the cob: rows of kernels 0.72 wide and 0.66 deep (front at z = 0.33,
-- sides at x = ±0.36) at y 0.1, 0.3, 0.5, 0.7 and 0.9, the tip on top up to 1.19. The face is
-- centered at y 0.42 (eyes 0.34 apart, the grin at 0.22); the red headband is at y 0.7.
-- Hats sit on the tip, so skins leave it alone.

-- Colors of the original model.
local SHIRT = 0x8bc34a
local KERNEL = 0xffe14a
local KERNEL_DARK = 0xf0b400
local HUSK = 0x7cc142
local HUSK_DARK = 0x4f9a2c
local STRIPE_RED = 0xf44336
local BOOT = 0x5d4037

local WHITE = 0xfafafa
local CREAM = 0xfff3d6 -- PALETTE.cream
local ORANGE = 0xff8a1f -- PALETTE.carrot500
local MINT = 0x7cfccf -- PALETTE.alienMint
local POP_RED = 0xf4511e

local FRONT = 0.33 -- z of the cob's front
local SIDE = 0.36 -- x of the cob's sides

local function box(G, w, h, d, color, x, y, z)
	local m = G.part(G.box(w, h, d), color, { flat = true })
	m.position:set(x or 0, y or 0, z or 0)
	return m
end

return {
	-- Heirloom corn: wine-dark cob with a few kernels of other colors, dry straw husk.
	["corn-rainbow"] = {
		recolor = { [KERNEL] = 0x8a2a52, [KERNEL_DARK] = 0x561635, [HUSK] = 0xe8dca0, [HUSK_DARK] = 0xc4b06e },
		extras = function(rig, G, _P)
			local head = rig.node("head")
			-- {color, face (x side: -1 / 1, or 0 for the back), along, row height}
			for _, s in {
				{ 0xffc928, 1, 0.1, 0.1 },
				{ CREAM, 1, -0.15, 0.5 },
				{ ORANGE, 1, 0.18, 0.9 },
				{ CREAM, -1, 0.12, 0.3 },
				{ 0xffc928, -1, -0.2, 0.7 },
				{ ORANGE, -1, 0.05, 0.9 },
				{ ORANGE, 0, -0.2, 0.3 },
				{ 0xffc928, 0, 0.15, 0.5 },
				{ CREAM, 0, 0.05, 0.9 },
			} do
				local color, side, along, y = s[1], s[2], s[3], s[4]
				if side == 0 then
					head:add(box(G, 0.12, 0.13, 0.03, color, along, y, -FRONT - 0.005))
				else
					head:add(box(G, 0.03, 0.13, 0.12, color, side * (SIDE + 0.005), y, along))
				end
			end
			-- Two at the corners of the front, clear of the face.
			head:add(box(G, 0.12, 0.13, 0.03, CREAM, -0.27, 0.9, FRONT + 0.005), box(G, 0.12, 0.13, 0.03, ORANGE, 0.27, 0.1, FRONT + 0.005))
		end,
	},

	-- Movie popcorn: the corn stands in a striped bucket (the husk is its torn paper), cardboard 3D glasses.
	["corn-cinema"] = {
		recolor = { [HUSK] = POP_RED, [HUSK_DARK] = WHITE, [STRIPE_RED] = POP_RED },
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			-- Bucket: white, a bit wider at the rim, with red stripes all around.
			torso:add(box(G, 0.74, 0.54, 0.56, WHITE, 0, 0.21), box(G, 0.8, 0.08, 0.62, WHITE, 0, 0.5))
			for _, x in { -0.25, 0, 0.25 } do
				torso:add(box(G, 0.1, 0.5, 0.02, POP_RED, x, 0.21, 0.285), box(G, 0.1, 0.5, 0.02, POP_RED, x, 0.21, -0.285))
			end
			for _, side in { -1, 1 } do
				for _, z in { -0.14, 0.14 } do
					torso:add(box(G, 0.02, 0.5, 0.1, POP_RED, side * 0.375, 0.21, z))
				end
			end
			-- Popcorn spilling over the rim.
			for _, p in { { -0.3, 0.2, 0.6 }, { 0.32, -0.18, 1.1 }, { -0.12, -0.26, 0.3 } } do
				local pop = box(G, 0.13, 0.12, 0.13, CREAM, p[1], 0.58, p[2])
				pop.rotation:set(p[3], p[3] * 2, 0.3)
				torso:add(pop)
			end
			-- 3D glasses: flat cardboard, one cyan lens and one magenta, a little crooked.
			local glasses = G.group()
			glasses.position:set(0, 0.43, FRONT + 0.07)
			glasses.rotation.z = -0.07
			glasses:add(
				box(G, 0.62, 0.22, 0.035, WHITE),
				box(G, 0.22, 0.14, 0.045, 0x18d6e8, -0.16, 0, 0),
				box(G, 0.22, 0.14, 0.045, 0xf032c8, 0.16, 0, 0),
				box(G, 0.03, 0.06, 0.34, WHITE, -0.31, 0.03, -0.17),
				box(G, 0.03, 0.06, 0.34, WHITE, 0.31, 0.03, -0.17)
			)
			rig.node("head"):add(glasses)
		end,
	},

	-- Festa junina: plaid shirt with a patch, neckerchief, painted mustache and freckles, and a string
	-- of little flags across the back.
	["corn-junino"] = {
		recolor = { [SHIRT] = 0xab47bc },
		extras = function(rig, G, P)
			local torso = rig.node("torso")
			-- Plaid: dark stripes down the front and back, cream bands all around.
			for _, x in { -0.2, 0, 0.2 } do
				torso:add(box(G, 0.07, 0.46, 0.02, 0x6a1b9a, x, 0.21, 0.235), box(G, 0.07, 0.46, 0.02, 0x6a1b9a, x, 0.21, -0.235))
			end
			torso:add(box(G, 0.68, 0.05, 0.48, CREAM, 0, 0.14), box(G, 0.68, 0.05, 0.48, CREAM, 0, 0.32))
			torso:add(box(G, 0.03, 0.14, 0.15, MINT, 0.335, 0.24, 0.06))
			-- Neckerchief: a roll around the neck and the corner hanging at the front.
			torso:add(box(G, 0.74, 0.08, 0.52, ORANGE, 0, 0.44))
			local corner = box(G, 0.2, 0.2, 0.03, ORANGE, -0.08, 0.36, 0.25)
			corner.rotation.z = math.pi / 4 + 0.15
			torso:add(corner)

			-- Face paint: curly mustache, freckles and rosy cheeks.
			local head = rig.node("head")
			for _, side in { -1, 1 } do
				local tash = box(G, 0.12, 0.04, 0.02, BOOT, side * 0.065, 0.31, FRONT + 0.02)
				tash.rotation.z = side * 0.35
				head:add(tash)
				head:add(box(G, 0.1, 0.07, 0.015, 0xff8a80, side * 0.25, 0.28, FRONT + 0.01))
				for _, f in { { 0.21, 0.33 }, { 0.27, 0.36 }, { 0.3, 0.31 } } do
					head:add(box(G, 0.03, 0.03, 0.02, BOOT, side * f[1], f[2], FRONT + 0.02))
				end
			end

			-- Little flags on a string across the back of the neck.
			local a, mid, b = G.v3(-0.42, 0.3, -0.24), G.v3(0, 0.16, -0.47), G.v3(0.42, 0.3, -0.24)
			head:add(P.blockLimb(a, mid, 0.025, 0.025, BOOT), P.blockLimb(mid, b, 0.025, 0.025, BOOT))
			for i, f in { { a, mid, 0.35, 0xec407a }, { a, mid, 0.75, MINT }, { mid, b, 0.25, ORANGE }, { mid, b, 0.65, 0xec407a } } do
				local at = f[1]:clone():lerp(f[2], f[3])
				local flag = box(G, 0.11, 0.11, 0.02, f[4], at.x, at.y - 0.06, at.z)
				flag.rotation:set(0, (if i <= 2 then 0.5 else -0.5), math.pi / 4)
				head:add(flag)
			end
		end,
	},
}
