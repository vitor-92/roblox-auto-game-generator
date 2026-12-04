-- HortiGang's showcase driver for PilotBlox's TikTok clips (scene format,
-- version 2). PilotBlox runs it as a LocalScript only inside the Studio play
-- test it records; Rojo does not map this folder, so it never ships.
--
-- Every scene is a real training match against bots, joined the way the
-- menu's "Treinar com bots" button joins it (App.play). The recorded hero is
-- played by the game's own Studio autopilot (Room:applyAutopilot, the bot AI
-- the game keeps for gameplay videos), set by the server stage. Supers are
-- charged in the fight itself, by dealing damage; the stage only lets the
-- hero hold a charged super until the camera rolls, as a player would.
--
-- The scene id is known only when a take begins, so warm-up (step() before
-- ready()) joins a training match, and begin(id) switches to the scene's hero
-- and mode and waits off camera (the capture starts after begin returns)
-- until the moment is about to happen.

local PilotBlox = ...

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local S = require(Shared:WaitForChild("Sim"))
local Net = require(Shared:WaitForChild("Net"))
local Msg = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Msg")

local player = Players.LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local App = require(Client:WaitForChild("App"))
local Coords = require(Client:WaitForChild("Render"):WaitForChild("Coords"))

local driver = {
	version = 2,
	scenes = {
		-- tomato. Subject: the Tomate Kamikaze hero (the recorded player) and the
		-- enemy it fights. Where: a training food fight, wherever the fight is.
		-- Setup, off camera: begin() waits for a charged super and an enemy at
		-- 1.5 to ~4 units; the camera already sits on the duel while it waits.
		-- Action: ~2.5 s of fighting with the super held, then "stage:super"; the
		-- tomato leaps and bursts on the enemy, marked by the game's own "hit"
		-- event of kind "tomato-burst" (about 3-6 s in). Framing: 15 studs of
		-- ground, punch to 11 at the leap, back to 22 for the result; done 3 s later.
		{
			id = "tomato",
			title = "Tomate Kamikaze explode",
			hook = "Nunca subestime um TOMATE…",
			weight = 3,
			seconds = 14,
			subject = "o herói Tomate Kamikaze e o inimigo que ele enfrenta",
			promise = "o tomate se joga no inimigo e explode em cima dele",
		},
		-- "abduct" (ET Abductor's tractor beam) is left out: in a full run its
		-- super pulled nobody in 3 takes of 3 (2026-12-04).
		{
			id = "blender",
			title = "Liquidificador gira e tritura",
			hook = "Liguei o liquidificador no MÁXIMO…",
			weight = 2,
			seconds = 14,
		},
		{
			id = "stomp",
			title = "A bota do fazendeiro",
			hook = "Cuidado com o FAZENDEIRO…",
			weight = 2,
			seconds = 14,
		},
		{
			id = "potato",
			title = "Batata quente explode",
			hook = "Quem segura a batata QUENTE?",
			weight = 2,
			seconds = 14,
		},
	},
}

-- What each scene needs: the mode, the hero, and the kind of moment.
-- superKind: the `kind` the game puts on the super's damage (S.KITS[hero].super).
local SETUP = {
	tomato = {
		mode = "food-fight",
		character = "tomato-kamikaze",
		moment = "super",
		superKind = "tomato-burst",
		near = 1.5,
		cueDelay = 2.5, -- a beat of the fight before the leap
		early = true, -- camera and subject on the duel while begin() waits
		minTake = 9.5,
		-- A match of its own: the warm-up's match films dark (seen by the critique).
		rejoin = true,
		-- Wider than the other supers: both the tomato and its target in frame.
		camNear = 19,
		camPunch = 16,
		pair = 0.5,
	},
	abduct = {
		mode = "food-fight",
		character = "et-abductor",
		moment = "super",
		superKind = "tractor-beam",
		near = 3.5,
		far = 6,
	},
	blender = {
		mode = "food-fight",
		character = "blender-bot",
		moment = "super",
		superKind = "blender-spin",
	},
	stomp = { mode = "food-fight", character = "carrot-sniper", moment = "stomp" },
	potato = { mode = "potato", character = "broccoli-tank", moment = "potato" },
}
local FIRST = SETUP.tomato -- what warm-up joins (any scene switches in begin)

local HOOKS = {
	tomato = "O tomate se jogou e EXPLODIU todo mundo",
	abduct = "ABDUZIDO! O ET puxou ele com o raio trator",
	blender = "O liquidificador ligou no MÁXIMO",
}

local BEGIN_LIMIT = 40 -- seconds begin() may wait off camera (the bridge call times out at 60)
-- How much ground the frame's short side shows, in studs (1 sim unit = 3 studs;
-- the game's own camera shows about 60 on a phone held upright).
local CAMERA_FAR = 22
local CAMERA_NEAR = 15
local CAMERA_PUNCH = 11 -- the instant of the super
local CUE_DELAY = 1 -- seconds of run-up on camera before the super is let go

-- Live match state, from the same messages the game's Match reads.
local match = {
	joined = false,
	requested = 0, -- os.clock() of the last join request
	heroId = 0,
	team = "blue",
	mode = "",
	heroes = {}, -- id -> decoded hero
	list = {},
	objective = nil,
	chaos = nil,
	world = nil,
	at = 0, -- os.clock() of the last snapshot
}

local take = {
	scene = "",
	started = 0,
	cued = false,
	superAt = 0,
	payoff = false,
	ko = false,
	ending = 0,
	strike = nil, -- chaos strike sim position
	targetId = 0,
	superHits = {}, -- heroes the super hit (a knockout counts as the super's only for them)
}

local camera = {
	focus = nil :: Vector3?,
	distance = CAMERA_FAR,
	goal = CAMERA_FAR,
	subject = nil :: (() -> Vector3?)?,
}

local connections = {}

local function me()
	return match.heroes[match.heroId]
end

-- A hero of the other team (alive or just knocked out).
local function isFoe(hero, mine): boolean
	if not hero or not mine or hero.id == mine.id then
		return false
	end
	local def = S.CHARACTERS[hero.character]
	if not def or def.unit then
		return false
	end
	return hero.team ~= mine.team
end

local function isEnemy(hero, mine): boolean
	return isFoe(hero, mine) and hero.alive == true
end

local function distance(a, b): number
	return math.sqrt((a.pos.x - b.pos.x) ^ 2 + (a.pos.y - b.pos.y) ^ 2)
end

local function nearestEnemy()
	local mine = me()
	if not mine then
		return nil, math.huge
	end
	local best, bestDistance = nil, math.huge
	for _, hero in match.list do
		if isEnemy(hero, mine) and hero.form == "normal" then
			local d = distance(hero, mine)
			if d < bestDistance then
				best, bestDistance = hero, d
			end
		end
	end
	return best, bestDistance
end

-- How close an enemy must be for the bot AI to throw this hero's super
-- (the reach rule in Sim/bots.luau).
local function superReach(character: string): number
	local kit = S.KITS[character]
	if kit.super.type == "spin" then
		-- The spin moves (and drags people in) for 3 s: an enemy a step away gets caught.
		return (kit.super.radius + 1.4) / 0.75
	end
	return math.max(S.abilityRange(kit.super) * 0.7, 2.2)
end

local function introOnScreen(): boolean
	return App.screenGui:FindFirstChild("ModeIntro", true) ~= nil
end

local function mark(label: string, hook: string?)
	PilotBlox.mark(label, hook)
end

-- The take ends `after` seconds from now, and never before 5 s in
-- (or the scene's minTake).
local function endIn(after: number)
	local setup = SETUP[take.scene]
	local at = math.max(os.clock() + after, take.started + ((setup and setup.minTake) or 5))
	take.ending = math.max(take.ending, at)
end

local function onEvent(event)
	if take.scene == "" then
		return
	end
	local setup = SETUP[take.scene]
	local t = event.type
	if setup.moment == "super" then
		if
			t == "fire"
			and event.heroId == match.heroId
			and event.ability == "super"
			and take.superAt == 0
		then
			take.superAt = os.clock()
			mark("super", nil)
			camera.goal = setup.camPunch or CAMERA_PUNCH
		elseif take.superAt > 0 and os.clock() - take.superAt < 4 then
			local mine = me()
			if t == "hit" and event.sourceId == match.heroId and event.kind == setup.superKind then
				take.superHits[event.targetId] = true
				local target = match.heroes[event.targetId]
				-- (The abduction's moment is the pull itself, below.)
				if not take.payoff and take.scene ~= "abduct" and isFoe(target, mine) then
					take.payoff = true
					mark(take.scene, HOOKS[take.scene])
					endIn(3)
				end
			elseif t == "pulled" and event.sourceId == match.heroId then
				take.superHits[event.targetId] = true
			end
			if t == "pulled" and event.sourceId == match.heroId and not take.payoff then
				local target = match.heroes[event.targetId]
				if isFoe(target, mine) then
					take.payoff = true
					take.targetId = event.targetId
					mark("abducted", HOOKS.abduct)
					endIn(3)
				end
			end
		end
		if t == "death" and event.heroId == match.heroId and take.payoff then
			endIn(1.5) -- knocked out after the moment: nothing left to film
		end
		if
			t == "death"
			and event.killerId == match.heroId
			and take.superAt > 0
			and os.clock() - take.superAt < 2.5
			and take.superHits[event.heroId]
			and not take.ko
		then
			local victim = match.heroes[event.heroId]
			local def = victim and S.CHARACTERS[victim.character]
			if def and not def.unit then
				take.ko = true
				mark("knockout", "NOCAUTE com o super")
				endIn(3.5)
				camera.goal = CAMERA_FAR
			end
		end
	elseif setup.moment == "stomp" then
		if
			t == "chaos-warning"
			and event.kind == "farmer-stomp"
			and event.strikes
			and event.strikes[1]
		then
			take.strike = event.strikes[1].pos
			camera.goal = CAMERA_FAR
		elseif t == "explosion" and event.kind == "farmer-stomp" and not take.payoff then
			take.payoff = true
			mark("stomp", "O FAZENDEIRO pisou na arena")
			camera.goal = CAMERA_FAR + 4 -- back out: who got stomped, who got away
			endIn(2.2) -- the arena empties fast after the stomp
		end
	elseif setup.moment == "potato" then
		if t == "potato-boom" and not take.payoff then
			take.payoff = true
			mark(
				"potato_boom",
				if event.heroId == match.heroId
					then "A batata quente EXPLODIU na minha mão"
					else "A batata quente EXPLODIU na mão dele"
			)
			take.strike = event.pos
			camera.goal = CAMERA_NEAR + 4
			endIn(2.4) -- the blast, then the empty spot: cut early
		end
	end
end

table.insert(
	connections,
	Msg.OnClientEvent:Connect(function(message)
		if type(message) ~= "table" then
			return
		end
		if message.t == "welcome" then
			match.joined = true
			match.heroId = message.heroId
			match.team = message.team
			match.mode = message.mode
			match.heroes = {}
			match.list = {}
			match.at = 0
		elseif message.t == "snapshot" and match.joined then
			match.list = Net.decodeHeroes(match.heroes, message.heroes or {})
			match.objective = message.objective
			match.chaos = message.chaos
			match.world = message.match
			match.at = os.clock()
			for _, event in message.events or {} do
				local ok, err = pcall(onEvent, event)
				if not ok then
					warn("[showcase] " .. tostring(err))
				end
			end
		elseif message.t == "error" then
			match.joined = false
		end
	end)
)

-- The camera: the game's own pitch and heading, centred on the scene's subject.
local function direct(cf: CFrame, dt: number): CFrame?
	local subject = camera.subject and camera.subject()
	if not subject and SETUP[take.scene] and SETUP[take.scene].early then
		subject = camera.focus -- between matches (off camera): hold the last view
	end
	if not subject then
		camera.focus = nil
		return nil
	end
	-- Quicker while a super flies, slower (steadier) otherwise.
	local rate = if take.superAt > 0 and os.clock() - take.superAt < 2.5 then 8 else 4
	local k = 1 - math.exp(-rate * dt)
	camera.focus = if camera.focus then camera.focus:Lerp(subject, k) else subject
	camera.distance += (camera.goal - camera.distance) * (1 - math.exp(-3 * dt))
	-- From ground shown to distance, with the game's field of view and the
	-- frame's shape (portrait: the width is the short side).
	local view = workspace.CurrentCamera
	local size = view.ViewportSize
	local aspect = if size.Y > 0 then size.X / size.Y else 9 / 16
	local spread = 2 * math.tan(math.rad(view.FieldOfView / 2)) * math.min(1, aspect)
	local look = cf.LookVector
	return CFrame.lookAt(camera.focus - look * (camera.distance / spread), camera.focus)
end

local function toWorld(pos): Vector3
	return Coords.toWorld(pos.x, pos.y, 0.6)
end

-- Me and the enemy I am fighting, both in frame.
local function duelSubject(): Vector3?
	local mine = me()
	if not mine then
		return nil
	end
	local target = match.heroes[take.targetId]
	if not isFoe(target, mine) or distance(target, mine) > 9 then
		local nearest = nearestEnemy()
		target = nearest
		take.targetId = if nearest then nearest.id else 0
	end
	local at = toWorld(mine.pos)
	local setup = SETUP[take.scene]
	if target and target.alive and distance(target, mine) < 5 then
		at = at:Lerp(toWorld(target.pos), (setup and setup.pair) or 0.3)
	end
	return at
end

local function potatoSubject(): Vector3?
	if take.strike then
		return toWorld(take.strike)
	end
	local potato = match.objective
	local holder = potato and potato.holderId and match.heroes[potato.holderId]
	if holder then
		return toWorld(holder.pos)
	end
	local mine = me()
	return mine and toWorld(mine.pos)
end

local function stompSubject(): Vector3?
	if take.strike then
		return toWorld(take.strike)
	end
	local mine = me()
	return mine and toWorld(mine.pos)
end

local function inMatchOf(setup): boolean
	local mine = me()
	return match.joined
		and match.mode == setup.mode
		and mine ~= nil
		and mine.character == setup.character
end

-- Joins a training match the way the menu's "Treinar com bots" button does.
local function join(setup)
	App.selection.character = setup.character
	App.selection.mode = setup.mode
	match.joined = false
	match.heroes = {}
	match.list = {}
	match.requested = os.clock()
	App.play({
		training = true,
		mode = setup.mode,
		character = setup.character,
		botLevel = "medium",
	})
end

local function fresh(): boolean
	return match.at > 0 and os.clock() - match.at < 1
end

-- The moment of the scene is about to happen (checked off camera, in begin).
local function primed(setup): boolean
	local mine = me()
	if not (inMatchOf(setup) and fresh() and mine and mine.alive) or introOnScreen() then
		return false
	end
	if match.world and match.world.phase == "ended" then
		return false
	end
	if setup.moment == "super" then
		if mine.superCharge < 1 or mine.form ~= "normal" then
			return false
		end
		-- Healthy: a hurt bot backs off (its retreat rule) instead of going in.
		if mine.hp < mine.maxHp * 0.6 then
			return false
		end
		local _, d = nearestEnemy()
		-- Far enough for the super to show (setup.near), well inside its reach so
		-- the enemy is still there when the super is let go.
		return d >= (setup.near or 0) and d <= (setup.far or superReach(setup.character) * 0.75)
	elseif setup.moment == "potato" then
		local potato = match.objective
		if not potato or potato.holderId == nil then
			return false
		end
		local left = potato.fuseTicks / S.TICK_RATE
		return left <= 3.1 and left >= 1.9
	elseif setup.moment == "stomp" then
		local chaos = match.chaos
		return chaos ~= nil and chaos.kind == nil
	end
	return true
end

-- Warm-up: in a training match, with the game's camera on the hero.
function driver.ready(): boolean
	return match.joined and fresh() and me() ~= nil and not introOnScreen()
end

function driver.begin(id: string)
	take = {
		scene = id,
		started = os.clock(),
		cued = false,
		superAt = 0,
		payoff = false,
		ko = false,
		ending = 0,
		strike = nil,
		targetId = 0,
		superHits = {},
	}
	local setup = SETUP[id]
	if not setup then
		return
	end
	local deadline = os.clock() + BEGIN_LIMIT
	if setup.early then
		-- PilotBlox measures from the start of begin(): be on the duel already.
		camera.focus = nil
		camera.distance = (setup.camNear or CAMERA_NEAR) + 2
		camera.goal = setup.camNear or CAMERA_NEAR
		camera.subject = duelSubject
		PilotBlox.camera(direct)
		PilotBlox.subject(function(): Vector3?
			return camera.focus or (camera.subject and camera.subject())
		end)
	end
	-- Off camera: the scene's hero and mode, then wait for its moment.
	if setup.rejoin or not inMatchOf(setup) then
		join(setup)
	end
	while os.clock() < deadline and not primed(setup) do
		if not match.joined and os.clock() - match.requested > 8 then
			join(setup)
		end
		task.wait(0.05)
	end
	if not setup.early then
		camera.focus = nil
	end
	if setup.moment == "super" then
		camera.distance = (setup.camNear or CAMERA_NEAR) + 2
		camera.goal = setup.camNear or CAMERA_NEAR
		camera.subject = duelSubject
	elseif setup.moment == "potato" then
		camera.distance, camera.goal = CAMERA_NEAR + 6, CAMERA_NEAR
		camera.subject = potatoSubject
	else
		camera.distance, camera.goal = CAMERA_FAR, CAMERA_FAR
		camera.subject = stompSubject
	end
	PilotBlox.camera(direct)
	-- What PilotBlox measures as on screen: the point the camera centres on.
	PilotBlox.subject(function(): Vector3?
		return camera.focus or (camera.subject and camera.subject())
	end)
	take.started = os.clock()
end

function driver.step(): string?
	if take.scene == "" then
		-- Warm-up: get into a match (the menu is up at the start of the test).
		if not match.joined and os.clock() - match.requested > 8 then
			if not App.screenGui:FindFirstChildWhichIsA("GuiObject") then
				task.wait(0.5)
				return nil
			end
			join(FIRST)
		end
		task.wait(1)
		return nil
	end
	local setup = SETUP[take.scene]
	if take.ending > 0 and os.clock() >= take.ending then
		return "done"
	end
	if not take.cued then
		if setup.moment == "super" then
			if os.clock() - take.started < (setup.cueDelay or CUE_DELAY) then
				task.wait(0.05)
				return nil
			end
			take.cued = true
			return "stage:super"
		elseif setup.moment == "stomp" then
			take.cued = true
			return "stage:stomp"
		end
		take.cued = true
	end
	if setup.moment == "potato" and not take.payoff then
		-- Closer as the fuse runs out.
		local potato = match.objective
		if potato and potato.fuseTicks and potato.fuseTicks < S.TICK_RATE then
			camera.goal = CAMERA_PUNCH
		end
	end
	if
		take.superAt > 0
		and os.clock() - take.superAt > 1.3
		and camera.goal == (setup.camPunch or CAMERA_PUNCH)
	then
		camera.goal = CAMERA_FAR -- the reveal: who is left standing
	end
	if
		take.superAt > 0
		and not take.payoff
		and os.clock() - take.superAt > 3.5
		and take.ending == 0
	then
		take.ending = os.clock() + 0.5 -- the super missed: this take has no moment
	end
	if os.clock() - take.started > 16 and take.ending == 0 then
		take.ending = os.clock() + 0.5
	end
	task.wait(0.1)
	return nil
end

function driver.finish(_id: string)
	take.scene = ""
	camera.subject = nil
	camera.focus = nil
end

function driver.stop()
	PilotBlox.camera(nil)
	for _, connection in connections do
		connection:Disconnect()
	end
end

return driver
