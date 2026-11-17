--!nocheck
-- Port of packages/client/src/models/skins/tomato-kamikaze.ts
-- Skins of the Tomate Kamikaze. Colors and part names come from Models/tomato-kamikaze.luau.
-- The body ("torso", origin at its center) is a ball of radius 0.58 squashed to 1.05 x 0.92 x 1;
-- the face looks at +Z. Everything here hangs on the torso or the arms, so it squashes with the
-- run and disappears with the body when the tomato turns into sauce.

-- Colors of the original model.
local RED = 0xe53935
local RED_DARK = 0xb71c1c
local LEAF = 0x4caf50 -- PALETTE.leaf500
local LEAF_DARK = 0x2e7d32
local SAUCE = 0xd32f2f
-- Boots, and the fuse too.
local BOOT = 0x5d4037
local MOUTH = 0x3e0d0d

-- Ketchup red (the sauce's).
local KETCHUP = SAUCE
-- Green tomato: a yellowing stalk and a darker green for the sauce, so the puddle shows on the grass.
local STALK = 0xe6cf52
local STALK_DARK = 0xb39b2d
local GREEN_SAUCE = 0x388e3c

local BLACK = 0x1a1a1a -- PALETTE.outline
local WHITE = 0xffffff
local CREAM = 0xfff3d6 -- PALETTE.cream
local GOLD = 0xffb300 -- PALETTE.superGold
local CARROT = 0xff8a1f -- PALETTE.carrot500
local TOMATO = 0xff4d4d -- PALETTE.tomato500

local BODY_R = 0.58
local RX = BODY_R * 1.05
local RY = BODY_R * 0.92
local RZ = BODY_R

-- Point on the skin of the body at height `y`, `azimuth` radians around it
-- (0 = front, positive = toward +X, the side of "arm-right").
local function around(G, azimuth, y)
	local k = math.sqrt(math.max(0, 1 - (y / RY) ^ 2))
	return G.v3(math.sin(azimuth) * RX * k, y, math.cos(azimuth) * RZ * k)
end

-- Point on the front of the body at (x, y).
local function front(G, x, y)
	return G.v3(x, y, RZ * math.sqrt(math.max(0, 1 - (x / RX) ^ 2 - (y / RY) ^ 2)))
end

-- Puts `object` on the body at `point`, `lift` above the skin, with its +Z pointing out.
local function stick(G, object, point, lift)
	lift = lift or 0
	local normal = G.v3(point.x / RX ^ 2, point.y / RY ^ 2, point.z / RZ ^ 2):normalize()
	object.position:copy(point):addScaledVector(normal, lift)
	object:setRotationFromUnitVectors(G.v3(0, 0, 1), normal)
	return object
end

-- Where a point of the body's skin goes when what it is on leans `tilt` radians forward (front down, back up).
local function lean(G, point, tilt)
	local x, y, z = point.x / RX, point.y / RY, point.z / RZ
	local c, s = math.cos(tilt), math.sin(tilt)
	-- applyAxisAngle around +X.
	local y2 = y * c - z * s
	local z2 = y * s + z * c
	return G.v3(x * RX, y2 * RY, z2 * RZ)
end

-- Solid stand-in for a slice of SphereGeometry(BODY_R) between two heights (geometry space):
-- stacked cylinders following the sphere's radius. Its inside is hidden by the body anyway.
local function sphereSlice(G, yTop, yBottom, slices)
	local geos = {}
	for i = 0, slices - 1 do
		local y0 = yTop + (yBottom - yTop) * i / slices
		local y1 = yTop + (yBottom - yTop) * (i + 1) / slices
		local hi, lo = math.max(y0, y1), math.min(y0, y1)
		local rTop = math.sqrt(math.max(0, BODY_R * BODY_R - hi * hi))
		local rBottom = math.sqrt(math.max(0, BODY_R * BODY_R - lo * lo))
		-- Radius at the slice's own bulge (y closest to the equator), so it never dips under the skin.
		local ym = if hi * lo <= 0 then 0 else math.min(math.abs(hi), math.abs(lo))
		local rm = math.sqrt(math.max(0, BODY_R * BODY_R - ym * ym))
		if rTop >= rBottom then
			rTop = rm
		else
			rBottom = rm
		end
		-- Scene3 averages nearly straight cylinders: keep those at the widest radius instead.
		if math.abs(rTop - rBottom) <= 0.12 * math.max(rTop, rBottom) then
			rTop, rBottom = rm, rm
		end
		table.insert(geos, G.cylinder(rTop, rBottom, (hi - lo) * 1.02, 20):translate(0, (hi + lo) / 2, 0))
	end
	return G.merge(table.unpack(geos))
end

-- A band of the body's skin between two heights, `grow` times bigger so it sits over it.
-- `tilt` leans it forward (see `lean`).
-- TS slices a SphereGeometry by polar angle; here it is a stack of cylinders (sphereSlice).
local function band(G, color, top, bottom, grow, options)
	options = options or {}
	local geometry = sphereSlice(G, BODY_R * top / RY, BODY_R * bottom / RY, 4)
	geometry:rotateX(options.tilt or 0)
	local mesh = G.part(geometry, color)
	mesh.scale:set(1.05 * grow, 0.92 * grow, grow)
	return mesh
end

-- A flat round patch to lie on the body (eye holes, blush, logo, drips).
local function patch(G, color, radius, width, height)
	local mesh = G.part(G.sphere(radius), color)
	mesh.scale:set(width or 1, height or 1, 0.25)
	return mesh
end

-- Like `stick(patch).rotateZ(a)`: Scene3 can't post-multiply a quaternion, so the patch spins
-- inside a group that carries the stick() placement.
local function stickTurned(G, object, point, lift, angleZ)
	local holder = G.group()
	stick(G, holder, point, lift)
	object.rotation.z = angleZ
	holder:add(object)
	return holder
end

return {
	-- Green tomato: picked too early. The body takes the green of the leaves, the stalk goes yellow,
	-- the sauce is green, and one cheek is already ripening.
	["tomato-green"] = {
		recolor = { [RED] = LEAF, [RED_DARK] = LEAF_DARK, [LEAF] = STALK, [LEAF_DARK] = STALK_DARK, [SAUCE] = GREEN_SAUCE },
		extras = function(rig, G, _P)
			local blush = patch(G, CARROT, 0.12, 1.1, 0.9)
			rig.node("torso"):add(stick(G, blush, front(G, -0.4, -0.06), 0.005))
		end,
	},

	-- Lucha libre: golden mask with the face showing through the holes, champion's belt instead of the
	-- dynamite, taped wrists.
	["tomato-luchador"] = {
		hide = { "belt" },
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			-- Mask: a cap of the body's skin over the face, aimed a little up, with a cream hem.
			-- TS: SphereGeometry cap (thetaLength = angle). Scene3 has no partial spheres: the cap is
			-- an ellipsoid dome through the cap's rim and apex (its lower half sinks into the body),
			-- and the hem, which only shows as a rim around the mask, is a ring at the cap's edge.
			local function cap(color, angle, grow)
				local base = BODY_R * math.sin(angle)
				local h = BODY_R * (1 - math.cos(angle))
				local geometry = G.sphere(1):scale(base, h, base):translate(0, BODY_R * math.cos(angle), 0)
				geometry:rotateX(math.pi / 2 - 0.3)
				local mesh = G.part(geometry, color)
				mesh.scale:set(1.05 * grow, 0.92 * grow, grow)
				return mesh
			end
			local function hemRing(color, inner, outer, grow)
				local mid = (inner + outer) / 2
				local tube = BODY_R * (outer - inner) / 2 + 0.012
				local geometry = G.torus(BODY_R * math.sin(mid), tube, 4, 16):rotateX(math.pi / 2):translate(0, BODY_R * math.cos(mid), 0)
				geometry:rotateX(math.pi / 2 - 0.3)
				local mesh = G.part(geometry, color)
				mesh.scale:set(1.05 * grow, 0.92 * grow, grow)
				return mesh
			end
			local mask = cap(GOLD, 0.8, 1.035)
			local hem = hemRing(CREAM, 0.8, 0.86, 1.025)
			-- Holes: the tomato shows around the eyes, and the mouth is open.
			local holeLeft = stickTurned(G, patch(G, RED, 0.17, 1.15, 1.1), front(G, -0.2, 0.17), 0.012, 0.35)
			local holeRight = stickTurned(G, patch(G, RED, 0.19, 1.15, 1.1), front(G, 0.2, 0.18), 0.012, -0.35)
			local mouthHole = patch(G, MOUTH, 0.18, 1.3, 0.7)
			stick(G, mouthHole, front(G, 0, -0.13), 0.012)
			-- Emblem on the forehead.
			local emblem = G.part(G.octahedron(0.07), LEAF, { flat = true })
			emblem.scale:set(0.8, 1.3, 0.5)
			stick(G, emblem, front(G, 0, 0.41), 0.03)
			torso:add(hem, mask, holeLeft, holeRight, mouthHole, emblem)

			-- Champion's belt: black strap, a big golden plate with a gem hanging crooked, two side plates.
			local strap = band(G, BLACK, -0.29, -0.45, 1.03)
			local plate = G.part(G.cylinder(0.15, 0.15, 0.06, 8):rotateX(math.pi / 2), GOLD, { flat = true })
			plate.position:set(0, -0.4, 0.43)
			plate.rotation:set(0.6, 0, 0.12)
			local gem = G.part(G.octahedron(0.07), TOMATO, { flat = true })
			gem.scale.z = 0.6
			gem.position.z = 0.03
			plate:add(gem)
			torso:add(strap, plate)
			for _, side in { -1, 1 } do
				local sidePlate = G.part(G.box(0.15, 0.13, 0.04), GOLD, { flat = true })
				torso:add(stick(G, sidePlate, around(G, side * 0.9, -0.37), 0.04))
			end

			-- Taped wrists, just under the fists.
			for _, side in { -1, 1 } do
				local along = G.v3(side * 0.28, 0.3, 0.05)
				local wrist = G.part(G.cylinder(0.08, 0.08, 0.12, 8), CREAM)
				wrist.position:copy(along):multiplyScalar(0.62)
				wrist:setRotationFromUnitVectors(G.v3(0, 1, 0), along:normalize())
				rig.node(if side < 0 then "arm-left" else "arm-right"):add(wrist)
			end
		end,
	},

	-- Ketchup bottle mascot: a white label with a green stripe glued on crooked where the dynamite was
	-- (low under the mouth, high on the back, where the logo is), white gloves and legs, red boots
	-- (and fuse: a squirt), a squeeze spout on its back with a drop hanging, ketchup running over the label.
	["tomato-ketchup"] = {
		recolor = { [RED] = KETCHUP, [RED_DARK] = WHITE, [BOOT] = KETCHUP },
		hide = { "belt" },
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			local tilt = 0.3
			local label = band(G, WHITE, 0.02, -0.3, 1.045, { tilt = tilt })
			local stripe = band(G, LEAF, -0.19, -0.26, 1.06, { tilt = tilt })
			-- Logo: a little tomato.
			local logo = stick(G, patch(G, KETCHUP, 0.1, 1.1, 0.95), lean(G, around(G, math.pi, -0.06), tilt), 0.04)
			local logoLeaf = stick(G, patch(G, LEAF, 0.05, 1.7, 0.6), lean(G, around(G, math.pi, 0.03), tilt), 0.055)
			-- Plastic shine.
			local shine = stickTurned(G, patch(G, WHITE, 0.1, 0.55, 1.5), front(G, -0.36, 0.25), 0.004, -0.5)
			torso:add(label, stripe, logo, logoLeaf, shine)

			-- Spout behind the right arm, pointing up and back (well under the top of the head, which is
			-- for hats), with a drop hanging from the tip.
			local spout = G.group()
			local spoutAt = around(G, 2.2, 0.33)
			stick(G, spout, spoutAt, 0)
			local base = G.part(G.cylinder(0.15, 0.17, 0.1, 10), WHITE, { flat = true })
			base.rotation.x = math.pi / 2
			base.position.z = 0.03
			local nozzle = G.part(G.cylinder(0.035, 0.1, 0.26, 8), WHITE, { flat = true })
			nozzle.rotation.x = math.pi / 2
			nozzle.position.z = 0.2
			spout:add(base, nozzle)
			local drop = G.part(G.sphere(0.06), KETCHUP)
			drop.scale.y = 1.4
			-- spout.localToWorld((0, 0, 0.33)) with spout still unparented: its position plus 0.33
			-- along the normal its +Z was turned to.
			local normal = G.v3(spoutAt.x / RX ^ 2, spoutAt.y / RY ^ 2, spoutAt.z / RZ ^ 2):normalize()
			drop.position:copy(spout.position):addScaledVector(normal, 0.33)
			drop.position.y -= 0.07
			torso:add(spout, drop)

			-- Ketchup running over the label, under the right arm: a long drip with a fat end.
			local run = patch(G, KETCHUP, 0.05, 1, 2.6)
			local blob = patch(G, KETCHUP, 0.07, 1, 1.2)
			torso:add(stick(G, run, lean(G, around(G, 0.9, -0.08), tilt), 0.04), stick(G, blob, lean(G, around(G, 0.9, -0.2), tilt), 0.045))
		end,
	},
}
