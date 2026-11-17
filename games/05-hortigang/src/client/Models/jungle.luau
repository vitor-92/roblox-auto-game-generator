--!nocheck
-- Port of packages/client/src/models/jungle.ts
--
-- Colheita jungle creatures (no team): Minhoca, Corvo and the Lesma Rainha.
-- Earthy, non-team colors so they never read as blue or red; the Queen wears
-- a crooked gold crown so she is spotted from across the map.
--
-- Callable table: `require(script)(G, P)` returns { worm = fn(), crow = fn(), ["slug-queen"] = fn() },
-- each fn building a model; `.JUNGLE_DEBRIS` is the debris palette by id.

local M = {}

local SUPER_GOLD = 0xffb300 -- PALETTE.superGold

local WORM = 0xf2a0b5
local WORM_RING = 0xd9849c
local DIRT = 0x6b4a2e
local CROW = 0x2f2f3a
local CROW_LIGHT = 0x4a4a5a
local SLUG = 0xc5d86d
local SLUG_DARK = 0x9fb44a
local SLIME = 0xe4f2a8

M.JUNGLE_DEBRIS = {
	worm = { WORM, WORM_RING, DIRT },
	crow = { CROW, CROW_LIGHT, SUPER_GOLD },
	["slug-queen"] = { SLUG, SLUG_DARK, SLIME, SUPER_GOLD },
}

