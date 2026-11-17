--!nocheck
-- Port of packages/client/src/game/arena/props.ts: things inside the arena (team tint,
-- fence, small decor, obstacles, lettuces and the Melancia goals).
-- Three space (model units) everywhere; Parts in studs (x Util.SCALE).
local Render = script.Parent.Parent
local G = require(Render.Scene3)
local Util = require(Render.Util)
local Common = require(script.Parent.Common)

local Props = {}

local SCALE = Util.SCALE
local PALETTE = G.PALETTE
local random = Common.random

-- A box Part centered on Three-space (x, y, z) with size (sx, sy, sz) units, under `base` (CFrame in studs).
local function box(parent, base, x, y, z, sx, sy, sz, color, options, rot)
	local cf = base * CFrame.new(x * SCALE, y * SCALE, z * SCALE)
	if rot then
		cf *= rot
	end
	return Util.newPart(parent, "Block", Vector3.new(sx * SCALE, sy * SCALE, sz * SCALE), cf, color, options)
end
Props.box = box

-- Soft team color at each end so players know which side is theirs. `floorTop` is in studs.
function Props.teamTint(parent, width, height, floorTop)
	for _, t in { { height / 2 - 2.5, PALETTE.teamBlue }, { -height / 2 + 2.5, PALETTE.tomato500 } } do
		Util.newPart(parent, "Block", Vector3.new(width * SCALE, 0.02, 5 * SCALE), CFrame.new(0, floorTop + 0.012, t[1] * SCALE), t[2], {
			transparency = 0.93,
			name = "TeamTint",
		})
	end
end

-- Picket fence: posts and two rails around the arena (the goal mouths stay open).
function Props.fence(parent, width, height, gapHalfWidth)
	gapHalfWidth = gapHalfWidth or 0
	local folder = Instance.new("Folder")
	folder.Name = "Fence"
	folder.Parent = parent
	local posts = {}
	local hw = width / 2 + 0.3
	local hh = height / 2 + 0.3
	local step = 1.15
	local x = -hw
	while x <= hw + 0.01 do
		if not (gapHalfWidth > 0 and math.abs(x) < gapHalfWidth + 0.1) then
			table.insert(posts, { x = x, z = -hh, y = 0.5 })
			table.insert(posts, { x = x, z = hh, y = 0.5 })
		end
		x += step
	end
	local z = -hh + step
	while z < hh do
		table.insert(posts, { x = -hw, z = z, y = 0.5 })
		table.insert(posts, { x = hw, z = z, y = 0.5 })
		z += step
	end
	Common.instanced(folder, "Block", { 0.2, 1, 0.2 }, Common.FENCE, posts, { castShadow = true })
	local rails = {
		{ 0.1, height + 0.8, -hw, 0 },
		{ 0.1, height + 0.8, hw, 0 },
	}
	if gapHalfWidth > 0 then
		local len = hw - gapHalfWidth
		for _, side in { -1, 1 } do
			local rx = side * (gapHalfWidth + len / 2)
			table.insert(rails, { len, 0.1, rx, -hh })
			table.insert(rails, { len, 0.1, rx, hh })
		end
	else
		table.insert(rails, { width + 0.8, 0.1, 0, -hh })
		table.insert(rails, { width + 0.8, 0.1, 0, hh })
	end
	for _, y in { 0.35, 0.75 } do
		for _, r in rails do
			box(folder, CFrame.new(), r[3], y, r[4], r[1], 0.12, r[2], Common.FENCE_DARK, { castShadow = true })
		end
	end
	return folder
end

