--!nocheck
-- Port of packages/client/src/game/objective-view.ts.
-- 3D view of the mode objective: the Rei da Horta zone, compost bins and bags (on the ground
-- and carried over heads), the rolling watermelon, the potato-bomb and the tractor plowing the
-- field. Visual only; the rules live in the sim (objective.luau, potato.luau, plow.luau).
--
--   local objective = ObjectiveView.build(folder, world)   -- nil when the mode has no objective view
--   objective.snapshot(world)                              -- before the world advances
--   objective.sync(world, alpha, time, heroPositions, hidden)
--   objective.destroy()
-- (`:` calls work too.)
--   heroPositions: { [heroId] = Vector3 (or Scene3 vector) } drawn hero positions in Three space
--   hidden:        { [heroId] = true } heroes hidden from the viewer
local G = require(script.Parent.Scene3)
local Util = require(script.Parent.Util)

local ObjectiveView = {}

local SCALE = Util.SCALE
local PALETTE = G.PALETTE
local TEAM_COLORS = G.TEAM_COLORS
local IDENTITY = CFrame.new()
-- Flat Scene3 pieces (dashes) must clear the painted floor like the flat adornments.
local LIFT = Util.FLAT_LIFT / SCALE

local SACK = 0x9c7449
local SACK_DARK = 0x6d4c30
local SOIL = 0x4e3826
local WOOD = 0xa1774f
local NEUTRAL = 0xfff3d6
local CONTESTED = PALETTE.superGold

-- Methods callable both as view.f(...) (like the TS object literal) and view:f(...).
local function finish(view)
	for _, name in { "snapshot", "sync", "destroy" } do
		local f = view[name]
		view[name] = function(a, ...)
			if a == view then
				return f(...)
			end
			return f(a, ...)
		end
	end
	return view
end

local function newFolder(parent, name)
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

---------------------------------------------------------------- Rei da Horta

local function hillView(parent, hill)
	local folder = newFolder(parent, "Hill")
	local anchor = Util.anchor(folder)
	local pos, radius = hill.zone.pos, hill.zone.radius

	local fill = Util.flat(anchor, NEUTRAL, 0.86)
	Util.placeFlat(fill, pos.x, 0.03, pos.y, radius)
	local ring = Util.flat(anchor, NEUTRAL, 0.15)
	Util.placeFlat(ring, pos.x, 0.04, pos.y, radius, radius - 0.18)

	local group = G.group("hill")
	group.position:set(pos.x, 0, pos.y)
	-- Dashed inner ring that spins while someone holds the zone.
	local dashes = G.group("dashes")
	local dashNodes = {}
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local dash = G.part(G.box(0.5, 0.02, 0.1), NEUTRAL, { castShadow = false, transparency = 0.15 })
		dash.position:set(math.cos(a) * (radius - 0.55), 0.04 + LIFT, math.sin(a) * (radius - 0.55))
		dash.rotation.y = -a - math.pi / 2
		dashes:add(dash)
		table.insert(dashNodes, dash)
	end
	group:add(dashes)
	-- Four little flags on the rim show who holds the zone.
	local cloths = {}
	for i = 0, 3 do
		local a = math.pi / 4 + i / 4 * math.pi * 2
		local flag = G.group("flag")
		flag.position:set(math.cos(a) * (radius + 0.15), 0, math.sin(a) * (radius + 0.15))
		local pole = G.part(G.cylinder(0.05, 0.05, 1.8, 6), 0x8d6e63)
		pole.position.y = 0.9
		flag:add(pole)
		local cloth = G.part(G.box(0.04, 0.5, 0.7):translate(0, 0, 0.35), NEUTRAL)
		cloth.position.y = 1.5
		flag:add(cloth)
		table.insert(cloths, cloth)
		group:add(flag)
	end
	G.mount(group, folder)
	G.render(group, IDENTITY, SCALE)

	local shownColor = NEUTRAL
	local view = {}
	function view.snapshot() end
	function view.sync(world, _alpha, time)
		local state = if world.objective and world.objective.kind == "hill" then world.objective else hill
		local color = if state.contested then CONTESTED elseif state.holder then TEAM_COLORS[state.holder] else NEUTRAL
		if state.contested then
			color = Util.offsetHSL(color, 0, 0, math.sin(time * 10) * 0.12)
		end
		if color ~= shownColor then
			shownColor = color
			local c = Util.color(color)
			fill.Color3 = c
			ring.Color3 = c
			for _, d in dashNodes do
				d:setColor(color)
			end
			for _, cl in cloths do
				cl:setColor(color)
			end
		end
		fill.Transparency = 1 - (if state.holder or state.contested then 0.26 + math.sin(time * 4) * 0.05 else 0.14)
		if state.holder then
			dashes.rotation.y = -time * 1.5
		end
		for i, c in cloths do
			c.rotation.y = math.sin(time * 2.2 + i - 1) * 0.4
		end
		G.render(group, IDENTITY, SCALE)
	end
	function view.destroy()
		folder:Destroy()
	end
	return finish(view)
