--!nocheck
-- Port of packages/client/src/models/skins/baler-bot.ts
--
-- Skins of the Robô Enfardadeira. Colors and part names come from Models/baler-bot.luau.
-- 'torso' holds the chamber (BALER_BOX: x ±0.5, y 0.36 to 1.2, z -0.56 to 0.42, the face on the
-- front), the pickup in front, the flywheel on the right side (+X, from y 0.55 to 1.17, z ±0.31),
-- a patch on the left side and the knotter's needles and the twine spool on the lid. The eyes are
-- at (-0.25, 0.99) and (0.28, 1.02) on the face, the mouth from y 0.45 to 0.81 under a steel lip.
--
-- Approximations (Roblox has no triangles or extrusions, and every piece is a Part): the bunting's
-- triangular pennants are small diamonds hanging from the string, which is a 4-step tube; the
-- painted flames are a flat box body with three tongue boxes; the hat's frayed brim has 2 straw
-- blades per tuft (TS: 3); the monster's coil springs have 3 turns (TS: 4) and its original tires
-- are removed from the spin groups instead of hidden (same look, 36 fewer Parts); the bamboo pole
-- and the exhaust stacks are straight cylinders (TS tapers them by a few millimetres).

local baler = require(script.Parent.Parent["baler-bot"])
local C = baler.BALER_COLORS
local BALER_BOX = baler.BALER_BOX
local TOP, BACK, FRONT, W = BALER_BOX.top, BALER_BOX.back, BALER_BOX.front, BALER_BOX.width

-- PALETTE tokens used here (G.PALETTE is only reachable inside extras).
local SUPER_GOLD = 0xffb300
local LEAF_500 = 0x4caf50
local CARROT_500 = 0xff8a1f
local CREAM = 0xfff3d6

-- Enfardadeira Verde.
local SAGE = 0x5f8f4e
local SAGE_DARK = 0x3f6b35

-- Fardo Junino.
local HAT = 0xf0d68a
local HAT_BAND = 0x6b4a2b
local HAT_FRAY = 0xe3c770
local BAMBOO = 0xc8b26a
local FLAGS = { SUPER_GOLD, LEAF_500, 0xf06292, 0x9575cd, CARROT_500, CREAM }
local CHEEK = 0xf48fb1
local FRECKLE = 0x8d4f3a
local CHITA = { 0xf06292, SUPER_GOLD }
local STITCH = 0x4e342e

-- Fardo Monstro.
local MONSTER = 0x4a2a6b
local MONSTER_DARK = 0x2e1a45
local CHROME = 0xe3e9ec
local CHROME_DARK = 0x9fb0b8
local FIRE = CARROT_500
local FIRE_CORE = SUPER_GOLD
local BLACK_TIRE = 0x1e2224

local function jsRound(x)
	return math.floor(x + 0.5)
end

-- THREE.QuadraticBezierCurve3: getPoint(t) and getLength() (Three sums 200 divisions).
local function quadratic(G, p0, p1, p2)
	local function at(t)
		local k0, k1, k2 = (1 - t) * (1 - t), 2 * (1 - t) * t, t * t
		return G.v3(
			k0 * p0.x + k1 * p1.x + k2 * p2.x,
			k0 * p0.y + k1 * p1.y + k2 * p2.y,
			k0 * p0.z + k1 * p1.z + k2 * p2.z
		)
	end
	local length = 0
	local last = at(0)
	for i = 1, 200 do
		local p = at(i / 200)
		length += G.v3():subVectors(p, last):length()
		last = p
	end
	return at, length
end

