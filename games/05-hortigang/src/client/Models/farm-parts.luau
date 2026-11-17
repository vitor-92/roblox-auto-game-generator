--!nocheck
-- Port of packages/client/src/models/farm-parts.ts
--
-- Pieces shared by the farm-machine robots (Enfardadeira, Irrigador, Colheitadeira, Semeadeira):
-- lugged tractor tires, headlight eyes, bolt heads and tufts of straw. Every piece takes its colors
-- from the model that uses it, so each model keeps one hex per logical part for the skins.
--
--   local F = require(script.Parent["farm-parts"])(G, P)   -- from a model
--   local F = require(script.Parent.Parent["farm-parts"])(G, P)   -- from a skin
--
-- Part budget (Roblox mobile): every piece of a merged geometry is one Part, so the tire draws one
-- lug per tread position (alternating sides) instead of a chevron pair, and three bolts per hub face
-- instead of five; straw blades are straight thin cylinders (a tapered one would be two Parts).
return function(G, P)
	local F = {}
	local TURN = math.pi * 2

	-- Like Quaternion.setFromUnitVectors(UP, dir) as a CFrame rotation.
	local function rotationFromUp(dir)
		local f = Vector3.yAxis
		local t = Vector3.new(dir.x, dir.y, dir.z).Unit
		local axis = f:Cross(t)
		local dot = math.clamp(f:Dot(t), -1, 1)
		if axis.Magnitude < 1e-6 then
			return if dot > 0 then CFrame.new() else CFrame.Angles(math.pi, 0, 0)
		end
		return CFrame.fromAxisAngle(axis.Unit, math.acos(dot))
	end

	-- geometry.applyQuaternion(q): rotates every piece about the geometry's origin.
	local function applyRotation(geo, rot)
		for _, p in geo.pieces do
			p.cf = rot * p.cf
		end
		return geo
	end

	-- Rotates a geometry built along +Y so its +Y points along `direction` (a G.v3).
	function F.pointAlong(geometry, direction)
		return applyRotation(geometry, rotationFromUp(direction))
	end

	-- Bolt heads (little hexagonal studs) at `points` ({x, y, z} triples), all facing `normal`. One
	-- merged mesh (one Part per bolt).
	function F.bolts(points, color, normal, size)
		normal = normal or G.v3(0, 0, 1)
		size = size or 0.035
		local turn = rotationFromUp(normal)
		local geos = {}
		for i, pt in points do
			geos[i] =
				applyRotation(G.cylinder(size, size, 0.035, 6), turn):translate(pt[1], pt[2], pt[3])
		end
		return G.part(G.merge(table.unpack(geos)), color, { outline = false })
	end

	-- A tractor tire on an axle along X, centered on its origin: a fat tire with lugs and a hub with
	-- bolts. Returns the group (spin it around X to roll).
	function F.tractorTire(radius, width, colors, lugs)
		lugs = lugs or 10
		local g = G.group()
		local inner = radius * 0.86
		g:add(
			G.part(
				G.cylinder(inner, inner, width, 12):rotateZ(math.pi / 2),
				colors.tire,
				{ flat = true }
			)
		)
		-- Lugs: half-width blocks on alternating sides all around the tread (TS: a chevron pair per
		-- position; one block per position here keeps the Part count down).
		local depth = radius - inner
		local lugGeos = {}
		for i = 0, lugs - 1 do
			local side = if i % 2 == 1 then 1 else -1
			local angle = (i / lugs) * TURN
			lugGeos[i + 1] = G.box(width * 0.56, depth * 1.6, radius * 0.32)
				:rotateY(side * 0.35)
				:translate(side * width * 0.22, inner + depth * 0.3, 0)
				:rotateX(angle)
		end
		g:add(G.part(G.merge(table.unpack(lugGeos)), colors.tire, { flat = true }))
		-- The hub sticks out on both faces, with a ring of bolts on each.
		local hub = G.part(
			G.cylinder(radius * 0.48, radius * 0.52, width * 1.12, 8):rotateZ(math.pi / 2),
			colors.hub,
			{ flat = true }
		)
		g:add(hub)
		for _, side in { -1, 1 } do
			local ring = {}
			for i = 0, 2 do
				local a = (i / 3) * TURN
				ring[i + 1] =
					{ side * width * 0.57, math.cos(a) * radius * 0.3, math.sin(a) * radius * 0.3 }
			end
			g:add(F.bolts(ring, colors.bolt, G.v3(side, 0, 0), radius * 0.07))
		end
		return g
	end

	-- A headlight for an eye, looking down +Z: a deep steel housing and a big glass eye in it.
	-- Returns the group (place it on the face) and the eye ball (scale it to squint or stare).
	function F.headlight(size, colors)
		local group = G.group()
		local housing = G.part(
			G.cylinder(size * 1.22, size * 1.34, 0.16, 10):rotateX(math.pi / 2),
			colors.housing,
			{ flat = true }
		)
		housing.position.z = 0.06
		local ball = P.eye(size, { iris = colors.lens, pupilScale = 0.5 })
		ball.position.z = 0.13
		group:add(housing, ball)
		return { group = group, ball = ball }
	end

	-- A tuft of straw: thin blades fanned out along +Y, spread over the XY plane.
	function F.strawGeometry(blades, length, spread, thickness)
		blades = blades or 5
		length = length or 0.2
		spread = spread or 1.1
		thickness = thickness or 0.022
		local geos = {}
		for i = 0, blades - 1 do
			local u = if blades > 1 then i / (blades - 1) - 0.5 else 0
			local l = length * (0.75 + 0.25 * math.cos(i * 2.3))
			-- TS: tapered from `thickness` to 40% of it; straight at the mean width here (one Part).
			geos[i + 1] = G.cylinder(thickness * 0.7, thickness * 0.7, l, 3)
				:translate(0, l / 2, 0)
				:rotateZ(u * spread)
				:rotateX(math.sin(i * 1.7) * 0.3)
		end
		return G.merge(table.unpack(geos))
	end

	return F
end
