--!nocheck
-- Skins of the ET Cientista (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/et-scientist.ts). Colors and part names come from Models/et-scientist.luau.
-- 'torso' starts at the hem of the lab coat: a box 0.94 wide (x ±0.47), 0.56 tall and 0.7 deep
-- (front at z 0.35); the belt is at y 0.2, the tie at (0, 0.44), the pocket badge at (-0.32, 0.38).
-- 'head' sits at (0, 0.6, 0.02) of 'torso': the skull is 1.04 wide (x ±0.52) from y 0.02 to 0.58 and
-- 0.78 deep (face at z 0.39, back at -0.39), with the goggle strap at y 0.37, the brows at 0.58 and
-- the mouth at (-0.08, 0.12). The slab and the antennae on top are where hats sit, so skins leave
-- them alone. The goggles ('goggle-right' at (0.25, 0.36), lens 0.34; 'goggle-left' at (-0.26, 0.34),
-- lens 0.26) sit on the face; each lens ('eye-*') is at z 0.09 of its goggle. 'hold' carries both
-- arms and the cannon ('weapon', pointing to +Z: CANNON); 'muzzle' flares when he fires and
-- 'muzzle-spin' spins around the cannon's axis.

-- Colors of the original model.
local C = {
	head = 0xa6e84e,
	brain = 0xb4ef62,
	lid = 0x1d1a24,
	nub = 0x6fb43a,
	nubTip = 0xd2f76a,
	mouth = 0x1f2a1a,
	tongue = 0xe5737a,
	tooth = 0xffffff,
	rim = 0x4a4458,
	strap = 0x5a2f94,
	lens = 0x6fe6f2,
	pupil = 0x2a1b3d,
	glint = 0xfffffe,
	apron = 0xf4f6f8,
	trim = 0xd9e0e8,
	sleeve = 0xeceff3,
	shirt = 0x7a3fc4,
	tie = 0x4b2a85,
	badge = 0xfff3d6, -- PALETTE.cream
	sign = 0xec407b,
	glove = 0x8e4fd6,
	cuff = 0x6a3aa8,
	leg = 0x5b3496,
	boot = 0x3f2470,
	belt = 0x3a2a4f,
	buckle = 0xffc928,
	cork = 0x8d6e63,
	vialPink = 0xf06292,
	vialLime = 0xc6ff00,
	vialCyan = 0x4dd0e1,
	vialOrange = 0xff8a1f, -- PALETTE.carrot500
	vialViolet = 0xb388ff,
	gun = 0xcfd8dc,
	gunDark = 0x5e4a86,
	ring = 0x7cfccf, -- PALETTE.alienMint
	tip = 0xec407a,
	cell = 0xf8bbd0,
}

local GOLD = 0xffb300 -- PALETTE.superGold
local CARROT = 0xff8a1f -- PALETTE.carrot500
local STEEL = 0xb0bec5 -- PALETTE.robotSteel

-- Copies of the model's measures.
local COAT_W, COAT_D = 0.94, 0.7
local FRONT = COAT_D / 2
local SKULL_W, SKULL_D = 1.04, 0.78
local FACE_Z = SKULL_D / 2
local GOGGLE_RIGHT = { x = 0.25, y = 0.36, size = 0.34 }
local CANNON = { barrelFrom = 0.22, barrelTo = 0.7, tip = 0.74 }
-- The elbows, in the 'arm-left' and 'arm-right' groups (elbow minus shoulder).
local ELBOWS = { right = { 0.08, -0.18, 0.22 }, left = { 0, -0.2, 0.36 } }

-- A number from 0 to 1 that looks random but is always the same for the same `i`.
local function scatter(i)
	local x = math.sin(i * 12.9898) * 43758.5453
	return x - math.floor(x)
end

-- A tuft (hair): a cube turned a little at random, as a geometry.
local function lump(G, x, y, z, size, seed)
	local s = size * (0.85 + scatter(seed) * 0.3)
	return G.box(s, s, s):rotateY(scatter(seed + 0.5) * 1.2):rotateX((scatter(seed + 0.9) - 0.5) * 0.6):translate(x, y, z)
end

