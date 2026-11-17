--!nocheck
-- Port of packages/sim/src/arena.ts
-- Arena layouts and static collision: obstacles (hay bales, crates) and bushes (giant lettuces).
--
-- Obstacle = { kind = 'hay' | 'crate', x, y, w, h }   (axis-aligned box centered on (x, y))
-- Bush / Circle = { pos = Vec2, radius }
-- ArenaLayout = { id, name, width, height, obstacles, bushes, spawns = { blue, red },
--   hill?, bins?, compostSpawn?, goalHalfWidth?, plow?, harvest? }
return function(S)
	local vec2 = S.vec2

	-- Mirrors a list of points/boxes to the red half (negate y) and adds both.
	local function mirrored(items, flip)
		local out = table.clone(items)
		for _, item in items do
			table.insert(out, flip(item))
		end
		return out
	end

	local function flipBox(o)
		local t = table.clone(o)
		t.x = -o.x
		t.y = -o.y
		return t
	end

	local function flipBush(b)
		local t = table.clone(b)
		t.pos = vec2(-b.pos.x, -b.pos.y)
		return t
	end

	-- The standard arena (design doc 6.1): 28 x 36, point-symmetric so neither team has an edge.
	S.HORTA_ARENA = {
		id = "horta",
		name = "Horta Central",
		width = 28,
		height = 36,
		obstacles = mirrored({
			{ kind = "hay", x = -6, y = 6, w = 3.2, h = 1.2 },
			{ kind = "hay", x = 6, y = 6, w = 3.2, h = 1.2 },
			{ kind = "crate", x = 0, y = 11, w = 4, h = 1.2 },
			{ kind = "crate", x = -10, y = 1.5, w = 1.2, h = 4 },
			{ kind = "hay", x = -2.5, y = 2.2, w = 1.6, h = 1.6 },
		}, flipBox),
		bushes = mirrored({
			{ pos = vec2(-9, 10), radius = 2.2 },
			{ pos = vec2(9, 12), radius = 2 },
			{ pos = vec2(5, 2), radius = 1.8 },
			{ pos = vec2(-11.5, -5), radius = 1.8 },
		}, flipBush),
		spawns = {
			blue = { vec2(0, 15.5), vec2(-4, 14.5), vec2(4, 14.5) },
			red = { vec2(0, -15.5), vec2(4, -14.5), vec2(-4, -14.5) },
		},
	}

	-- Rei da Horta: hay walls ring the central plot with four gaps; lettuces flank the approaches.
	S.COLINA_ARENA = {
		id = "colina",
		name = "Colina da Horta",
		width = 28,
		height = 36,
		obstacles = mirrored({
			{ kind = "hay", x = -5.2, y = 2.6, w = 1.2, h = 3.2 },
			{ kind = "hay", x = 2.6, y = 5.2, w = 3.2, h = 1.2 },
			{ kind = "crate", x = 0, y = 10.5, w = 4, h = 1.2 },
			{ kind = "hay", x = -9.5, y = 9, w = 3, h = 1.2 },
			{ kind = "crate", x = 10, y = 4, w = 1.2, h = 3 },
		}, flipBox),
		bushes = mirrored({
			{ pos = vec2(-9.5, 3), radius = 2 },
			{ pos = vec2(6.5, 11), radius = 1.9 },
			{ pos = vec2(-4.5, 13), radius = 1.6 },
		}, flipBush),
		spawns = S.HORTA_ARENA.spawns,
		hill = { pos = vec2(0, 0), radius = 3.2 },
	}

	-- Caca ao Adubo: compost appears in the middle; each team's bin sits in front of its spawn.
	S.COMPOSTEIRA_ARENA = {
		id = "composteira",
		name = "Composteira",
		width = 28,
		height = 36,
		obstacles = mirrored({
			{ kind = "crate", x = -4.6, y = 1.2, w = 1.2, h = 3.4 },
			{ kind = "hay", x = 5.5, y = 6.5, w = 3.2, h = 1.2 },
			{ kind = "hay", x = -5.5, y = 9.5, w = 3.2, h = 1.2 },
			{ kind = "crate", x = 10.5, y = 12, w = 1.2, h = 3 },
		}, flipBox),
		bushes = mirrored({
			{ pos = vec2(-10.5, 2), radius = 2.2 },
			{ pos = vec2(9.5, 1), radius = 1.8 },
			{ pos = vec2(0, 7.5), radius = 1.6 },
		}, flipBush),
		spawns = {
			blue = { vec2(0, 16.6), vec2(-4.5, 15.2), vec2(4.5, 15.2) },
			red = { vec2(0, -16.6), vec2(4.5, -15.2), vec2(-4.5, -15.2) },
		},
		bins = { blue = { pos = vec2(0, 13.2), radius = 1.7 }, red = { pos = vec2(0, -13.2), radius = 1.7 } },
		compostSpawn = { pos = vec2(0, 0), radius = 3.6 },
	}

	-- Melancia de Futebol: an open pitch with goals on both end lines and a few hay bales to bank shots off.
	S.CAMPINHO_ARENA = {
		id = "campinho",
		name = "Campinho",
		width = 28,
		height = 36,
		obstacles = mirrored({
			{ kind = "hay", x = -7, y = 7, w = 3, h = 1.2 },
			{ kind = "hay", x = 7, y = 7, w = 3, h = 1.2 },
			{ kind = "crate", x = -11, y = 13.5, w = 1.2, h = 2.6 },
			{ kind = "crate", x = 11, y = 13.5, w = 1.2, h = 2.6 },
		}, flipBox),
		bushes = mirrored({ { pos = vec2(-10.5, 0.5), radius = 1.9 } }, flipBush),
		spawns = {
			blue = { vec2(0, 12), vec2(-5, 11), vec2(5, 11) },
			red = { vec2(0, -12), vec2(5, -11), vec2(-5, -11) },
		},
		goalHalfWidth = 4.5,
	}

	-- Batata Quente: a figure-eight of paths around the center, crates to break line of sight.
	S.BATATAL_ARENA = {
		id = "batatal",
		name = "Batatal",
		width = 28,
		height = 36,
		obstacles = mirrored({
			{ kind = "crate", x = -6, y = 4, w = 1.4, h = 1.4 },
			{ kind = "crate", x = 3, y = 2.6, w = 1.2, h = 1.2 },
			{ kind = "crate", x = 6.5, y = 9, w = 1.4, h = 1.4 },
			{ kind = "hay", x = -3.5, y = 11, w = 3, h = 1.2 },
			{ kind = "hay", x = -11, y = 13, w = 1.2, h = 3 },
		}, flipBox),
		bushes = mirrored({
			{ pos = vec2(-8.5, 7.5), radius = 2 },
			{ pos = vec2(9, 3), radius = 1.8 },
			{ pos = vec2(3.5, 13), radius = 1.6 },
		}, flipBush),
		spawns = S.HORTA_ARENA.spawns,
	}

	-- Point on the Salada Mista spawn ring (an ellipse that fits the arena).
	local function ring(degrees)
		local a = (degrees * math.pi) / 180
		return vec2(S.round(math.cos(a) * 9.5 * 100) / 100, S.round(math.sin(a) * 12.5 * 100) / 100)
	end

	-- Salada Mista: a round plowed field, crates in a ring, a lettuce in the middle. Six spawns around the edge.
	local saladeiraBushes = { { pos = vec2(0, 0), radius = 1.6 } }
	for _, b in mirrored({ { pos = vec2(10.5, 0), radius = 1.6 } }, flipBush) do
		table.insert(saladeiraBushes, b)
	end
	S.SALADEIRA_ARENA = {
		id = "saladeira",
		name = "Saladeira",
		width = 28,
		height = 36,
		obstacles = mirrored({
			{ kind = "crate", x = 6.5, y = 4.5, w = 1.4, h = 1.4 },
			{ kind = "crate", x = 0, y = 9, w = 1.4, h = 1.4 },
			{ kind = "crate", x = -6.5, y = 4.5, w = 1.4, h = 1.4 },
			{ kind = "hay", x = -10, y = 15.5, w = 3, h = 1.2 },
			{ kind = "hay", x = 10, y = 15.5, w = 3, h = 1.2 },
		}, flipBox),
		bushes = saladeiraBushes,
		-- Interleaved around the ring; teams only matter for colors in free-for-all.
		spawns = { blue = { ring(90), ring(210), ring(330) }, red = { ring(270), ring(30), ring(150) } },
		plow = { center = vec2(0, 0), startRadius = 23, endRadius = 3.5 },
	}

	-- Colheita (MOBA): taller map, a lane on each side with one scarecrow per team,
	-- a jungle of crates and lettuces in the middle, the Horta Mae at each end.
	local COLHEITA_LANE = { vec2(-3.5, 20), vec2(-9.5, 15.5), vec2(-9.5, -15.5), vec2(-3.5, -20), vec2(0, -23.3) }
	S.COLHEITA_ARENA = {
		id = "colheita",
		name = "Colheita",
		width = 30,
		height = 52,
		obstacles = mirrored({
			{ kind = "hay", x = -4, y = 6, w = 3, h = 1.2 },
			{ kind = "crate", x = 4.5, y = 9.5, w = 1.2, h = 2.4 },
			{ kind = "crate", x = -5.5, y = 17, w = 1.4, h = 1.4 },
			{ kind = "crate", x = 13.4, y = 4, w = 1.2, h = 2.6 },
			{ kind = "hay", x = -13.4, y = 9, w = 1.2, h = 2.6 },
			{ kind = "hay", x = 1.5, y = 1.8, w = 1.6, h = 1.6 },
		}, flipBox),
		bushes = mirrored({
			{ pos = vec2(-3, 2.5), radius = 1.8 },
			{ pos = vec2(5, 4.5), radius = 1.6 },
			{ pos = vec2(-6, 11.5), radius = 1.7 },
			{ pos = vec2(12.6, 19), radius = 1.6 },
		}, flipBush),
		spawns = {
			blue = { vec2(0, 19.6), vec2(-3.4, 21.4), vec2(3.4, 21.4) },
			red = { vec2(0, -19.6), vec2(3.4, -21.4), vec2(-3.4, -21.4) },
		},
		harvest = {
			bases = { blue = vec2(0, 23.3), red = vec2(0, -23.3) },
			towers = { blue = { vec2(-9.5, 13), vec2(9.5, 13) }, red = { vec2(9.5, -13), vec2(-9.5, -13) } },
			-- Blue's lanes toward the red base; red walks the point-mirrored copies.
			lanes = {
				COLHEITA_LANE,
				S.map(COLHEITA_LANE, function(p)
					return vec2(-p.x, p.y)
				end),
			},
			-- Jungle between the lanes: worms and crows on each half (point-mirrored), the Slug Queen in the middle.
			camps = {
				{ kind = "worm", pos = vec2(-2, 9.5) },
				{ kind = "worm", pos = vec2(2, -9.5) },
				{ kind = "crow", pos = vec2(3.5, 13.5) },
				{ kind = "crow", pos = vec2(-3.5, -13.5) },
				{ kind = "slug-queen", pos = vec2(0, 0) },
			},
		},
	}

	S.LAYOUTS = {
		horta = S.HORTA_ARENA,
		colina = S.COLINA_ARENA,
		composteira = S.COMPOSTEIRA_ARENA,
		campinho = S.CAMPINHO_ARENA,
		batatal = S.BATATAL_ARENA,
		saladeira = S.SALADEIRA_ARENA,
		colheita = S.COLHEITA_ARENA,
	}
	-- Key order of LAYOUTS in the TS source (Luau tables have none).
	S.LAYOUT_IDS = { "horta", "colina", "composteira", "campinho", "batatal", "saladeira", "colheita" }

	-- Point inside an obstacle grown by `margin` on every side.
	function S.insideObstacle(o, p, margin)
		margin = margin or 0
		return math.abs(p.x - o.x) <= o.w / 2 + margin and math.abs(p.y - o.y) <= o.h / 2 + margin
	end

	function S.obstacleAt(obstacles, p, margin)
		margin = margin or 0
		for _, o in obstacles do
			if S.insideObstacle(o, p, margin) then
				return o
			end
		end
		return nil
	end

	-- Pushes a circle out of every obstacle it overlaps. Mutates `pos`.
	-- Returns which axes were blocked, so dashes can bounce.
	function S.resolveObstacles(obstacles, pos, radius)
		local blocked = { x = false, y = false }
		for _, o in obstacles do
			local cx = math.max(o.x - o.w / 2, math.min(pos.x, o.x + o.w / 2))
			local cy = math.max(o.y - o.h / 2, math.min(pos.y, o.y + o.h / 2))
			local dx = pos.x - cx
			local dy = pos.y - cy
			local distSq = dx * dx + dy * dy
			if distSq >= radius * radius then
				continue
			end
			if distSq > 1e-12 then
				local dist = math.sqrt(distSq)
				local push = radius - dist
				pos.x += (dx / dist) * push
				pos.y += (dy / dist) * push
				if math.abs(dx) > math.abs(dy) then
					blocked.x = true
				else
					blocked.y = true
				end
			else
				-- Center inside the box: leave along the shallowest axis.
				local penX = o.w / 2 + radius - math.abs(pos.x - o.x)
				local penY = o.h / 2 + radius - math.abs(pos.y - o.y)
				if penX < penY then
					-- JS `Math.sign(d || 1)`: 0 (or NaN) counts as positive.
					local d = pos.x - o.x
					if d == 0 or d ~= d then
						d = 1
					end
					pos.x += S.sign(d) * penX
					blocked.x = true
				else
					local d = pos.y - o.y
					if d == 0 or d ~= d then
						d = 1
					end
					pos.y += S.sign(d) * penY
					blocked.y = true
				end
			end
		end
		return blocked
	end

	function S.bushAt(bushes, p)
		for _, b in bushes do
			if S.hypot(p.x - b.pos.x, p.y - b.pos.y) <= b.radius then
				return b
			end
		end
		return nil
	end
end
