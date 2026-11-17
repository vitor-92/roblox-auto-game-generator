-- Renders whole bot matches with the real client code (Game, Hud, Models, Render) on
-- @lune/roblox instances: `lune run tests/client/game [mode] [seconds]`.
-- The world is stepped locally and handed to Game like snapshots would be.
local process = require("@lune/process")
local H = require("./harness")
local S = H.S
local Instance = H.Instance

local onlyMode = if process.args[1] ~= "" and process.args[1] ~= "all" then process.args[1] else nil
local seconds = tonumber(process.args[2]) or 45

local Client = H.node(H.ROOT .. "/src/client")
local Game = H.req(Client.Game)
local Controls = H.req(Client.Controls)
local Locale = H.req(Client.Locale)

-- Texts without a translation are recorded; modes take turns in pt, en and es.
Locale.debug = true

local warnings = 0
local realWarn = warn

local gui = Instance.new("ScreenGui")
local App = {
	selection = { character = "carrot-sniper", mode = "quick", botLevel = "medium", superKey = "Q", sfx = true, music = true },
	screenGui = gui,
	meta = { tutorialDone = false, settings = {} },
	player = { DisplayName = "Tester", UserId = 1 },
	api = function()
		return {}
	end,
}

local failures = 0
local function snapshotOf(world)
	-- What the client gets: a copy (input stripped), like Net.encode/decode.
	local copy = S.deepCopy(world)
	for _, h in copy.heroes do
		h.input = nil
	end
	return copy
end

local untranslated = {}
for modeIndex, mode in S.MODE_IDS do
	if onlyMode and mode ~= onlyMode then
		continue
	end
	local lang = Locale.LANGS[modeIndex % #Locale.LANGS + 1]
	Locale.set(lang)
	local ok, err = pcall(function()
		local layout = S.layoutFor(mode)
		local world = S.createWorld({ seed = 7, layout = layout, mode = mode })
		local lineup = { "carrot-sniper", "et-cloner", "toaster-bot", "corn-popper", "onion-ninja", "vacuum-bot" }
		local playerId
		for i, character in lineup do
			local team = if i <= 3 then "blue" else "red"
			local hero = S.spawnHero(world, character, team, layout.spawns[team][((i - 1) % 3) + 1], { bot = true, botLevel = "hard" })
			if i == 1 then
				playerId = hero.id
			end
		end
		local view = Game.new({
			App = App,
			world = snapshotOf(world),
			playerId = playerId,
			viewerTeam = "blue",
			names = {},
			botSeats = {},
			looks = { [playerId] = { skin = "carrot-pirate" } },
			modeIntro = true,
		})
		local controls = Controls.new(view, gui, "Q", view:superButton())
		local time = 0
		for tick = 1, seconds * 30 do
			S.step(world)
			if tick % 2 == 0 then
				view:snapshotPrevious()
				local snap = snapshotOf(world)
				view:setWorld(snap)
				view:handleEvents(snap.events, time)
			end
			time += 1 / 30
			local input = controls:read()
			assert(input.move and input.aim, "controls input")
			controls:setVisible(not view:matchOver())
			local p = view:player()
			view:setPrediction(if p and p.alive then S.predictMovement(view.world, p, { input.move }) else nil)
			view:render(0.5, 1 / 30, time)
			if lang == "en" and tick % 60 == 0 then
				for _, text in H.untranslated(gui) do
					untranslated[`{mode}: {text}`] = true
				end
			end
			if world.match and world.match.phase == "ended" then
				break
			end
		end
		local parts = 0
		for _, d in H.workspace:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
			end
		end
		print(string.format("ok   %s (%s): %d s rendered, %d parts in workspace, heroes %d", mode, lang, math.floor(time), parts, #world.heroes))
		for _ = 1, 60 do
			time += 1 / 30
			view:render(1, 1 / 30, time)
		end
		controls:destroy()
		view:destroy()
	end)
	if not ok then
		failures += 1
		print("FAIL " .. mode .. ": " .. tostring(err))
	end
end

Locale.set("pt")
local problems = {}
for text in Locale.misses do
	table.insert(problems, "no translation: " .. text)
end
for text in untranslated do
	table.insert(problems, "untranslated on screen (en): " .. text)
end
table.sort(problems)
if #problems > 0 then
	failures += 1
	print("FAIL locale:\n      " .. table.concat(problems, "\n      "))
else
	print("ok   locale: no missing translations")
end

print(`failures: {failures}`)
process.exit(if failures > 0 then 1 else 0)