-- A square patch sewn on a flat face: the cloth and four stitches across its edges, facing +Z.
local function sewnPatch(G, w, h, cloth, thread)
	local g = G.group()
	g:add(G.part(G.box(w, h, 0.02), cloth, { flat = true }))
	g:add(G.part(
		G.merge(
			G.box(0.025, 0.08, 0.025):translate(-w / 2, h * 0.2, 0.005),
			G.box(0.025, 0.08, 0.025):translate(w / 2, -h * 0.2, 0.005),
			G.box(0.08, 0.025, 0.025):translate(w * 0.2, h / 2, 0.005),
			G.box(0.08, 0.025, 0.025):translate(-w * 0.2, -h / 2, 0.005)
		),
		thread
	))
	return g
end

return {
	-- Toxic waste: black hazmat rubber with neon green danger trim, green lenses, and everything
	-- that glows (the cannon's rings and tip, the test tubes) glows lime.
	["scientist-toxic"] = {
		recolor = {
			[C.apron] = 0x26292e,
			[C.trim] = 0xaeea00,
			[C.sleeve] = 0x2c3036,
			[C.shirt] = 0x3a3f45,
			[C.tie] = 0xaeea01,
			[C.badge] = 0xc6ff01,
			[C.sign] = 0x1a1a1b,
			[C.glove] = 0x8bc34a,
			[C.cuff] = 0x5d8f2c,
			[C.leg] = 0x202327,
			[C.boot] = 0x6fa33a,
			[C.belt] = 0x4a4f57,
			[C.buckle] = 0xc6ff03,
			[C.cork] = 0x2f3338,
			[C.rim] = 0x1c1f23,
			[C.strap] = 0x9be83d,
			[C.lens] = 0xb9f6ca,
			[C.nubTip] = 0xc6ff02,
			[C.vialPink] = 0xb2ff59,
			[C.vialLime] = 0x76ff03,
			[C.vialCyan] = 0x00e676,
			[C.vialOrange] = 0xaeea02,
			[C.vialViolet] = 0x64dd17,
			[C.gun] = 0x454b53,
			[C.gunDark] = 0x1d2024,
			[C.ring] = 0xb2ff5a,
			[C.tip] = 0xc6ff00,
			[C.cell] = 0xeeff41,
		},
	},

	-- The nutty professor: brown tweed jacket with leather elbow patches, shirt cuffs and a bow tie,
	-- a huge white mustache, wild white hair at the sides, and a monocle where the giant goggles were.
	["scientist-professor"] = {
		recolor = {
			[C.apron] = 0x8a6a45,
			[C.trim] = 0x6b4f33,
			[C.sleeve] = 0x866742,
			[C.shirt] = 0xf5f5f1,
			[C.cuff] = 0xf5f5f0,
			[C.glove] = 0xa6e84f,
			[C.leg] = 0x5d4a37,
			[C.boot] = 0x3e2c1f,
			[C.belt] = 0x4e342f,
			[C.lens] = 0xfdfdfd,
			[C.gun] = 0xd2ab57,
			[C.gunDark] = 0x6d4c41,
		},
		hide = { "goggle-rim-left", "goggle-rim-right", "goggle-strap", "mouth", "badge", "apron-bow" },
		extras = function(rig, G, P)
			local WHITE = 0xf7f7f2
			local LEATHER = 0x5d4037
			local head = rig.node("head")

			-- Without the goggles, the eyes sit on the face (one still far bigger than the other).
			rig.node("eye-left").position.z = 0.02
			rig.node("eye-right").position.z = 0.02
			-- Monocle on the big eye, with its chain hanging down to the jacket.
			local s = GOGGLE_RIGHT.size
			rig.node("goggle-right"):add(G.part(
				G.merge(
					G.box(s + 0.08, 0.04, 0.04):translate(0, s * 0.45 + 0.02, 0.05),
					G.box(s + 0.08, 0.04, 0.04):translate(0, -s * 0.45 - 0.02, 0.05),
					G.box(0.04, s * 0.9 + 0.08, 0.04):translate(-s / 2 - 0.02, 0, 0.05),
					G.box(0.04, s * 0.9 + 0.08, 0.04):translate(s / 2 + 0.02, 0, 0.05)
				),
				GOLD
			))
			local hang = G.v3(GOGGLE_RIGHT.x + s / 2 + 0.02, GOGGLE_RIGHT.y - s * 0.45, FACE_Z + 0.05)
			local low = G.v3(hang.x + 0.04, -0.12, FACE_Z + 0.02)
			head:add(P.blockLimb(hang, low, 0.025, 0.025, GOLD), P.blockLimb(low, G.v3(0.28, -0.3, FACE_Z), 0.025, 0.025, GOLD))

			-- Handlebar mustache over the mouth, tips curled up.
			local mustache = G.part(
				G.merge(
					G.box(0.14, 0.09, 0.06),
					G.box(0.22, 0.08, 0.06):rotateZ(0.25):translate(-0.15, -0.02, 0),
					G.box(0.22, 0.08, 0.06):rotateZ(-0.25):translate(0.15, -0.02, 0),
					G.box(0.07, 0.12, 0.06):translate(-0.27, 0.03, 0),
					G.box(0.07, 0.12, 0.06):translate(0.27, 0.03, 0)
				),
				WHITE,
				{ flat = true }
			)
			mustache.position:set(-0.06, 0.15, FACE_Z + 0.04)
			head:add(mustache)

			-- Wild white hair at the sides and the back of the head (never on top).
			for _, side in { -1, 1 } do
				local hair = G.part(
					G.merge(
						lump(G, 0, 0.1, 0.08, 0.17, 1 + side),
						lump(G, side * 0.04, -0.06, -0.02, 0.18, 2 + side),
						lump(G, 0, 0.12, -0.14, 0.17, 3 + side),
						lump(G, -side * 0.06, -0.04, -0.26, 0.17, 4 + side)
					),
					WHITE,
					{ flat = true }
				)
				hair.position:set(side * (SKULL_W / 2 + 0.04), 0.2, -0.1)
				head:add(hair)
			end

			-- A bow tie under the chin (the shirt turned white with the recolor).
			local torso = rig.node("torso")
			local bowTie = G.part(
				G.merge(
					G.box(0.07, 0.08, 0.07),
					G.box(0.14, 0.14, 0.05):rotateZ(0.3):translate(-0.1, 0, 0),
					G.box(0.14, 0.14, 0.05):rotateZ(-0.3):translate(0.1, 0, 0)
				),
				CARROT,
				{ flat = true }
			)
			bowTie.position:set(0, 0.47, FRONT + 0.05)
			bowTie.rotation.z = 0.12
			torso:add(bowTie)

			-- Leather patches on the elbows.
			for _, which in { "left", "right" } do
				local side = if which == "left" then -1 else 1
				local e = ELBOWS[which]
				local patch = G.part(G.box(0.05, 0.14, 0.16), LEATHER, { flat = true })
				patch.position:set(e[1] + side * 0.1, e[2], e[3] - 0.02)
				rig.node("arm-" .. which):add(patch)
			end
		end,
	},

	-- Dr. Frankenhorta: he sewed himself together like a lab monster. Skin in patches of two tones
	-- with stitches along the seams, bolts in the neck, a torn dark coat with sewn patches, and the
	-- cannon became a lightning coil: a metal ball throwing sparks.
	["scientist-franken"] = {
		recolor = {
			[C.head] = 0xa3cf96,
			[C.brain] = 0xb9dba8,
			[C.nub] = 0x78909c,
			[C.nubTip] = 0xfff59d,
			[C.rim] = 0x6d4c41,
			[C.strap] = 0x3e2723,
			[C.lens] = 0xfff9c4,
			[C.apron] = 0x37323f,
			[C.trim] = 0x25212b,
			[C.sleeve] = 0x3b3643,
			[C.shirt] = 0x4e4436,
			[C.tie] = 0x25212d,
			[C.glove] = 0x58c79b,
			[C.cuff] = 0x25212c,
			[C.leg] = 0x2b2731,
			[C.boot] = 0x1b181f,
			[C.belt] = 0x6d4c42,
			[C.gun] = 0x8a959c,
			[C.gunDark] = 0x3c444a,
			[C.cell] = 0xfff176,
		},
		hide = { "apron-hem", "apron-bow", "badge", "cannon-barrel", "cannon-tip" },
		extras = function(rig, G, P)
			local PATCH = 0x58c79b
			local THREAD = 0x23302a
			local COAT = 0x37323f
			local COPPER = 0xc77b3b
			local SPARK = 0xfff59d
			local head = rig.node("head")

			-- Patches of another tone, sewn on: the right cheek, the left side, the back of the head.
			local cheek = sewnPatch(G, 0.24, 0.16, PATCH, THREAD)
			cheek.position:set(0.3, 0.14, FACE_Z + 0.01)
			local temple = sewnPatch(G, 0.36, 0.3, PATCH, THREAD)
			temple.position:set(-SKULL_W / 2 - 0.01, 0.24, 0.04)
			temple.rotation.y = -math.pi / 2
			local nape = sewnPatch(G, 0.46, 0.28, PATCH, THREAD)
			nape.position:set(0.06, 0.22, -FACE_Z - 0.01)
			nape.rotation.y = math.pi
			head:add(cheek, temple, nape)

			-- Bolts through the neck, one at each side under the head.
			for _, side in { -1, 1 } do
				local bolt = G.part(
					G.merge(
						G.cylinder(0.05, 0.05, 0.24, 6):rotateZ(math.pi / 2),
						G.box(0.07, 0.17, 0.17):translate(side * 0.12, 0, 0)
					),
					STEEL,
					{ flat = true }
				)
				bolt.position:set(side * 0.46, 0.02, 0)
				head:add(bolt)
			end

			-- The coat is torn at the hem (dark rags hanging below it), and patched.
			local torso = rig.node("torso")
			local rags = {}
			local k = 0
			for _, edge in {
				{ -COAT_W / 2, FRONT, COAT_W / 2, FRONT, 0 },
				{ COAT_W / 2, -FRONT, -COAT_W / 2, -FRONT, 0 },
				{ COAT_W / 2, FRONT, COAT_W / 2, -FRONT, math.pi / 2 },
				{ -COAT_W / 2, -FRONT, -COAT_W / 2, FRONT, math.pi / 2 },
			} do
				for t = 0, 3 do
					local u = (t + 0.5) / 4
					local length = 0.1 + scatter(k + 3) * 0.12
					local x = edge[1] + (edge[3] - edge[1]) * u
					local z = edge[2] + (edge[4] - edge[2]) * u
					table.insert(rags, G.box(0.12, length, 0.03):rotateY(edge[5]):translate(x, -length / 2 + 0.02, z))
					k += 1
				end
			end
			torso:add(G.part(G.merge(table.unpack(rags)), COAT, { flat = true }))
			local front = sewnPatch(G, 0.18, 0.16, 0x6b5a7e, 0xd7ccc8)
			front.position:set(-0.3, 0.3, FRONT + 0.01)
			front.rotation.z = 0.2
			local side = sewnPatch(G, 0.2, 0.18, 0x5a6b5e, 0xd7ccc9)
			side.position:set(COAT_W / 2 + 0.01, 0.3, -0.1)
			side.rotation:set(0, math.pi / 2, -0.15)
			torso:add(front, side)

			-- Lightning coil in place of the barrel: copper windings on a dark core...
			local weapon = rig.node("weapon")
			local barrelFrom, tip = CANNON.barrelFrom, CANNON.tip
			local coilEnd = tip - 0.12
			local core = G.part(G.cylinder(0.06, 0.06, coilEnd - barrelFrom, 6):rotateX(math.pi / 2), 0x3c444b, { flat = true })
			core.position.z = (barrelFrom + coilEnd) / 2
			local windings = {}
			for n = 0, 3 do
				table.insert(windings, G.cylinder(0.13 - n * 0.008, 0.13 - n * 0.008, 0.05, 8):rotateX(math.pi / 2):translate(0, 0, barrelFrom + 0.06 + n * 0.1))
			end
			weapon:add(core, G.part(G.merge(table.unpack(windings)), COPPER, { flat = true }))
			-- ...and a metal ball at the end, with sparks dancing around it (they burst out when he fires).
			local ball = G.part(G.sphere(0.19), STEEL, { flat = true })
			ball.position.z = tip
			weapon:add(ball)
			local spin = rig.node("muzzle-spin")
			for n = 0, 2 do
				local angle = (n / 3) * math.pi * 2 + 0.4
				local out = G.v3(math.cos(angle), math.sin(angle), 0)
				local across = G.v3(-out.y, out.x, 0)
				local a = out:clone():multiplyScalar(0.17)
				local b = out:clone():multiplyScalar(0.27):addScaledVector(across, 0.07):add(G.v3(0, 0, 0.05))
				local c = out:clone():multiplyScalar(0.33):addScaledVector(across, -0.05):add(G.v3(0, 0, -0.03))
				local d = out:clone():multiplyScalar(0.43):addScaledVector(across, 0.04):add(G.v3(0, 0, 0.06))
				spin:add(
					P.blockLimb(a, b, 0.05, 0.05, SPARK, { neon = true }),
					P.blockLimb(b, c, 0.04, 0.04, SPARK, { neon = true }),
					P.blockLimb(c, d, 0.03, 0.03, SPARK, { neon = true })
				)
			end
		end,
	},
}