end

---------------------------------------------------------------- Caça ao Adubo

-- A tied burlap sack of compost with a little sprout sticking out.
local function sack(scale)
	local g = G.group("sack")
	local body = G.part(G.sphere(0.34), SACK)
	body.scale:set(1, 0.9, 0.85)
	body.position.y = 0.3
	g:add(body)
	local neck = G.part(G.cylinder(0.1, 0.18, 0.18, 7), SACK_DARK)
	neck.position.y = 0.66
	g:add(neck)
	-- The tie (a small torus in the web version) is a thin band here.
	local tie = G.part(G.cylinder(0.14, 0.14, 0.06, 10), 0xe6c15a)
	tie.position.y = 0.62
	g:add(tie)
	local sprout = G.part(G.cone(0.07, 0.3, 4), PALETTE.leaf500)
	sprout.position.y = 0.86
	g:add(sprout)
	g.scale:setScalar(scale or 1)
	return g
end

-- Each team's composter: an open slatted ring around a heap of compost, on a team-colored pad.
local function composter(folder, anchor, team, pos, radius)
	local g = G.group("composter-" .. team)
	local color = TEAM_COLORS[team]
	local pad = Util.flat(anchor, color, 0.7)
	Util.placeFlat(pad, pos.x, 0.03, pos.y, radius)
	local rim = Util.flat(anchor, color, 0.1)
	Util.placeFlat(rim, pos.x, 0.04, pos.y, radius, radius - 0.15)
	local slats = 14
	for i = 0, slats - 1 do
		local a = i / slats * math.pi * 2
		local slat = G.part(G.box(0.16, 0.5, 0.5), if i % 2 == 1 then WOOD else 0x8d6545)
		slat.position:set(math.cos(a) * (radius * 0.62), 0.25, math.sin(a) * (radius * 0.62))
		slat.rotation.y = -a
		g:add(slat)
	end
	local heap = G.part(G.sphere(radius * 0.58), SOIL)
	heap.scale:set(1, 0.42, 1)
	heap.position.y = 0.1
	g:add(heap)
	for _, b in { { 0.3, 0.1, PALETTE.carrot500 }, { -0.25, 0.3, PALETTE.leaf500 }, { 0.05, -0.35, 0xe53935 } } do
		local bit = G.part(G.box(0.22, 0.05, 0.12), b[3])
		bit.position:set(b[1], 0.5, b[2])
		bit.rotation.y = b[1] * 5
		g:add(bit)
	end
	local post = G.part(G.cylinder(0.05, 0.05, 1.6, 6), 0x8d6e63)
	post.position:set(radius * 0.95, 0.8, 0)
	g:add(post)
	local board = G.part(G.box(0.08, 0.5, 0.8), color)
	board.position:set(radius * 0.95, 1.5, 0)
	g:add(board)
	Util.mountStatic(g, folder, CFrame.new(pos.x * SCALE, 0, pos.y * SCALE))
	return pad
end