-- Grass tufts, flowers and pebbles inside the arena (low, so they never hide anything).
function Props.innerDecor(parent, world, layout)
	local folder = Instance.new("Folder")
	folder.Name = "InnerDecor"
	folder.Parent = parent
	local rand = random(11)
	local width, height = world.arena.width, world.arena.height
	local function blocked(x, z)
		for _, o in world.obstacles do
			if math.abs(x - o.x) < o.w / 2 + 0.4 and math.abs(z - o.y) < o.h / 2 + 0.4 then
				return true
			end
		end
		if math.sqrt(x * x + z * z) < 4.3 then
			return true
		end
		if layout == "composteira" and math.abs(x) < 2.2 and math.abs(math.abs(z) - 13.2) < 2.2 then
			return true
		end
		for _, b in world.bushes do
			local dx, dz = x - b.pos.x, z - b.pos.y
			if math.sqrt(dx * dx + dz * dz) < b.radius then
				return true
			end
		end
		return false
	end
	local function spots(n, y)
		local out = {}
		local guard = 0
		while #out < n and guard < n * 50 do
			guard += 1
			local x = (rand() - 0.5) * (width - 1)
			local z = (rand() - 0.5) * (height - 1)
			if not blocked(x, z) then
				table.insert(out, { x = x, z = z, y = y, rotY = rand() * math.pi * 2, scale = 0.6 + rand() * 0.7 })
			end
		end
		return out
	end
	-- The football pitch is mown: fewer tufts and flowers. DECOR_DENSITY keeps the part count down.
	local function n(count)
		return math.max(1, math.floor(count * (if layout == "campinho" then 0.3 else 1) * Common.DECOR_DENSITY + 0.5))
	end
	Common.instanced(folder, "Ball", { 0.22, 0.4, 0.22 }, 0x6aa63f, spots(n(220), 0), { oy = 0.12 })
	Common.instanced(folder, "Ball", { 0.16, 0.16, 0.16 }, 0xfff3d6, spots(n(50), 0.12))
	Common.instanced(folder, "Ball", { 0.16, 0.16, 0.16 }, 0xffb300, spots(n(40), 0.12))
	Common.instanced(folder, "Ball", { 0.16, 0.16, 0.16 }, 0xff8a80, spots(n(30), 0.12))
	local rocks = spots(n(30), 0.08)
	for _, p in rocks do
		local s = p.scale
		p.scale = { s, s * 0.6, s }
	end
	Common.instanced(folder, "Ball", { 0.44, 0.44, 0.44 }, Common.ROCK, rocks)
	return folder
end

---------------------------------------------------------------------------- obstacles and bushes

function Props.hayBale(parent, o)
	local folder = Instance.new("Model")
	folder.Name = "HayBale"
	local base = CFrame.new(o.x * SCALE, 0, o.y * SCALE)
	box(folder, base, 0, 0.55, 0, o.w, 1.1, o.h, Common.HAY, { castShadow = true })
	local along = o.w >= o.h
	for _, t in { -0.25, 0.25 } do
		box(
			folder,
			base,
			if along then t * o.w else 0,
			0.55,
			if along then 0 else t * o.h,
			if along then 0.08 else o.w + 0.04,
			1.14,
			if along then o.h + 0.04 else 0.08,
			Common.HAY_DARK,
			{ castShadow = true }
		)
	end
	-- Loose straw on the ground (just above the painted floor).
	local rand = random(math.floor(o.x * 13 + o.y * 7 + 0.5) + 100)
	for _ = 1, 4 do
		local x = (rand() - 0.5) * (o.w + 1.2)
		local z = (rand() - 0.5) * (o.h + 1.2)
		box(folder, base, x, 0.06, z, 0.35, 0.03, 0.05, Common.HAY, nil, CFrame.Angles(0, rand() * math.pi, 0))
	end
	folder.Parent = parent
	return folder
end

