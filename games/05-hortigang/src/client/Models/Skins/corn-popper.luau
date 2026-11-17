--!nocheck
-- Port of packages/client/src/models/skins/corn-popper.ts
-- Skins of the Milho Pipoqueiro. Colors and part names come from Models/corn-popper.luau.
-- Everything here is in the space of the "torso" group: the cob stands from y 0 to 1.35, the grin
-- is at y 0.75, the eyes at 0.93 and the goggles at 1.15, all facing +Z.

-- Colors of the original model.
local KERNEL = 0xffc928
local KERNEL_DARK = 0xe0a800
local HUSK = 0x7cb342
local HUSK_DARK = 0x558b2f -- also legs and arms
local STRIPE_RED = 0xe53935
local BOOT = 0x5d4037

local WHITE = 0xfafafa
local CREAM = 0xfff3d6 -- PALETTE.cream
local ORANGE = 0xff8a1f -- PALETTE.carrot500
local MINT = 0x7cfccf -- PALETTE.alienMint

-- Measures of the original cob.
local COB_HEIGHT = 1.35
local COB_R = 0.4
local KERNEL_ROWS = 9
local KERNELS_PER_ROW = 12

-- Scene3 parts are at least 0.02 thick.
local PANEL = 0.02

-- Radius of the cob (outer face of the kernels) at height y.
local function radiusAt(y)
	return COB_R * (0.8 + 0.12 * (y / COB_HEIGHT)) + 0.04
end

-- A point on the surface of the cob: `angle` 0 is the front (+Z), positive goes to the model's +X.
local function onCob(G, angle, y, out)
	out = out or 0
	return G.v3(math.sin(angle) * (radiusAt(y) + out), y, math.cos(angle) * (radiusAt(y) + out))
end

-- Several geometries of one color as a single mesh.
local function merged(G, geometries, color)
	return G.part(G.merge(table.unpack(geometries)), color)
end

-- Moves a geometry to its place inside a merged mesh (rotation is an XYZ Euler, like THREE.Euler).
local function placed(geometry, position, rx, ry, rz)
	return geometry:rotateZ(rz or 0):rotateY(ry or 0):rotateX(rx or 0):translate(position.x, position.y, position.z)
end

-- A whole piece of clothing around the cob from `bottom` to `top` (TS: closed CylinderGeometry).
-- Built as a stack of straight cylinders, each as wide as its wider end, so it never sinks under
-- the cob or a layer below it.
local function wallSolid(G, bottom, top, out, flare, slices)
	flare = flare or 0
	slices = slices or math.max(1, math.ceil((top - bottom) / 0.1))
	local rt = radiusAt(top) + out + flare
	local rb = radiusAt(bottom) + out
	local geos = {}
	for i = 0, slices - 1 do
		local t0, t1 = i / slices, (i + 1) / slices
		local r = math.max(rb + (rt - rb) * t0, rb + (rt - rb) * t1)
		local y0 = bottom + (top - bottom) * t0
		local y1 = bottom + (top - bottom) * t1
		table.insert(geos, G.cylinder(r, r, (y1 - y0) * 1.01, 16):translate(0, (y0 + y1) / 2, 0))
	end
	return G.merge(table.unpack(geos))
end

-- A strip of wall `width` radians wide centered on `angle` (TS: open partial CylinderGeometry).
-- A flat panel following the wall's slope, its inner face on the wall.
local function wallStrip(G, bottom, top, out, angle, width, flare)
	flare = flare or 0
	local rt = radiusAt(top) + out + flare
	local rb = radiusAt(bottom) + out
	local h = top - bottom
	local rm = (rt + rb) / 2
	local slant = math.sqrt(h * h + (rt - rb) * (rt - rb))
	local tilt = math.atan2(rt - rb, h)
	local chord = 2 * rm * math.sin(width / 2)
	return G.box(chord, slant, PANEL)
		:translate(0, 0, PANEL / 2)
		:rotateX(tilt)
		:translate(0, (top + bottom) / 2, rm)
		:rotateY(angle)
