--!nocheck
-- Blocky toy pieces shared by the farm-machine robots (docs/ART-STYLE.md): Enfardadeira
-- (baler-bot), Irrigador (sprinkler-bot), Colheitadeira (harvester-bot), Semeadeira (seeder-bot)
-- and their skins. farm-parts.luau (the round pieces of the first port) is left as it was.
--
--   local S = require(script.Parent["style-farm"])(G, P)          -- from a model
--   local S = require(script.Parent.Parent["style-farm"])(G, P)   -- from a skin
--
-- Every piece takes its colors from the caller, so each model keeps one hex per role for the skins.
return function(G, _P)
	local S = {}

	-- A chunky tractor tire on an axle along X, centered on its origin: a fat tire, `lugs` square
	-- tread blocks around it (one merged mesh, one Part each) and a hub cap sticking out of both
	-- faces. Spin the returned group around X to roll. 2 + lugs Parts.
	function S.tire(radius, width, tireColor, hubColor, lugs)
		local g = G.group()
		local inner = radius * 0.86
		g:add(G.part(G.cylinder(inner, inner, width, 12):rotateZ(math.pi / 2), tireColor))
		lugs = lugs or 0
		if lugs > 0 then
			local geos = {}
			for i = 0, lugs - 1 do
				geos[i + 1] = G.box(width * 1.02, (radius - inner) * 2, radius * 0.42)
					:translate(0, inner, 0)
					:rotateX((i / lugs) * math.pi * 2)
			end
			g:add(G.part(G.merge(table.unpack(geos)), tireColor, { flat = true }))
		end
		g:add(
			G.part(
				G.cylinder(radius * 0.5, radius * 0.5, width * 1.16, 8):rotateZ(math.pi / 2),
				hubColor
			)
		)
		return g
	end

	-- A square bale of hay centered on its origin with two bands of twine around it (3 Parts).
	function S.hayBale(width, height, depth, hayColor, twineColor)
		local g = G.group()
		g:add(G.part(G.box(width, height, depth), hayColor, { flat = true }))
		local bands = {}
		for i, side in { -1, 1 } do
			bands[i] = G.box(0.06, height + 0.03, depth + 0.03):translate(side * width * 0.26, 0, 0)
		end
		g:add(G.part(G.merge(table.unpack(bands)), twineColor, { flat = true }))
		return g
	end

	-- A tuft of straw: `blades` flat sticks fanned over the XY plane from the origin, pointing +Y.
	-- Returns a geometry (one Part per blade); turn it with rotateX/Z before placing it.
	function S.strawGeometry(blades, length, spread)
		local geos = {}
		for i = 0, blades - 1 do
			local u = if blades > 1 then i / (blades - 1) - 0.5 else 0
			local l = length * (0.8 + 0.2 * math.cos(i * 2.3))
			geos[i + 1] = G.box(0.045, l, 0.03):translate(0, l / 2, 0):rotateZ(u * spread)
		end
		return G.merge(table.unpack(geos))
	end

	-- A drop of water as a blocky diamond (1 Part), centered on its origin.
	function S.dropGeometry(size)
		return G.box(size, size, size * 0.8):rotateZ(math.pi / 4):scale(1, 1.25, 1)
	end

	return S
end
