--!nocheck
-- Colheita (MOBA) jungle creatures (no team), in the blocky toy style (docs/ART-STYLE.md; first
-- ported from packages/client/src/models/jungle.ts).
--
-- HortiGang has no animals (it is a fighting game), so the creatures are farm things. The ids stay:
--   worm       -> Mato Bravo: an angry weed tuft popping out of a dirt mound, a dandelion on top;
--                 it sinks into the mound and wriggles while it moves, lunges to bite.
--   crow       -> Espantalhinho: a little straw-head scarecrow on a stake with a tin-bucket hat;
--                 hops around on its stake, headbutts.
--   slug-queen -> Espantalho Rei (the boss): a big straw-bale scarecrow king in a purple robe and
--                 cape, a felt hat with a gold straw crown, a straw beard and a scepter, planted in
--                 a clod of soil; heavy hops, rears up and slams.
-- Earthy, non-team colors so they never read as blue or red, and nothing like the Colheita tower
-- (units.luau "scarecrow": burlap sack head, team-color shirt, straw hat, post on a stone slab).
-- Each model's top stays under its health bar (Hud BAR_HEIGHTS: worm 1.5, crow 2, slug-queen 3.4).
--
-- Callable table: `require(script)(G, P)` returns { worm = fn(), crow = fn(), ["slug-queen"] = fn() },
-- each fn building a model (root named after the id); `.JUNGLE_DEBRIS` is the debris palette by id.

local M = {}

-- Mato Bravo (worm)
local DIRT = 0x6b4a2e
local DIRT_LIGHT = 0x8a6440
local WEED = 0x4f9e30 -- the clump with the face
local BLADE = 0x2f8f45 -- spiky leaves
local BLADE_LIGHT = 0x7cc94a
local STEM = 0x3c7a24
local DANDELION = 0xffd23f
local DANDELION_CORE = 0xf5a00f

-- Espantalhinho (crow)
local STRAW = 0xffe07a
local STRAW_DARK = 0xd9ae45
local SHIRT = 0xd9902e
local PATCH = 0x7fae3e
local ROPE = 0x9c6b43
local STAKE = 0xa8733f
local STAKE_DARK = 0x6d4c30
local TIN = 0xb8c2cc
local TIN_DARK = 0x8a96a3

-- Espantalho Rei (slug-queen)
local CLOD = 0x6e4b2f
local CLOD_TOP = 0x8d6542
local POST = 0xa0703c
local BAR = 0x6a4a2e
local BALE = 0xffe27a
local BALE_DARK = 0xe0b54a
local ROBE = 0x8e44ad
local CAPE = 0x5e2d82
local ERMINE = 0xfff3d6
local BELT = 0x6b4423
local GOLD = 0xffb300 -- PALETTE.superGold: buckle, buttons, scepter
local CROWN = 0xffc928 -- the woven straw crown
local GEM = 0x7cfccf
local HAT = 0x5d4a3a

M.JUNGLE_DEBRIS = {
	worm = { WEED, BLADE, DANDELION, DIRT },
	crow = { STRAW, SHIRT, TIN },
	["slug-queen"] = { ROBE, BALE, CROWN, ERMINE },
}