end

-- One kernel of the cob, a hair bigger so it covers the original one (same grid as the model).
local function kernel(G, row, k)
	local y = 0.12 + (row / (KERNEL_ROWS - 1)) * (COB_HEIGHT - 0.2)
	local angle = ((k + (row % 2) * 0.5) / KERNELS_PER_ROW) * math.pi * 2
	return placed(G.box(0.118, 0.128, 0.07), onCob(G, angle, y, -0.03), 0, angle, 0)
end

-- Where a husk leaf of the original ends (same math as the model), a bit short of the very tip.
local function huskTip(G, angle, tilt)
	local base = G.v3(math.sin(angle) * COB_R * 0.8, 0.1, math.cos(angle) * COB_R * 0.8)
	-- (0, 0.93, 0).applyEuler(XYZ(cos(angle) * tilt, 0, -sin(angle) * tilt)): Z first, then X.
	local bx, bz = math.cos(angle) * tilt, -math.sin(angle) * tilt
	local x = -0.93 * math.sin(bz)
	local y = 0.93 * math.cos(bz)
	local up = G.v3(x, y * math.cos(bx), y * math.sin(bx))
	return base:add(up)
end

-- QuadraticBezierCurve3 point and tangent (parameter t, like curve.getPoint / getTangent).
local function bezier(G, p0, p1, p2, t)
	local u = 1 - t
	return G.v3(
		u * u * p0.x + 2 * u * t * p1.x + t * t * p2.x,
		u * u * p0.y + 2 * u * t * p1.y + t * t * p2.y,
		u * u * p0.z + 2 * u * t * p1.z + t * t * p2.z
	)
end
local function bezierTangent(G, p0, p1, p2, t)
	local u = 1 - t
	return G.v3(
		2 * u * (p1.x - p0.x) + 2 * t * (p2.x - p1.x),
		2 * u * (p1.y - p0.y) + 2 * t * (p2.y - p1.y),
		2 * u * (p1.z - p0.z) + 2 * t * (p2.z - p1.z)
	):normalize()
end

-- TS flag: CylinderGeometry(0.13, 0.13, 0.02, 3).rotateX(PI/2).translate(0, -0.068, 0).scale(1, 1.3, 1),
-- a flat triangle pointing down hanging by its top edge. Scene3 has no prisms: three strips that
-- narrow toward the tip.
local function flagGeometry(G)
	local yTop = (0.065 - 0.068) * 1.3
	local yTip = (-0.13 - 0.068) * 1.3
	local topWidth = 2 * 0.13 * math.sin(math.pi / 3)
	local strips = 3
	local h = (yTop - yTip) / strips
	local geos = {}
	for i = 0, strips - 1 do
		local w = topWidth * (1 - (i + 0.5) / strips)
		table.insert(geos, G.box(w, h * 1.02, PANEL):translate(0, yTop - h * (i + 0.5), 0))
	end
	return G.merge(table.unpack(geos))
end

local GOGGLES = { "goggle-strap", "goggle-rim-left", "goggle-rim-right", "goggle-lens-left", "goggle-lens-right" }

