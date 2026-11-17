--!nocheck
-- Port of packages/client/src/models/parts.ts: reusable face and body pieces.
return function(G)
	local P = {}
	local WHITE = 0xffffff
	local BLACK = G.PALETTE.outline

	-- Cartoon eye: white ball with a pupil, flattened toward the face.
	function P.eye(size, options)
		options = options or {}
		local white = G.part(G.sphere(size), options.iris or WHITE)
		white.scale.z = 0.65
		if options.squint then
			white.scale.y = 0.55
		end
		local pupil = G.part(G.sphere(size * (options.pupilScale or 0.48)), BLACK)
		pupil.position:set(0, -size * 0.05, size * 0.82)
		white:add(pupil)
		return white
	end

	-- Thick angled brow.
	function P.brow(width, tilt)
		local m = G.part(G.box(width, width * 0.22, 0.06), BLACK)
		m.rotation.z = tilt
		return m
	end

	-- Row of teeth: white bar with dark gaps.
	function P.teeth(width, height, gaps)
		local g = G.group()
		g:add(G.part(G.box(width, height, 0.07), WHITE))
		for i = 1, gaps do
			local gap = G.part(G.box(0.012, height, 0.08), BLACK)
			gap.position.x = -width / 2 + (width * i) / (gaps + 1)
			g:add(gap)
		end
		return g
	end

	-- Cylinder between two points (limbs, straps, hoses).
	function P.limb(from, to, radius, color)
		local dir = G.v3():subVectors(to, from)
		local m = G.part(G.cylinder(radius, radius, dir:length(), 6), color)
		m.position:copy(from):addScaledVector(dir, 0.5)
		m:setRotationFromUnitVectors(G.v3(0, 1, 0), dir:normalize())
		return m
	end

	-- Chunky boot with the toe pointing +Z.
	function P.boot(color, size)
		size = size or 1
		return G.part(G.box(0.24 * size, 0.18 * size, 0.36 * size), color, { flat = true })
	end

	-- Leg group pivoting at the hip; foot on y = -hipHeight.
	function P.leg(hipHeight, radius, color, bootColor, bootSize)
		bootSize = bootSize or 1
		local g = G.group()
		local shin = G.part(G.cylinder(radius, radius * 0.9, hipHeight - 0.12, 6), color)
		shin.position.y = -(hipHeight - 0.12) / 2
		g:add(shin)
		local b = P.boot(bootColor, bootSize)
		b.position:set(0, -hipHeight + 0.09 * bootSize, 0.05)
		g:add(b)
		return g
	end

	-- Ring of little stars that orbit a head while dizzy.
	function P.dizzyStars(radius)
		local g = G.group()
		for i = 0, 3 do
			local star = G.part(G.octahedron(0.09), G.PALETTE.superGold, { flat = true })
			local a = (i / 4) * math.pi * 2
			star.position:set(math.cos(a) * radius, 0, math.sin(a) * radius)
			g:add(star)
		end
		g.visible = false
		return g
	end

	-- A coil spring standing on y = 0, `height` tall (TubeGeometry along a helix). One Part per step:
	-- TS samples 9 steps per turn; 6 here (a hexagonal helix reads the same at game size).
	function P.coilGeometry(radius, height, turns, wire)
		local segments = math.max(3, math.floor(turns * 6 + 0.5))
		local points = {}
		for i = 0, segments do
			local t = i / segments
			local angle = t * turns * math.pi * 2
			points[i + 1] = G.v3(math.cos(angle) * radius, t * height, math.sin(angle) * radius)
		end
		return G.tube(points, wire)
	end

	return P
end