local function build(G, P)
	local function box(w, h, d, color, x, y, z)
		local m = G.part(G.box(w, h, d), color, { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	-- Mato Bravo: a leafy clump with an angry face and spiky blades, out of a dirt mound.
	-- Nodes: "body" (rises / sinks), "arm-left" / "arm-right" (the side blades that whip), "flower".
	local function createWeed()
		local root = G.group("worm")
		-- The mound stays put; the weed moves inside it.
		root:add(box(1.0, 0.16, 0.9, DIRT, 0, 0.08, 0), box(0.72, 0.12, 0.66, DIRT_LIGHT, 0, 0.2, 0))
		for _, c in { { -0.44, 0.28, 0.4 }, { 0.46, -0.3, -0.5 } } do
			local clod = box(0.16, 0.12, 0.16, DIRT_LIGHT, c[1], 0.08, c[2])
			clod.rotation.y = c[3]
			root:add(clod)
		end

		local body = G.group("body")
		root:add(body)
		body:add(box(0.56, 0.56, 0.48, WEED, 0, 0.5, 0), box(0.62, 0.42, 0.4, WEED, 0, 0.48, 0))
		local face = P.faceKit({ width = 0.3, eye = 0.15, mood = "angry", mouth = "grin", mouthY = -0.16, browTilt = 0.45 })
		face.position:set(0, 0.56, 0.24)
		body:add(face)

		-- Spiky blades fanning up from the top, behind and beside the face (it shows from above).
		for _, b in
			{
				{ 0, -0.14, 0, -0.35, 0.58, BLADE },
				{ -0.18, -0.1, 0.5, -0.25, 0.5, BLADE },
				{ 0.18, -0.1, -0.5, -0.25, 0.5, BLADE },
				{ -0.24, -0.08, 0.9, -0.2, 0.34, BLADE_LIGHT },
				{ 0.24, -0.08, -0.9, -0.2, 0.34, BLADE_LIGHT },
				{ 0.08, -0.2, -0.15, -0.6, 0.4, BLADE_LIGHT },
			}
		do
			local leaf = P.blockLeaf(0.16, b[5], b[6], 0.06)
			leaf.position:set(b[1], 0.74, b[2])
			leaf.rotation:set(b[4], 0, b[3])
			body:add(leaf)
		end
		-- Side blades as arms (pivot at the clump's sides).
		local arms = {}
		for _, side in { -1, 1 } do
			local pivot = G.group(if side < 0 then "arm-left" else "arm-right")
			pivot.position:set(side * 0.28, 0.5, 0)
			pivot:add(P.blockLeaf(0.15, 0.44, BLADE, 0.06))
			body:add(pivot)
			table.insert(arms, pivot)
		end

		-- A dandelion on a stem, leaning back.
		local flower = G.group("flower")
		flower.position:set(0.06, 0.76, -0.1)
		flower.rotation.x = -0.2
		body:add(flower)
		flower:add(box(0.06, 0.42, 0.06, STEM, 0, 0.21, 0))
		local head = G.part(G.merge(G.box(0.3, 0.08, 0.14), G.box(0.14, 0.08, 0.3)), DANDELION, { flat = true })
		head.position.y = 0.44
		flower:add(head, box(0.14, 0.1, 0.14, DANDELION_CORE, 0, 0.46, 0))

		local function animate(state)
			local t = state.time
			-- Bite: lunges forward out of the mound, the side blades swinging in.
			local lunge = if state.attackAge < 0.3 then math.sin((state.attackAge / 0.3) * math.pi) else 0
			if state.moving then
				-- Burrowing: half sunk in the mound, wriggling through the dirt.
				body.position.y = -0.2 + math.abs(math.sin(t * 12)) * 0.05
				body.rotation.z = math.sin(t * 14) * 0.12
			else
				-- Popped out, bobbing.
				body.position.y = math.abs(math.sin(t * 3)) * 0.03
				body.rotation.z = math.sin(t * 2.5) * 0.05
			end
			body.position.y += lunge * 0.12
			body.position.z = lunge * 0.3
			body.rotation.x = lunge * 0.45
			for idx, arm in arms do
				local side = if idx == 1 then -1 else 1
				arm.rotation.z = side * -(1.2 + math.sin(t * 4 + idx) * 0.12)
				arm.rotation.x = lunge * 1.2
			end
			flower.rotation.z = math.sin(t * 3) * 0.15
		end

		return { root = root, animate = animate }
	end

	-- Espantalhinho: a little scarecrow on a stake, straw head, tin-bucket hat, patched shirt.
	-- Nodes: "body" (hops; leans to headbutt), "arms" (the crossbar), "head".
	local function createLittleScarecrow()
		local root = G.group("crow")
		local body = G.group("body")
		root:add(body)
		body:add(box(0.1, 0.66, 0.1, STAKE, 0, 0.33, 0))

		-- Shirt on the stake, straw poking out under it.
		body:add(
			box(0.46, 0.4, 0.3, SHIRT, 0, 0.82, 0),
			box(0.48, 0.06, 0.32, ROPE, 0, 0.66, 0)
		)
		local patch = box(0.14, 0.14, 0.03, PATCH, -0.1, 0.84, 0.16)
		patch.rotation.z = 0.3
		body:add(patch)
		for _, side in { -1, 1 } do
			local straw = box(0.1, 0.16, 0.1, STRAW_DARK, side * 0.12, 0.57, 0.02)
			straw.rotation.z = side * 0.35
			body:add(straw)
		end

		-- Crossbar arms: sleeves and straw hands.
		local arms = G.group("arms")
		arms.position.y = 0.92
		body:add(arms)
		arms:add(box(1.06, 0.07, 0.07, STAKE_DARK))
		for _, side in { -1, 1 } do
			arms:add(box(0.24, 0.2, 0.22, SHIRT, side * 0.3, 0, 0))
			for i, tilt in { 0.4, -0.25 } do
				local straw = box(0.22, 0.05, 0.05, STRAW, side * 0.5, (i - 1.5) * 0.05, 0)
				straw.rotation.z = side * tilt
				arms:add(straw)
			end
		end

		-- Head: a straw bundle tied at the neck, angry face, a bucket upside down for a hat.
		local head = G.group("head")
		head.position.y = 1.04
		body:add(head)
		head:add(box(0.46, 0.42, 0.4, STRAW, 0, 0.21, 0), box(0.3, 0.06, 0.3, ROPE, 0, 0.0, 0))
		for _, side in { -1, 1 } do
			local tuft = box(0.08, 0.16, 0.06, STRAW_DARK, side * 0.26, 0.28, -0.04)
			tuft.rotation.z = side * -0.6
			head:add(tuft)
		end
		local face = P.faceKit({ width = 0.24, eye = 0.11, mood = "angry", mouth = "grin", mouthY = -0.1, browTilt = 0.4 })
		face.position:set(0, 0.22, 0.2)
		head:add(face)
		local hat = G.group("hat")
		hat.position:set(0.02, 0.41, -0.08)
		hat.rotation:set(-0.28, 0, 0.18)
		head:add(hat)
		hat:add(box(0.38, 0.05, 0.36, TIN_DARK, 0, 0.025, 0), box(0.3, 0.2, 0.28, TIN, 0, 0.14, 0))

		local function animate(state)
			local t = state.time
			-- Hops on its stake when it moves; sways in place otherwise.
			local hop = if state.moving then math.abs(math.sin(t * 9)) * 0.18 else math.abs(math.sin(t * 3)) * 0.03
			body.position.y = hop
			body.rotation.z = math.sin(t * (if state.moving then 9 else 2)) * (if state.moving then 0.1 else 0.06)
			arms.rotation.z = math.sin(t * (if state.moving then 9 else 3)) * 0.12
			head.rotation.z = math.sin(t * 2.4) * 0.08
			-- Headbutt: dives forward.
			local peck = if state.attackAge < 0.25 then math.sin((state.attackAge / 0.25) * math.pi) else 0
			body.rotation.x = peck * 0.6
			body.position.z = peck * 0.25
		end

		return { root = root, animate = animate }
	end

	-- Espantalho Rei: the boss. Straw-bale head with a beard, felt hat, gold straw crown, purple
	-- robe and cape with ermine trim, a crossbar with straw hands and a scepter, in a clod of soil.
	-- Nodes: "body" (hops, rears up and slams), "torso", "arms", "head", "hat", "crown", "scepter".
	local function createScarecrowKing()
		local root = G.group("slug-queen")
		-- The clod of soil he is planted in stays on the ground.
		root:add(box(1.7, 0.22, 1.5, CLOD, 0, 0.11, 0), box(1.3, 0.12, 1.1, CLOD_TOP, 0, 0.27, 0))

		local body = G.group("body")
		root:add(body)
		body:add(box(0.24, 0.6, 0.24, POST, 0, 0.6, 0))
		for i, x in { -0.3, 0, 0.3 } do
			local straw = box(0.18, 0.28, 0.18, BALE_DARK, x, 0.8, 0.06)
			straw.rotation.z = (i - 2) * 0.35
			body:add(straw)
		end

		local torso = G.group("torso")
		torso.position.y = 0.85
		body:add(torso)
		torso:add(
			box(1.2, 0.85, 0.8, ROBE, 0, 0.425, 0),
			box(1.26, 0.12, 0.86, ERMINE, 0, 0.06, 0),
			box(1.24, 0.11, 0.84, BELT, 0, 0.36, 0),
			box(0.2, 0.15, 0.05, GOLD, 0, 0.36, 0.43),
			box(0.09, 0.09, 0.04, GOLD, 0, 0.56, 0.41),
			box(0.09, 0.09, 0.04, GOLD, 0, 0.72, 0.41),
			box(1.0, 0.16, 0.88, ERMINE, 0, 0.86, 0)
		)
		local cape = box(1.36, 1.1, 0.1, CAPE, 0, 0.4, -0.46)
		cape.rotation.x = 0.1
		torso:add(cape)

		-- Crossbar arms: robe sleeves with ermine cuffs and fans of straw for hands.
		local arms = G.group("arms")
		arms.position.y = 0.68
		torso:add(arms)
		arms:add(box(2.5, 0.12, 0.12, BAR))
		for _, side in { -1, 1 } do
			arms:add(box(0.5, 0.4, 0.42, ROBE, side * 0.8, 0, 0), box(0.12, 0.44, 0.46, ERMINE, side * 1.08, 0, 0))
			for i = -1, 1 do
				local straw = box(0.3, 0.08, 0.08, BALE, side * 1.26, i * 0.08, 0)
				straw.rotation.z = side * i * 0.4
				arms:add(straw)
			end
		end
		-- Scepter in the right hand (+X): a wooden staff with a gold knob and a gem.
		local scepter = G.group("scepter")
		scepter.position:set(1.22, 0, 0.14)
		scepter.rotation.z = -0.12
		arms:add(scepter)
		scepter:add(box(0.08, 1.1, 0.08, POST, 0, 0.25, 0), box(0.22, 0.22, 0.22, GOLD, 0, 0.88, 0), box(0.1, 0.1, 0.06, GEM, 0, 0.88, 0.12))

		-- Head: a straw bale with an angry face and a straw beard.
		local head = G.group("head")
		head.position.y = 0.88
		torso:add(head)
		head:add(box(0.9, 0.7, 0.78, BALE, 0, 0.35, 0), box(0.94, 0.06, 0.82, BALE_DARK, 0, 0.62, 0))
		for _, side in { -1, 1 } do
			local tuft = box(0.1, 0.22, 0.08, BALE_DARK, side * 0.48, 0.42, -0.1)
			tuft.rotation.z = side * -0.7
			head:add(tuft)
		end
		local face = P.faceKit({ width = 0.42, eye = 0.2, mood = "angry", mouth = "open", mouthY = -0.2, browTilt = 0.4 })
		face.position:set(0, 0.4, 0.39)
		head:add(face)
		head:add(box(0.26, 0.32, 0.1, BALE_DARK, 0, -0.08, 0.4))
		for _, side in { -1, 1 } do
			local beard = box(0.16, 0.24, 0.1, BALE_DARK, side * 0.18, -0.02, 0.39)
			beard.rotation.z = side * -0.25
			head:add(beard)
		end

		-- Felt hat set back (the face shows from above), the straw crown on top of it.
		local hat = G.group("hat")
		hat.position:set(0, 0.7, -0.1)
		hat.rotation:set(-0.08, 0, 0.06)
		head:add(hat)
		hat:add(box(1.25, 0.07, 1.1, HAT, 0, 0.035, 0), box(0.72, 0.24, 0.66, HAT, 0, 0.19, 0))
		local crown = G.group("crown")
		crown.position.y = 0.28
		hat:add(crown)
		crown:add(box(0.78, 0.12, 0.72, CROWN, 0, 0.06, 0), box(0.1, 0.1, 0.05, GEM, 0, 0.06, 0.37))
		for _, s in { { -0.3, 0.33, 0.22 }, { 0, 0.33, 0.26 }, { 0.3, 0.33, 0.22 }, { -0.3, -0.33, 0.18 }, { 0.3, -0.33, 0.18 } } do
			crown:add(box(0.12, s[3], 0.07, CROWN, s[1], 0.12 + s[3] / 2, s[2]))
		end
		for _, side in { -1, 1 } do
			crown:add(box(0.07, 0.2, 0.12, CROWN, side * 0.36, 0.22, 0))
		end

		local function animate(state)
			local t = state.time
			-- Slam: rears up and back, arms swinging up, then comes down hard.
			local slam = if state.attackAge < 0.5 then math.sin((state.attackAge / 0.5) * math.pi) else 0
			local hop = if state.moving then math.abs(math.sin(t * 5)) * 0.14 else 0
			body.position.y = hop + slam * 0.3
			body.rotation.z = math.sin(t * (if state.moving then 5 else 1.6)) * (if state.moving then 0.06 else 0.03)
			body.rotation.x = -slam * 0.25
			arms.rotation.z = math.sin(t * 1.4) * 0.05
			arms.rotation.x = -slam * 0.5
			torso.scale:set(1, 1 + math.sin(t * 2.5) * 0.02, 1)
			crown.rotation.z = 0.1 + math.sin(t * 2) * 0.05
		end

		return { root = root, animate = animate }
	end

	return {
		worm = createWeed,
		crow = createLittleScarecrow,
		["slug-queen"] = createScarecrowKing,
	}
end

return setmetatable(M, {
	__call = function(_, G, P)
		return build(G, P)
	end,
})