return {
	-- Heirloom corn: wine-dark cob with a few kernels of other colors, dry straw husk.
	["corn-rainbow"] = {
		recolor = { [KERNEL] = 0x8a2a52, [KERNEL_DARK] = 0x561635, [HUSK] = 0xe8dca0, [HUSK_DARK] = 0xc4b06e },
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			local speckles = {
				{ KERNEL, { { 1, 10 }, { 3, 3 }, { 6, 8 }, { 8, 2 }, { 5, 5 } } },
				{ CREAM, { { 2, 2 }, { 7, 4 }, { 4, 9 }, { 0, 6 }, { 8, 10 } } },
				{ ORANGE, { { 5, 2 }, { 2, 8 }, { 7, 10 }, { 1, 5 }, { 3, 11 } } },
			}
			for _, speckle in speckles do
				local geos = {}
				for _, rk in speckle[2] do
					table.insert(geos, kernel(G, rk[1], rk[2]))
				end
				torso:add(merged(G, geos, speckle[1]))
			end
		end,
	},

	-- Movie popcorn: the cob sits in a striped bucket (the husk is its torn paper), cardboard 3D glasses.
	["corn-cinema"] = {
		recolor = { [HUSK] = 0xf4511e, [HUSK_DARK] = WHITE, [STRIPE_RED] = 0xf4511e },
		hide = table.clone(GOGGLES),
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			-- Bucket: white cup, wider at the mouth, with red-orange vertical stripes.
			local bottom = -0.05
			local top = 0.56
			local flare = 0.04
			local bucket = G.part(wallSolid(G, bottom, top, 0.02, flare, 6), WHITE)
			-- TS puts the stripes at out 0.027; the stepped bucket reaches out to ~0.03.
			local stripeGeos = {}
			for i = 0, 5 do
				table.insert(stripeGeos, wallStrip(G, bottom + 0.01, top, 0.031, (i / 6) * math.pi * 2, math.pi / 6, flare))
			end
			local stripes = merged(G, stripeGeos, 0xf4511e)
			local rim = G.part(G.torus(radiusAt(top) + flare + 0.025, 0.03, 6, 18), WHITE)
			rim.rotation.x = math.pi / 2
			rim.position.y = top
			torso:add(bucket, stripes, rim)
			-- Popcorn spilling over the rim.
			for _, entry in { { -1.75, 0.1 }, { 2.3, 0.11 }, { -2.75, 0.085 } } do
				local angle, size = entry[1], entry[2]
				local pop = G.part(G.icosahedron(size), CREAM, { flat = true })
				pop.position:copy(onCob(G, angle, top + 0.05, flare + 0.01))
				pop.rotation:set(angle, angle * 2, 0)
				torso:add(pop)
			end
			-- 3D glasses: flat cardboard, one cyan lens and one magenta, a little crooked.
			local glasses = G.group()
			glasses.position:set(0, 1.14, radiusAt(1.14) + 0.04)
			local frame = G.part(G.box(0.56, 0.21, 0.035), WHITE, { flat = true })
			local lensLeft = G.part(G.box(0.2, 0.13, 0.045), 0x18d6e8)
			lensLeft.position.x = -0.14
			local lensRight = G.part(G.box(0.2, 0.13, 0.045), 0xf032c8)
			lensRight.position.x = 0.14
			local arms = merged(G, {
				placed(G.box(0.03, 0.06, 0.3), G.v3(-0.28, 0.03, -0.14)),
				placed(G.box(0.03, 0.06, 0.3), G.v3(0.28, 0.03, -0.14)),
			}, WHITE)
			glasses:add(frame, lensLeft, lensRight, arms)
			glasses.rotation.z = -0.07
			torso:add(glasses)
		end,
	},

	-- Festa junina: plaid shirt with a patch, neckerchief, painted mustache and freckles, bunting strung between the husk leaves.
	["corn-junino"] = {
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			-- Plaid shirt on the lower half of the cob.
			local bottom = -0.03
			local top = 0.6
			local shirt = G.part(wallSolid(G, bottom, top, 0.025, 0, 6), 0xab47bc)
			local columnGeos = {}
			for i = 0, 7 do
				table.insert(columnGeos, wallStrip(G, bottom + 0.01, top - 0.01, 0.032, ((i + 0.5) / 8) * math.pi * 2, 0.22))
			end
			local columns = merged(G, columnGeos, 0x6a1b9a)
			-- TS: bands at out 0.04 over zero-thickness columns; the columns here are panels 0.02
			-- thick, so the bands sit a bit further out to stay on top.
			local bands = merged(G, {
				wallSolid(G, 0.14, 0.14 + 0.055, 0.058, 0, 1),
				wallSolid(G, 0.4, 0.4 + 0.055, 0.058, 0, 1),
			}, CREAM)
			local patch = G.part(G.box(0.15, 0.14, 0.02), MINT, { flat = true })
			-- TS out 0.04; pushed out to clear the 0.02-thick columns.
			patch.position:copy(onCob(G, 1.75, 0.27, 0.07))
			patch.rotation:set(0, 1.75, 0.25)
			-- Neckerchief: a roll around the neck and the corner hanging at the front.
			local scarf = G.part(G.torus(radiusAt(0.64) + 0.025, 0.042, 5, 16), ORANGE, { flat = true })
			scarf.rotation.x = math.pi / 2
			scarf.position.y = 0.64
			-- TS: 3-sided cone (a flat triangle once squashed); Scene3 cones are round.
			local corner = G.part(G.cone(0.14, 0.24, 3), ORANGE, { flat = true })
			corner.scale.z = 0.35
			corner.position:copy(onCob(G, -0.45, 0.5, 0.06))
			corner.rotation:set(math.pi, -0.45, 0.15)
			torso:add(shirt, columns, bands, patch, scarf, corner)

			-- Face paint: curly mustache, freckles and rosy cheeks.
			local paint = {}
			for _, side in { -1, 1 } do
				table.insert(paint, placed(G.torus(0.045, 0.017, 5, 8, math.pi), G.v3(side * 0.048, 0.85, radiusAt(0.84) + 0.035), 0, 0, math.pi))
				for _, ay in { { 0.6, 0.86 }, { 0.74, 0.8 }, { 0.52, 0.76 } } do
					table.insert(paint, placed(G.sphere(0.02), onCob(G, side * ay[1], ay[2], 0.012)))
				end
			end
			local blushGeos = {}
			for _, side in { -1, 1 } do
				table.insert(blushGeos, placed(G.sphere(0.085):scale(1, 0.85, 0.12), onCob(G, side * 0.63, 0.81, 0.002), 0, side * 0.63, 0))
			end
			local blush = merged(G, blushGeos, 0xff8a80)
			torso:add(merged(G, paint, BOOT), blush)

			-- Bunting: a string from leaf tip to leaf tip around the sides and the back, with little flags.
			local tips = { huskTip(G, -0.9, 0.5), huskTip(G, -2.5, 0.45), huskTip(G, 2.6, 0.4), huskTip(G, 0.9, 0.55) }
			local strings = {}
			local flagColors = { 0xec407a, MINT, ORANGE }
			local flags = { {}, {}, {} }
			local n = 0
			for i = 1, #tips - 1 do
				local from = tips[i]
				local to = tips[i + 1]
				-- The string sags and bows away from the cob; at the back it has to go around the canister.
				local sag = from:clone():lerp(to, 0.5)
				local away = G.v3(sag.x, 0, sag.z):normalize()
				sag:addScaledVector(away, if i == 2 then 0.5 else 0.12) -- TS i === 1 (0-based)
				sag.y -= 0.22
				-- TubeGeometry(curve, 6, 0.016, 4): sample the curve at 7 points.
				local points = {}
				for s = 0, 6 do
					table.insert(points, bezier(G, from, sag, to, s / 6))
				end
				table.insert(strings, G.tube(points, 0.016))
				for _, t in { 0.2, 0.5, 0.8 } do
					local tangent = bezierTangent(G, from, sag, to, t)
					-- Triangle pointing down, hanging by its top edge, twisted so it shows from the front and from the side.
					local twist = math.atan2(-tangent.z, tangent.x) + (if n % 2 ~= 0 then 0.9 else -0.9)
					table.insert(flags[n % #flagColors + 1], placed(flagGeometry(G), bezier(G, from, sag, to, t), 0, twist, 0))
					n += 1
				end
			end
			torso:add(merged(G, strings, BOOT))
			for i, geometries in flags do
				torso:add(merged(G, geometries, flagColors[i]))
			end
		end,
	},
}