-- Wooden crate full of veggies.
function Props.veggieCrate(parent, o)
	local g = G.group("crate")
	local crate = G.part(G.box(o.w, 1.1, o.h), Common.CRATE)
	crate.position.y = 0.55
	g:add(crate)
	local along = o.w >= o.h
	local count = math.max(2, math.floor(math.max(o.w, o.h) / 1 + 0.5))
	for i = 1, count - 1 do
		local t = -0.5 + i / count
		local plank = G.part(G.box(if along then 0.06 else o.w + 0.03, 1.12, if along then o.h + 0.03 else 0.06), Common.CRATE_DARK)
		plank.position:set(if along then t * o.w else 0, 0.55, if along then 0 else t * o.h)
		g:add(plank)
	end
	local rand = random(math.floor(o.x * 31 + o.y * 17 + 0.5) + 300)
	local nVeg = math.floor(math.max(o.w, o.h) * 3 + 0.5)
	for _ = 1, nVeg do
		local x = (rand() - 0.5) * (o.w - 0.3)
		local z = (rand() - 0.5) * (o.h - 0.3)
		local kind = rand()
		if kind < 0.45 then
			local carrot = G.part(G.cone(0.11, 0.5, 6), PALETTE.carrot500)
			carrot.rotation:set(math.pi / 2, 0, rand() * math.pi * 2)
			carrot.rotation.z = rand() * math.pi
			carrot.position:set(x, 1.17, z)
			g:add(carrot)
		elseif kind < 0.85 then
			local tomato = G.part(G.sphere(0.16), 0xe53935)
			tomato.position:set(x, 1.22, z)
			g:add(tomato)
		else
			local cabbage = G.part(G.icosahedron(0.22), Common.LETTUCE)
			cabbage.position:set(x, 1.25, z)
			g:add(cabbage)
		end
	end
	return Util.mountStatic(g, parent, CFrame.new(o.x * SCALE, 0, o.y * SCALE))
end

-- Material stand-in for the bush fade code of game.ts (`for m of view.materials`):
-- reading/writing `opacity` (and `transparent`, `needsUpdate`, ignored) works like Three.
local function materialProxy(parts)
	local state = { opacity = 1, transparent = false, needsUpdate = false }
	return setmetatable({}, {
		__index = state,
		__newindex = function(_, k, v)
			if k == "opacity" and state.opacity ~= v then
				local t = 1 - v
				for _, p in parts do
					p.Transparency = t
				end
			end
			state[k] = v
		end,
	})
end

local BushView = {}
BushView.__index = BushView

-- Sets the opacity of the whole lettuce (1 = opaque).
function BushView:setOpacity(alpha)
	for _, m in self.materials do
		m.opacity = alpha
	end
	self.opacity = alpha
end

-- The per-frame fade of game.ts fadeBushes(): see-through while `inside` (a visible ally in it).
function BushView:fade(inside)
	local o = self.opacity + ((if inside then 0.35 else 1) - self.opacity) * 0.2
	if o > 0.99 then
		o = 1
	end
	if o ~= self.opacity then
		self:setOpacity(o)
	end
end

-- Game.luau name for the same thing.
BushView.setInside = BushView.fade

function BushView:destroy()
	G.destroy(self.group)
end

-- Giant lettuce: round heart and curling outer leaves. Returns a BushView:
-- { bush, group (Scene3 root, already mounted and placed), model (Instance), materials (3 proxies),
--   opacity, setOpacity(alpha), fade(inside) / setInside(inside) }.
function Props.lettuce(parent, bush)
	local group = G.group("lettuce")
	local r = bush.radius
	local rand = random(math.floor(bush.pos.x * 97 + bush.pos.y * 13 + 0.5) + 500)
	local colors = { Common.LETTUCE, Common.LETTUCE_DARK, Common.LETTUCE_HEART }

	local heart = G.part(G.icosahedron(r * 0.55), colors[3])
	heart.position.y = r * 0.5
	heart.scale:set(1, 0.85, 1)
	group:add(heart)

	local leaves = 9
	for i = 0, leaves - 1 do
		local a = i / leaves * math.pi * 2 + rand() * 0.3
		local leaf = G.part(G.sphere(r * 0.48), colors[i % 2 + 1])
		leaf.scale:set(1, 0.42, 0.62)
		leaf.position:set(math.cos(a) * r * 0.6, r * 0.32 + rand() * 0.1, math.sin(a) * r * 0.6)
		leaf.rotation:set(0, -a, 0.55 + rand() * 0.25)
		group:add(leaf)
	end
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + 0.6
		local leaf = G.part(G.sphere(r * 0.36), colors[1], { castShadow = false })
		leaf.scale:set(1, 0.5, 0.55)
		leaf.position:set(math.cos(a) * r * 0.3, r * 0.68, math.sin(a) * r * 0.3)
		leaf.rotation:set(0, -a, 0.9)
		group:add(leaf)
	end
	local model = Util.mountStatic(group, parent, CFrame.new(bush.pos.x * SCALE, 0, bush.pos.y * SCALE))
	local byColor = Util.partsByColor(group)
	local materials = {}
	for i, c in colors do
		materials[i] = materialProxy(byColor[c] or {})
	end
	return setmetatable({ bush = bush, group = group, model = model, materials = materials, opacity = 1 }, BushView)