local function compostView(parent, compost)
	local folder = newFolder(parent, "Compost")
	local anchor = Util.anchor(folder)
	local pads = {}
	for _, team in { "blue", "red" } do
		local bin = compost.bins[team]
		pads[team] = composter(folder, anchor, team, bin.pos, bin.radius)
	end
	local bags = {} -- [bagId] = sack root
	local bagPool = {}
	local carried = {} -- [heroId] = { root, shown }

	local view = {}
	function view.snapshot() end
	function view.sync(world, _alpha, time, heroPositions, hidden)
		if not (world.objective and world.objective.kind == "compost") then
			return
		end
		heroPositions = heroPositions or {}
		hidden = hidden or {}
		local state = world.objective
		-- Bags on the ground bob gently.
		local alive = {}
		for _, bag in state.bags do
			alive[bag.id] = true
			local mesh = bags[bag.id]
			if not mesh then
				mesh = table.remove(bagPool)
				if mesh then
					mesh.visible = true
				else
					mesh = sack(1)
					G.mount(mesh, folder)
				end
				mesh.rotation.y = bag.id * 1.7
				bags[bag.id] = mesh
			end
			mesh.position:set(bag.pos.x, math.abs(math.sin(time * 3 + bag.id)) * 0.12, bag.pos.y)
			G.render(mesh, IDENTITY, SCALE)
		end
		for id, mesh in bags do
			if not alive[id] then
				mesh.visible = false
				G.render(mesh, IDENTITY, SCALE)
				table.insert(bagPool, mesh)
				bags[id] = nil
			end
		end
		-- Carriers hold a stack of sacks over their head (one per bag, up to three).
		for _, hero in world.heroes do
			local stack = carried[hero.id]
			local pos = heroPositions[hero.id]
			local show = (hero.carrying or 0) > 0 and hero.alive and pos ~= nil and not hidden[hero.id]
			if not show then
				if stack and stack.shown then
					stack.root.visible = false
					G.render(stack.root, IDENTITY, SCALE)
					stack.shown = false
				end
				continue
			end
			if not stack then
				local root = G.group("carried")
				for i = 0, 2 do
					local s = sack(0.7)
					s.position:set((i - 1) * 0.28, if i == 1 then 0.25 else 0, 0)
					root:add(s)
				end
				G.mount(root, folder)
				stack = { root = root, shown = false }
				carried[hero.id] = stack
			end
			stack.shown = true
			stack.root.visible = true
			for i, child in stack.root.children do
				child.visible = i - 1 < hero.carrying
			end
			local x, z = Util.xz(pos)
			stack.root.position:set(x, 2.05 + math.sin(time * 6 + hero.id) * 0.05, z)
			G.render(stack.root, IDENTITY, SCALE)
		end
		local t = 1 - (0.25 + math.sin(time * 3) * 0.06)
		pads.blue.Transparency = t
		pads.red.Transparency = t
	end
	function view.destroy()
		folder:Destroy()
	end
	return finish(view)
end

---------------------------------------------------------------- Melancia de Futebol

local function melonView(parent, initial)
	local folder = newFolder(parent, "Melon")
	local anchor = Util.anchor(folder)
	local r = initial.radius

	local root = G.group("melon")
	local spin = G.group("spin")
	spin.quaternion = CFrame.new()
	spin.position.y = r * 0.92
	root:add(spin)
	-- Light green ball with dark stripes running pole to pole (the canvas texture in the web
	-- version): thin lenses through the poles that poke out of the ball as stripes.
	local melon = G.part(G.sphere(r):scale(1, 0.92, 1.12), 0x9ccc65)
	spin:add(melon)
	for i = 0, 4 do
		local phi = i / 5 * math.pi
		-- Radius of the (1 x 1.12) body ellipse in the stripe's plane, so every stripe pokes out evenly.
		local rho = 1 / math.sqrt(math.cos(phi) ^ 2 + (math.sin(phi) / 1.12) ^ 2)
		local stripe = G.part(G.sphere(r):scale(1.04 * rho, 0.92 * 1.04, 0.3), 0x2e7d32, { castShadow = false })
		stripe.rotation.y = phi
		spin:add(stripe)
	end
	G.mount(root, folder)

	-- Soft marker under the ball so it reads from any angle.
	local marker = Util.flat(anchor, NEUTRAL, 0.45)
	local shadow = Util.flat(anchor, 0x000000, 0.82)

	local prev = { x = initial.pos.x, y = initial.pos.y }
	local lastX, lastZ = initial.pos.x, initial.pos.y

	local view = {}
	function view.snapshot(world)
		if world.objective and world.objective.kind == "melon" then
			prev = { x = world.objective.ball.pos.x, y = world.objective.ball.pos.y }
		end
	end
	function view.sync(world, alpha, time)
		if not (world.objective and world.objective.kind == "melon") then
			return
		end
		local ball, kickoffTicks = world.objective.ball, world.objective.kickoffTicks
		-- A goal teleports the ball to the center: do not interpolate across that.
		local dxp, dyp = ball.pos.x - prev.x, ball.pos.y - prev.y
		local jump = math.sqrt(dxp * dxp + dyp * dyp) > 3
		local x = if jump then ball.pos.x else prev.x + dxp * alpha
		local z = if jump then ball.pos.y else prev.y + dyp * alpha
		root.position:set(x, 0, z)
		-- Roll: rotate around the axis perpendicular to the motion.
		local dx, dz = x - lastX, z - lastZ
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist > 1e-4 and dist < 3 then
			local axis = Vector3.new(dz, 0, -dx).Unit
			spin.quaternion = CFrame.fromAxisAngle(axis, dist / r) * spin.quaternion
		end
		lastX, lastZ = x, z
		-- Bounce in place while waiting for the kickoff.
		spin.position.y = r * 0.92 + (if kickoffTicks > 0 then math.abs(math.sin(time * 6)) * 0.4 else 0)
		G.render(root, IDENTITY, SCALE)
		marker.Visible = kickoffTicks == 0
		Util.placeFlat(marker, x, 0.03, z, r * 1.3, r * 1.05)
		Util.placeFlat(shadow, x, 0.02, z, r)
	end
	function view.destroy()
		folder:Destroy()
	end
	return finish(view)