local function build(G, P)
	local PALETTE = G.PALETTE

	-- Minhoca: pink segments arching out of a dirt mound (head up front), big eyes and a band-aid.
	local function createWorm()
		local root = G.group("worm")
		local mound = G.part(G.sphere(0.42), DIRT)
		mound.scale:set(1.1, 0.4, 1.1)
		mound.position:set(0, 0.02, -0.55)
		root:add(mound)

		local segments = {}
		local sizes = { 0.22, 0.21, 0.2, 0.2, 0.27 }
		for idx, r in sizes do
			local i = idx - 1
			local seg = G.part(G.sphere(r), if i % 2 == 1 then WORM_RING else WORM)
			root:add(seg)
			table.insert(segments, seg)
		end
		local head = segments[#segments]
		for _, side in { -1, 1 } do
			local e = P.eye(0.11, { pupilScale = 0.5 })
			e.position:set(side * 0.12, 0.08, 0.22)
			head:add(e)
			local b = P.brow(0.13, side * -0.3)
			b.position:set(side * 0.12, 0.22, 0.27)
			head:add(b)
		end
		-- The "broken on purpose" detail: a band-aid stuck on the middle segment.
		local bandAid = G.part(G.box(0.26, 0.09, 0.04), PALETTE.cream)
		bandAid.position:set(0.05, 0.16, 0.12)
		bandAid.rotation:set(-0.6, 0, 0.5)
		segments[3]:add(bandAid)

		local function animate(state)
			local t = state.time
			local wiggle = if state.moving then 10 else 3
			-- Bite: the head lunges forward and down.
			local lunge = if state.attackAge < 0.3 then math.sin((state.attackAge / 0.3) * math.pi) else 0
			for idx, seg in segments do
				local i = idx - 1
				local k = i / (#segments - 1)
				-- An arch out of the mound: tail low at the back, a hump, the head raised at the front.
				seg.position:set(
					math.sin(t * wiggle + i * 1.3) * 0.07,
					0.18 + math.sin(k * math.pi * 0.8) * 0.5 + k * 0.2 - lunge * k * 0.3,
					-0.55 + k * 1.05 + lunge * k * 0.35
				)
			end
		end

		return { root = root, animate = animate }
	end

	-- Corvo: a round black crow hovering low, flapping, with a gold beak and one feather sticking out.
	local function createCrow()
		local root = G.group("crow")
		local body = G.group()
		root:add(body)
		local torso = G.part(G.sphere(0.42), CROW)
		torso.scale:set(1, 0.9, 1.15)
		body:add(torso)
		local head = G.part(G.sphere(0.28), CROW)
		head.position:set(0, 0.32, 0.3)
		body:add(head)
		local beak = G.part(G.cone(0.1, 0.32, 5), PALETTE.superGold, { flat = true })
		beak.rotation.x = math.pi / 2
		beak.position:set(0, 0.28, 0.6)
		body:add(beak)
		for _, side in { -1, 1 } do
			local e = P.eye(0.09, { pupilScale = 0.55 })
			e.position:set(side * 0.13, 0.4, 0.5)
			body:add(e)
			local b = P.brow(0.12, side * 0.4)
			b.position:set(side * 0.13, 0.5, 0.55)
			body:add(b)
		end
		local wings = {}
		for _, side in { -1, 1 } do
			local pivot = G.group()
			pivot.position:set(side * 0.35, 0.05, 0)
			local wing = G.part(G.sphere(0.3), CROW_LIGHT)
			wing.scale:set(1.6, 0.25, 0.9)
			wing.position.x = side * 0.38
			pivot:add(wing)
			body:add(pivot)
			table.insert(wings, pivot)
		end
		local tail = G.part(G.cone(0.18, 0.4, 4), CROW_LIGHT, { flat = true })
		tail.rotation.x = -math.pi / 2 - 0.3
		tail.position:set(0, 0.05, -0.5)
		body:add(tail)
		-- One messy feather on the head.
		local feather = G.part(G.cone(0.05, 0.3, 4), CROW_LIGHT, { flat = true })
		feather.position:set(0.06, 0.62, 0.25)
		feather.rotation.z = -0.5
		body:add(feather)

		local function animate(state)
			local t = state.time
			local flap = math.sin(t * (if state.moving then 18 else 9))
			for idx, w in wings do
				w.rotation.z = (if idx == 2 then -1 else 1) * flap * 0.6
			end
			-- Hovers at head height of the heroes, bobbing with each flap.
			body.position.y = 0.95 + flap * 0.08
			-- Peck: dive forward.
			local peck = if state.attackAge < 0.25 then math.sin((state.attackAge / 0.25) * math.pi) else 0
			body.rotation.x = peck * 0.7
			body.position.z = peck * 0.25
		end

		return { root = root, animate = animate }
	end

	-- Lesma Rainha: a long, slimy slug with eye stalks (one shorter) and a crooked gold crown.
	local function createSlugQueen()
		local root = G.group("slug-queen")
		local slime = G.part(G.circle(1.4), SLIME)
		slime.rotation.x = -math.pi / 2
		slime.scale:set(0.75, 1.15, 1)
		slime.position:set(0, 0.02, -0.4)
		root:add(slime)

		local body = G.group()
		root:add(body)
		local back = G.part(G.sphere(1), SLUG)
		back.scale:set(1, 0.65, 1.7)
		back.position:set(0, 0.6, -0.2)
		body:add(back)
		local neck = G.part(G.sphere(0.75), SLUG)
		neck.scale:set(1, 1.25, 1)
		neck.position:set(0, 1.05, 1.0)
		body:add(neck)
		-- Darker spots along the back.
		for _, s in { { 0.4, -0.4, 0.22 }, { -0.35, 0.2, 0.18 }, { 0.1, -1.1, 0.2 } } do
			local spot = G.part(G.sphere(s[3]), SLUG_DARK)
			spot.scale.y = 0.4
			spot.position:set(s[1], 1.0, s[2])
			body:add(spot)
		end
		for _, side in { -1, 1 } do
			local length = if side > 0 then 0.75 else 0.5
			local stalk = G.part(G.cylinder(0.07, 0.1, length, 6), SLUG_DARK)
			stalk.position:set(side * 0.3, 1.75 + length / 2, 1.15)
			stalk.rotation.z = side * -0.25
			body:add(stalk)
			local e = P.eye(0.2, { pupilScale = 0.45 })
			e.position:set(side * (0.3 + length * 0.12), 1.8 + length, 1.25)
			body:add(e)
		end
		local mouth = G.part(G.torus(0.18, 0.05, 6, 12, math.pi), PALETTE.outline)
		mouth.rotation.z = math.pi
		mouth.position:set(0, 1.0, 1.72)
		body:add(mouth)

		local crown = G.group()
		crown.position:set(0.05, 1.95, 0.95)
		crown.rotation:set(0.15, 0, 0.3)
		-- TS: an open-ended band; drawn solid here (its top is hidden by the head).
		local band = G.part(G.cylinder(0.42, 0.45, 0.22, 8), PALETTE.superGold, { flat = true })
		crown:add(band)
		for i = 0, 4 do
			local a = (i / 5) * math.pi * 2
			local tip = G.part(G.cone(0.1, 0.3, 4), PALETTE.superGold, { flat = true })
			tip.position:set(math.cos(a) * 0.4, 0.24, math.sin(a) * 0.4)
			crown:add(tip)
		end
		local jewel = G.part(G.octahedron(0.09), PALETTE.alienMint)
		jewel.position:set(0, 0.02, 0.45)
		crown:add(jewel)
		body:add(crown)

		local function animate(state)
			local t = state.time
			-- Slow pulsing crawl; the slam rears her up, then down hard.
			local crawl = math.sin(t * (if state.moving then 6 else 2.5))
			local slam = if state.attackAge < 0.5 then math.sin((state.attackAge / 0.5) * math.pi) else 0
			body.scale:set(1 - crawl * 0.03, 1 + crawl * 0.05 + slam * 0.25, 1 + crawl * 0.04)
			body.rotation.x = -slam * 0.25
			crown.rotation.z = 0.3 + math.sin(t * 2) * 0.05
		end

		return { root = root, animate = animate }
	end

	return {
		worm = createWorm,
		crow = createCrow,
		["slug-queen"] = createSlugQueen,
	}
end

return setmetatable(M, {
	__call = function(_, G, P)
		return build(G, P)
	end,
})