end

---------------------------------------------------------------------------- goals (Melancia de Futebol)

-- A see-through net panel: faint sheet plus a grid of white strings. `cf` (studs) is the
-- panel center; the panel spans its local X (w) and Y (h) in units.
local function netPanel(parent, cf, w, h)
	Util.newPart(parent, "Block", Vector3.new(w * SCALE, h * SCALE, 0.03), cf, 0xffffff, { transparency = 0.85 })
	local cell = 0.45
	local nx = math.max(1, math.floor(w / cell + 0.5))
	local ny = math.max(1, math.floor(h / cell + 0.5))
	local t = 0.035 * SCALE
	for i = 1, nx - 1 do
		local x = -w / 2 + w * i / nx
		Util.newPart(parent, "Block", Vector3.new(t, h * SCALE, t), cf * CFrame.new(x * SCALE, 0, 0), 0xffffff, { transparency = 0.25 })
	end
	for j = 1, ny - 1 do
		local y = -h / 2 + h * j / ny
		Util.newPart(parent, "Block", Vector3.new(w * SCALE, t, t), cf * CFrame.new(0, y * SCALE, 0), 0xffffff, { transparency = 0.25 })
	end
end

-- Goal with a net, centered on the end line at `lineZ`, opening toward the arena.
function Props.goal(parent, team, halfWidth, lineZ, floorTop)
	local g = Instance.new("Model")
	g.Name = "Goal-" .. team
	local base = CFrame.new(0, 0, lineZ * SCALE)
	local out = if lineZ > 0 then 1 elseif lineZ < 0 then -1 else 0
	local depth = 1.6
	local tall = 1.8
	local color = if team == "blue" then PALETTE.teamBlue else PALETTE.tomato500
	local solid = { castShadow = true }
	for _, x in { -halfWidth, halfWidth } do
		box(g, base, x, tall / 2, 0, 0.22, tall, 0.22, PALETTE.cream, solid)
		box(g, base, x, tall * 0.35, out * depth, 0.14, tall * 0.7, 0.14, Common.FENCE, solid)
	end
	box(g, base, 0, tall, 0, halfWidth * 2 + 0.22, 0.22, 0.22, PALETTE.cream, solid)
	for _, x in { -halfWidth * 0.5, halfWidth * 0.5 } do
		box(g, base, x, tall, 0, 0.5, 0.24, 0.24, color, solid)
	end
	-- Back net.
	netPanel(g, base * CFrame.new(0, tall * 0.35 * SCALE, out * depth * SCALE), halfWidth * 2, tall * 0.7)
	-- Roof net slopes from the crossbar down to the back posts (plane in XY turned like the TS mesh).
	local drop = tall * 0.3
	local slope = math.sqrt(depth * depth + drop * drop)
	local roofRot = -math.pi / 2 - out * math.atan2(drop, depth)
	netPanel(g, base * CFrame.new(0, (tall - drop / 2) * SCALE, out * depth / 2 * SCALE) * CFrame.Angles(roofRot, 0, 0), halfWidth * 2, slope)
	for _, x in { -halfWidth, halfWidth } do
		netPanel(g, base * CFrame.new(x * SCALE, tall * 0.4 * SCALE, out * depth / 2 * SCALE) * CFrame.Angles(0, math.pi / 2, 0), depth, tall * 0.8)
	end
	-- Team-colored floor inside the goal.
	Util.newPart(
		g,
		"Block",
		Vector3.new(halfWidth * 2 * SCALE, 0.02, depth * SCALE),
		CFrame.new(0, (floorTop or 0) + 0.02, (lineZ + out * depth / 2) * SCALE),
		color,
		{ transparency = 0.7 }
	)
	g.Parent = parent
	return g
end

return Props