end

---------------------------------------------------------------- Batata Quente

-- The potato-bomb: a lumpy potato with eyes, a fuse and a spark. Floats over the holder's head.
local function potatoView(parent)
	local folder = newFolder(parent, "Potato")
	local root = G.group("potato")
	root.visible = false
	local bomb = G.group("bomb")
	root:add(bomb)
	local BASE = 0xc8954a
	local WARN = 0xff3d00
	local body = G.part(G.icosahedron(0.42), BASE)
	body.scale:set(1.25, 0.9, 0.95)
	bomb:add(body)
	for _, s in { { -0.25, 0.12, 0.3 }, { 0.2, -0.08, 0.33 }, { 0.38, 0.15, 0.15 } } do
		local spot = G.part(G.sphere(0.045), 0x8a6535)
		spot.position:set(s[1], s[2], s[3])
		bomb:add(spot)
	end
	local fuse = G.part(G.cylinder(0.03, 0.03, 0.35, 5), 0x3e2f22)
	fuse.position:set(0.1, 0.48, 0)
	fuse.rotation.z = -0.4
	bomb:add(fuse)
	local spark = G.part(G.sphere(0.1), 0xffd54f, { neon = true, castShadow = false })
	spark.position:set(0.18, 0.66, 0)
	bomb:add(spark)
	G.mount(root, folder)
	G.render(root, IDENTITY, SCALE)
	local wasVisible = false
	local shownColor = BASE

	local view = {}
	function view.snapshot() end
	function view.sync(world, _alpha, time, heroPositions, hidden)
		heroPositions = heroPositions or {}
		hidden = hidden or {}
		local potato = if world.objective and world.objective.kind == "potato" then world.objective else nil
		local holder
		if potato and potato.holderId ~= nil then
			for _, h in world.heroes do
				if h.id == potato.holderId then
					holder = h
					break
				end
			end
		end
		local pos = holder and heroPositions[holder.id]
		root.visible = holder ~= nil and holder.alive and pos ~= nil and not hidden[holder.id]
		if not root.visible then
			if wasVisible then
				G.render(root, IDENTITY, SCALE)
				wasVisible = false
			end
			return
		end
		wasVisible = true
		local left = potato.fuseTicks / Util.simConst("TICK_RATE", 30)
		-- Ticks faster and glows red as it is about to blow.
		local rate = if left < 5 then 14 elseif left < 10 then 8 else 4
		local blink = (math.sin(time * rate) + 1) / 2
		local color = Util.lerpHex(BASE, WARN, if left < 10 then blink * (1 - left / 10) else 0)
		if color ~= shownColor then
			shownColor = color
			body:setColor(color)
		end
		bomb.scale:setScalar(1 + (if left < 5 then blink * 0.15 else 0))
		local x, z = Util.xz(pos)
		root.position:set(x, 2.95 + math.sin(time * 5) * 0.08, z)
		bomb.rotation.y = time * 1.5
		spark.scale:setScalar(0.7 + math.random() * 0.6)
		G.render(root, IDENTITY, SCALE)
	end
	function view.destroy()
		folder:Destroy()
	end
	return finish(view)
end

---------------------------------------------------------------- the tractor (Salada Mista, Colheita sudden death)