-- A string of little triangular flags hanging from `from` to `to`, sagging `sag` in the middle.
local function bunting(G, from, to, sag, colorOffset)
	local g = G.group()
	local middle = from:clone():lerp(to, 0.5):add(G.v3(0, -sag * 2, 0))
	local getPoint, length = quadratic(G, from, middle, to)
	-- TS: TubeGeometry with 10 steps; 4 here.
	local STEPS = 4
	local points = {}
	for i = 0, STEPS do
		points[i + 1] = getPoint(i / STEPS)
	end
	g:add(G.part(G.tube(points, 0.01), HAT_BAND))
	local count = math.max(2, jsRound(length / 0.13))
	local across = math.atan2(-(to.z - from.z), to.x - from.x)
	local byColor = {}
	local order = {}
	for i = 1, count - 1 do
		local p = getPoint(i / count)
		-- TS: a 3-sided cylinder (a pennant pointing down, its top edge on the string); a small
		-- diamond with its top corner on the string here.
		local flag = G.box(0.07, 0.07, 0.012)
			:rotateZ(math.pi / 4)
			:translate(0, -0.05, 0)
			:rotateY(across)
			:translate(p.x, p.y, p.z)
		local color = FLAGS[(i + colorOffset) % #FLAGS + 1]
		if not byColor[color] then
			byColor[color] = {}
			table.insert(order, color)
		end
		table.insert(byColor[color], flag)
	end
	for _, color in order do
		g:add(G.part(G.merge(table.unpack(byColor[color])), color, { flat = true }))
	end
	return g
end

-- A square of chita (flowery cloth) sewn on with big stitches, facing +Z.
local function chitaPatch(G, color, width, height)
	local g = G.group()
	g:add(G.part(G.box(width, height, 0.02), color, { flat = true }))
	-- Little white flowers: a dot and four petals.
	local petals = {}
	for _, at in { { -0.05, 0.04 }, { 0.06, -0.04 } } do
		for k = 0, 3 do
			table.insert(
				petals,
				G.sphere(0.016):translate(
					at[1] + math.cos(k * 1.57) * 0.022,
					at[2] + math.sin(k * 1.57) * 0.022,
					0.012
				)
			)
		end
	end
	g:add(G.part(G.merge(table.unpack(petals)), CREAM))
	local stitches = {}
	for _, s in
		{
			{ -width / 2, 0.04, math.pi / 2 },
			{ -width / 2, -0.05, math.pi / 2 },
			{ width / 2, 0.03, math.pi / 2 },
			{ 0.03, height / 2, 0 },
			{ -0.06, -height / 2, 0 },
		}
	do
		table.insert(
			stitches,
			G.box(0.07, 0.016, 0.016):rotateZ(s[3] + 0.3):translate(s[1], s[2], 0.015)
		)
	end
	g:add(G.part(G.merge(table.unpack(stitches)), STITCH))
	return g
end

-- A painted flame: tongues licking back from the front. Facing +Z, front at x = 0, back toward +X,
-- 0.012 deep from z = 0 (TS: an extruded outline through these points:
-- (0,-.15) (.3,-.17) (.62,-.09) (.4,-.04) (.72,.02) (.42,.06) (.58,.15) (.28,.12) (.12,.17) (0,.12)).
-- Here: a box for the body and one box per tongue, from the body to the tongue's tip.
local function flameGeometry(G, scale)
	local DEPTH = 0.012
	local function slab(x0, y0, x1, y1, width)
		local dx, dy = (x1 - x0) * scale, (y1 - y0) * scale
		return G.box(math.sqrt(dx * dx + dy * dy), width * scale, DEPTH)
			:rotateZ(math.atan2(dy, dx))
			:translate((x0 + x1) / 2 * scale, (y0 + y1) / 2 * scale, DEPTH / 2)
	end
	return G.merge(
		slab(0, -0.01, 0.3, -0.01, 0.29), -- body
		slab(0.24, -0.11, 0.62, -0.09, 0.08), -- lower tongue
		slab(0.26, 0.0, 0.72, 0.02, 0.09), -- middle tongue
		slab(0.22, 0.12, 0.58, 0.15, 0.06) -- upper tongue
	)
end

return {
	-- A sage-green farm baler with cream wheels, fresh from the paint shop.
	["baler-green"] = {
		recolor = {
			[C.sheet] = SAGE,
			[C.sheetDark] = SAGE_DARK,
			[C.flywheel] = 0x34413a,
			[C.visor] = 0x34413a,
			[C.weight] = SUPER_GOLD,
		},
	},

	-- Festa junina: a frayed straw hat, bunting strung from a bamboo pole to the corners of the
	-- chamber, rosy cheeks with freckles and chita patches sewn on (the grass stem stays: he's ready).
	["baler-junino"] = {
		hide = { "needles", "spool" },
		extras = function(rig, G, P)
			local F = require(script.Parent.Parent["farm-parts"])(G, P)
			local torso = rig.node("torso")
			local hat = G.group("straw-hat")
			hat.position:set(0.04, TOP + 0.07, -0.06)
			hat.rotation:set(-0.06, 0, 0.13)
			hat:add(G.part(G.cylinder(0.44, 0.47, 0.035, 14), HAT, { flat = true }))
			hat:add(
				G.part(G.cylinder(0.19, 0.24, 0.24, 10):translate(0, 0.13, 0), HAT, { flat = true })
			)
			hat:add(
				G.part(
					G.cylinder(0.245, 0.245, 0.06, 10):translate(0, 0.04, 0),
					HAT_BAND,
					{ flat = true }
				)
			)
			-- The frayed brim: straw sticking out all around (2 blades per tuft; TS: 3).
			local fray = {}
			for i = 0, 8 do
				local a = (i / 9) * math.pi * 2 + 0.3
				local out = G.v3(math.sin(a), -0.15, math.cos(a))
				fray[i + 1] = F.pointAlong(F.strawGeometry(2, 0.1, 0.8, 0.016), out)
					:translate(math.sin(a) * 0.44, 0, math.cos(a) * 0.44)
			end
			hat:add(G.part(G.merge(table.unpack(fray)), HAT_FRAY))
			torso:add(hat)
			-- The bamboo pole behind and the bunting from its tip to the four corners of the lid.
			local tip = G.v3(0, TOP + 0.78, BACK + 0.08)
			torso:add(
				G.part(
					G.cylinder(0.033, 0.033, 0.8, 5):translate(0, TOP + 0.38, BACK + 0.08),
					BAMBOO,
					{ flat = true }
				)
			)
			for _, corner in
				{
					{ -W / 2 - 0.02, FRONT + 0.02, 0 },
					{ W / 2 + 0.02, FRONT + 0.02, 2 },
					{ -W / 2 - 0.02, BACK - 0.02, 4 },
					{ W / 2 + 0.02, BACK - 0.02, 1 },
				}
			do
				torso:add(bunting(G, tip, G.v3(corner[1], TOP + 0.02, corner[2]), 0.1, corner[3]))
			end
			-- Rosy cheeks and freckles beside the mouth.
			local face = rig.node("face")
			for _, side in { -1, 1 } do
				local cheek = G.part(G.cylinder(0.075, 0.075, 0.02, 10):rotateX(math.pi / 2), CHEEK)
				cheek.position:set(side * 0.43, 0.73, 0.012)
				face:add(cheek)
				local dots = {}
				for i, at in { { -0.025, 0.02 }, { 0.025, 0.025 }, { 0, -0.02 } } do
					dots[i] = G.sphere(0.012):translate(at[1], at[2], 0.02)
				end
				local freckles = G.part(G.merge(table.unpack(dots)), FRECKLE)
				freckles.position:copy(cheek.position)
				face:add(freckles)
			end
			-- Chita patches on the left side and on the back.
			local left = chitaPatch(G, CHITA[1], 0.26, 0.22)
			left.position:set(-W / 2 - 0.012, 0.55, 0.2)
			left.rotation:set(0, -math.pi / 2, -0.2)
			local back = chitaPatch(G, CHITA[2], 0.24, 0.2)
			back.position:set(0.25, 0.95, BACK - 0.012)
			back.rotation:set(0, math.pi, 0.25)
			torso:add(left, back)
		end,
	},

	-- A monster truck: lifted on giant tires and coil springs, purple paint with flames down the
	-- sides, chrome everywhere and two exhaust stacks spitting fire.
	["baler-monster"] = {
		hide = { "spool" },
		recolor = {
			[C.sheet] = MONSTER,
			[C.sheetDark] = MONSTER_DARK,
			[C.frame] = CHROME,
			[C.frameDark] = 0x2f2f35,
			[C.plate] = CHROME_DARK,
			[C.hub] = CHROME,
			[C.lens] = 0xffe14d,
			[C.housing] = CHROME,
			[C.visor] = 0x1a1a1a,
			[C.tire] = BLACK_TIRE,
			[C.flywheel] = 0x2f2f35,
			[C.weight] = FIRE_CORE,
		},
		extras = function(rig, G, P)
			local F = require(script.Parent.Parent["farm-parts"])(G, P)
			local torso = rig.node("torso")
			-- Lifted: the whole machine rides high over the axle.
			torso.position.y = 0.3
			local body = rig.node("body")
			for _, spec in { { "wheel-left", -1 }, { "wheel-right", 1 } } do
				local name, side = spec[1], spec[2]
				local wheel = rig.node(name)
				wheel.position:set(side * 0.86, 0.56, -0.16)
				local spin = rig.root:getObjectByName(name .. "-spin")
				if spin then
					-- TS hides the old tire; removing it looks the same and saves its Parts.
					for _, child in table.clone(spin.children) do
						spin:remove(child)
					end
					spin:add(
						F.tractorTire(
							0.56,
							0.42,
							{ tire = BLACK_TIRE, hub = CHROME, bolt = CHROME_DARK },
							12
						)
					)
				end
			end
			-- The axle, and fat coil springs up to the chassis.
			body:add(
				G.part(
					G.cylinder(0.06, 0.06, 1.5, 6):rotateZ(math.pi / 2):translate(0, 0.56, -0.16),
					CHROME_DARK,
					{ flat = true }
				)
			)
			local coils = {}
			for _, side in { -1, 1 } do
				for _, z in { 0.06, -0.38 } do
					-- 3 turns (TS: 4): one Part per helix step.
					table.insert(
						coils,
						P.coilGeometry(0.07, 0.2, 3, 0.022):translate(side * 0.36, 0.48, z)
					)
				end
			end
			body:add(G.part(G.merge(table.unpack(coils)), FIRE_CORE))
			-- Hot-rod flames on the hood, licking back from the front edge. TS applies the basis
			-- (x -> -Z, y -> -X, z -> +Y), which is rotateX(-90deg) then rotateY(90deg).
			local lid = rig.node("lid")
			for _, x in { -0.2, 0.2 } do
				local outer = flameGeometry(G, 0.95)
					:rotateX(-math.pi / 2)
					:rotateY(math.pi / 2)
					:translate(x, 0.026, 0.38)
				local inner = flameGeometry(G, 0.6)
					:rotateX(-math.pi / 2)
					:rotateY(math.pi / 2)
					:translate(x, 0.036, 0.35)
				lid:add(
					G.part(outer, FIRE, { flat = true }),
					G.part(inner, FIRE_CORE, { flat = true })
				)
			end
			-- Two chrome stacks at the back, fire out of the top.
			for _, side in { -1, 1 } do
				local stack = G.group()
				stack.position:set(side * 0.32, TOP, BACK + 0.12)
				stack.rotation.z = -side * 0.12
				stack:add(
					G.part(
						G.cylinder(0.06, 0.06, 0.5, 7):translate(0, 0.25, 0),
						CHROME,
						{ flat = true }
					)
				)
				stack:add(
					G.part(G.cone(0.075, 0.24, 6):translate(0, 0.62, 0), FIRE, { flat = true })
				)
				stack:add(
					G.part(G.cone(0.045, 0.14, 5):translate(0, 0.58, 0), FIRE_CORE, { flat = true })
				)
				torso:add(stack)
			end
		end,
	},
}
