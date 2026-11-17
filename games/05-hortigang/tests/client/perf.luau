-- Client render cost per frame: `lune run tests/client/perf [mode]`.
-- Counts Parts placed per frame (BulkMoveTo) and Luau time in Game:render. The engine cost
-- of moving Parts is not measured here, but it grows with the Parts moved.
local process = require("@lune/process")
local H = require("./harness")
local S = H.S
local Instance = H.Instance

local mode = if process.args[1] and process.args[1] ~= "" then process.args[1] else "food-fight"
local Client = H.node(H.ROOT .. "/src/client")
local Game = H.req(Client.Game)

local gui = Instance.new("ScreenGui")
local App = {
	selection = { character = "carrot-sniper", mode = mode, botLevel = "medium", superKey = "Q", sfx = false, music = false },
	screenGui = gui,
	meta = { tutorialDone = true, settings = {} },
	player = { DisplayName = "Tester", UserId = 1 },
	api = function()
		return {}
	end,
}

local function snapshotOf(world)
	local copy = S.deepCopy(world)
	for _, h in copy.heroes do
		h.input = nil
	end
	return copy
end

local layout = S.layoutFor(mode)
local world = S.createWorld({ seed = 7, layout = layout, mode = mode })
local playerId
for i, character in { "carrot-sniper", "et-cloner", "toaster-bot", "corn-popper", "onion-ninja", "vacuum-bot" } do
	local team = if i <= 3 then "blue" else "red"
	local hero = S.spawnHero(world, character, team, layout.spawns[team][((i - 1) % 3) + 1], { bot = true, botLevel = "hard" })
	playerId = playerId or hero.id
end
local view = Game.new({ App = App, world = snapshotOf(world), playerId = playerId, viewerTeam = "blue", names = {}, botSeats = {}, looks = {} })

local time = 0
local function frame(measure)
	S.step(world)
	view:snapshotPrevious()
	local snap = snapshotOf(world)
	view:setWorld(snap)
	view:handleEvents(snap.events, time)
	time += 1 / 30
	local m0, t0 = H.moves(), os.clock()
	view:render(0.5, 1 / 30, time)
	return H.moves() - m0, os.clock() - t0
end

for _ = 1, 30 * 20 do
	frame()
end
-- Time spent per subsystem (wraps the methods Game:render calls).
local spentBy = {}
local function wrap(obj, key, label)
	local fn = obj and obj[key]
	if type(fn) ~= "function" then
		return
	end
	obj[key] = function(...)
		local t = os.clock()
		local a, b, c = fn(...)
		spentBy[label] = (spentBy[label] or 0) + os.clock() - t
		return a, b, c
	end
end
wrap(view, "syncViews", "syncViews")
wrap(view, "fadeBushes", "fadeBushes")
wrap(view, "syncPullBeams", "pullBeams")
wrap(view, "updateCamera", "camera")
wrap(view.hud, "update", "hud")
wrap(view.fx, "update", "fx")
wrap(view.projectiles, "sync", "projectiles")
wrap(view.zones, "sync", "zones")
wrap(view.objective, "sync", "objective")
wrap(view.chaosView, "sync", "chaos")
if view.arena then
	wrap(view.arena, "update", "arena anim")
end
for _, v in view.views do
	wrap(v.model, "animate", "hero animate")
end
local moved, spent, n = 0, 0, 300
for _ = 1, n do
	local m, t = frame()
	moved += m
	spent += t
end
local parts = 0
for _, d in H.workspace:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
	end
end
local labels = {}
for k in spentBy do
	table.insert(labels, k)
end
table.sort(labels, function(a, b)
	return spentBy[a] > spentBy[b]
end)
for _, k in labels do
	print(string.format("  %-14s %.2f ms/frame", k, spentBy[k] / n * 1000))
end
print(string.format("%s: %d parts in workspace, %.0f parts moved/frame, %.2f ms Luau/frame (Lune)", mode, parts, moved / n, spent / n * 1000))
local function rows(root, depth)
	for _, child in root:GetChildren() do
		local c = 0
		for _, d in child:GetDescendants() do
			if d:IsA("BasePart") then
				c += 1
			end
		end
		if c > 40 then
			print(string.format("  %s%-28s %5d parts", string.rep("  ", depth), child.Name, c))
			if depth < 2 then
				rows(child, depth + 1)
			end
		end
	end
end
rows(H.workspace, 0)
local shadows = 0
for _, d in H.workspace:GetDescendants() do
	if d:IsA("BasePart") and d.CastShadow then
		shadows += 1
	end
end
print(string.format("  casting shadows: %d", shadows))
for _, child in H.workspace.Match:GetChildren() do
	if string.sub(child.Name, 1, 4) == "Hero" then
		local shown, total = 0, 0
		for _, d in child:GetDescendants() do
			if d:IsA("BasePart") then
				total += 1
				if d.CFrame.Position.Y > -5000 then
					shown += 1
				end
			end
		end
		print(string.format("  %-10s %4d shown / %4d parts", child.Name, shown, total))
	end
end
view:destroy()