-- Red farm tractor with big back wheels and a plow behind. Front faces +Z.
local function tractor()
	local g = G.group("tractor")
	local wheels = {}
	local function add(node, x, y, z)
		node.position:set(x, y, z)
		g:add(node)
		return node
	end
	add(G.part(G.box(1.3, 0.8, 2.2), 0xd32f2f), 0, 0.95, 0.2)
	add(G.part(G.box(1, 0.6, 1.1), 0xe53935), 0, 1.0, 1.4)
	add(G.part(G.box(1.2, 1.1, 1), 0xfff3d6), 0, 1.85, -0.3)
	add(G.part(G.box(1.4, 0.12, 1.2), 0xd32f2f), 0, 2.45, -0.3)
	add(G.part(G.cylinder(0.07, 0.07, 0.8, 6), 0x424242), 0.35, 1.7, 1.5)
	for _, w in { { -0.75, -0.5, 0.75 }, { 0.75, -0.5, 0.75 }, { -0.6, 1.4, 0.42 }, { 0.6, 1.4, 0.42 } } do
		local x, z, r = w[1], w[2], w[3]
		local wheel = add(G.part(G.cylinder(r, r, 0.35, 12), 0x263238), x, r, z)
		wheel.rotation.z = math.pi / 2
		table.insert(wheels, wheel)
		local hub = add(G.part(G.cylinder(r * 0.45, r * 0.45, 0.37, 8), 0xffb300), x, r, z)
		hub.rotation.z = math.pi / 2
	end
	-- Plow blades dragging behind.
	for i = -1, 1 do
		local blade = add(G.part(G.box(0.12, 0.45, 0.6), 0x9e9e9e), i * 0.45, 0.25, -1.5)
		blade.rotation.x = 0.5
	end
	return g, wheels
end

-- Plowed earth outside the safe circle, a warning line on its edge and the tractor driving around it.
local function plowView(parent)
	local folder = newFolder(parent, "Plow")
	local anchor = Util.anchor(folder)
	local earth = Util.flat(anchor, 0x6b4a2e, 0.45)
	local line = Util.flat(anchor, 0xff7043, 0.1)
	earth.Visible = false
	line.Visible = false
	local root = G.group("plow")
	local machine, wheels = tractor()
	root:add(machine)
	root.visible = false
	G.mount(root, folder)
	G.render(root, IDENTITY, SCALE)
	local wasVisible = false

	local function plowOf(world)
		local o = world.objective
		if o and (o.kind == "salad" or o.kind == "harvest") then
			return o.plow
		end
		return nil
	end

	local view = {}
	function view.snapshot() end
	function view.sync(world, _alpha, time)
		local plow = plowOf(world)
		root.visible = plow ~= nil
		earth.Visible = plow ~= nil
		line.Visible = plow ~= nil
		if not plow then
			if wasVisible then
				G.render(root, IDENTITY, SCALE)
				wasVisible = false
			end
			return
		end
		wasVisible = true
		root.position:set(plow.center.x, 0, plow.center.y)
		local r = math.max(0.5, plow.radius)
		Util.placeFlat(earth, plow.center.x, 0.025, plow.center.y, 70, r)
		Util.placeFlat(line, plow.center.x, 0.035, plow.center.y, r + 0.12, r - 0.12)
		line.Transparency = 1 - (0.6 + math.sin(time * 6) * 0.3)
		-- The tractor drives along the edge (clockwise), facing where it goes.
		local a = -time * (6 / math.max(4, r))
		machine.position:set(math.cos(a) * (r + 1.2), math.abs(math.sin(time * 9)) * 0.05, math.sin(a) * (r + 1.2))
		machine.rotation.y = -a + math.pi
		for _, w in wheels do
			w.rotation.x = time * 6
		end
		G.render(root, IDENTITY, SCALE)
	end
	function view.destroy()
		folder:Destroy()
	end
	return finish(view)
end

---------------------------------------------------------------- entry

-- Builds the view for `world.objective` under `parent`, or returns nil.
function ObjectiveView.build(parent, world)
	local objective = world.objective
	local kind = objective and objective.kind
	if kind == "hill" then
		return hillView(parent, objective)
	elseif kind == "compost" then
		return compostView(parent, objective)
	elseif kind == "melon" then
		return melonView(parent, objective.ball)
	elseif kind == "potato" then
		return potatoView(parent)
	elseif kind == "salad" or kind == "harvest" then
		return plowView(parent)
	end
	return nil
end

ObjectiveView.buildObjectiveView = ObjectiveView.build

return ObjectiveView
