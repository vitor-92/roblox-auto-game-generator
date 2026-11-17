--!nocheck
-- Online match driver (port of startOnline in drivers.ts): joins a room on the server,
-- turns welcomes and snapshots into worlds for the Game renderer, sends input 30 times a
-- second, predicts the player's own movement, and shows the chest / ranked result.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local S = require(ReplicatedStorage.Shared.Sim)
local Net = require(ReplicatedStorage.Shared.Net)
local Game = require(script.Parent.Game)
local Controls = require(script.Parent.Controls)
local Kit = require(script.Parent.UI.Kit)
local ShotPrediction = require(script.Parent.ShotPrediction)
local Locale = require(script.Parent.Locale)
local L = Locale.t

local function optionalUI(name)
	local m = script.Parent.UI:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, result = pcall(require, m)
	if not ok then
		warn("[Match] failed to load " .. name .. ": " .. tostring(result))
		return nil
	end
	return result
end
local Chest = optionalUI("Chest")
local TutorialCard = optionalUI("TutorialCard")

local Match = {}

local INPUT_SEND = 1 / S.TICK_RATE
local SNAPSHOT_INTERVAL = (1 / S.TICK_RATE) * Net.SNAPSHOT_EVERY_TICKS
local RESULT_PAUSE = 1.4
local MAX_PENDING_INPUTS = 60

local JoinRemote = Net.remote("Join")
local LeaveRemote = Net.remote("Leave")
local InputRemote = Net.remote("Input")
local EmoteRemote = Net.remote("Emote")
local TeamRemote = Net.remote("Team")
local MsgRemote = Net.remote("Msg")

local current -- the running match session, if any

local function statusBanner(App)
	local holder, body = Kit.card({
		Name = "Status",
		Size = UDim2.fromOffset(360, 70),
		Position = UDim2.fromScale(0.5, 0.12),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = App.screenGui,
	})
	local label = Kit.label({ Text = "", TextSize = 22, Size = UDim2.fromScale(1, 1), Parent = body })
	holder.Visible = false
	return {
		show = function(text)
			holder.Visible = text ~= nil
			label.Text = text or ""
		end,
		destroy = function()
			holder:Destroy()
		end,
	}
end

-- opts: { App, mode, character, training?, ranked?, create?, room?, botLevel?, equalLevels?, tutorial?, onMenu(message?) }
function Match.start(opts)
	Match.stop()
	local App = opts.App
	local session = { closed = false, connections = {} }
	current = session

	local welcome = nil
	local gameView, controls = nil, nil
	local heroes = {}
	local names, botSeats, looks = {}, {}, {}
	local seq = 0
	local pending = {}
	local lastSnapshotAt = 0
	local lastSendAt = 0
	local start = os.clock()
	local endedAt = nil
	local reward = nil
	local chest = if Chest then Chest.new(App) else nil
	local chestOpen = false
	local status = statusBanner(App)
	local tutorialCard = nil
	local tutorialDoneSent = false
	local rankedToast = nil
	local shots = ShotPrediction.new()

	local function resetGame()
		if controls then
			controls:destroy()
			controls = nil
		end
		if gameView then
			gameView:destroy()
			gameView = nil
		end
	end

	local function showChestWhenReady()
		if not reward or not endedAt or not chest then
			return
		end
		local ready = reward
		reward = nil
		task.delay(math.max(0, RESULT_PAUSE - (os.clock() - endedAt)), function()
			if session.closed then
				return
			end
			chestOpen = true
			if gameView then
				gameView:holdEndActions()
			end
			chest:show(ready.reward, ready.profile, function()
				chestOpen = false
				if gameView then
					gameView:releaseEndActions()
				end
			end)
		end)
	end

	local function showRanked(result)
		if rankedToast then
			rankedToast:Destroy()
		end
		local before = S.rankOf(result.before)
		local after = S.rankOf(result.after)
		local up = result.delta > 0
		local holder, body = Kit.card({
			Name = "RankedResult",
			Size = UDim2.fromOffset(380, 92),
			Position = UDim2.fromScale(0.5, 0.03),
			AnchorPoint = Vector2.new(0.5, 0),
			color = if up then Color3.fromHex("d8f5c8") elseif result.delta < 0 then Color3.fromHex("ffd6d6") else nil,
			Parent = App.screenGui,
		})
		local beforeName, afterName = Locale.rankName(before), Locale.rankName(after)
		local change = if after.name ~= before.name then `\n{beforeName} → {afterName}` else ""
		Kit.label({
			Text = `{after.tier.icon or "🏆"} `
				.. L("{delta} pontos · {rank} · {points} pts", { delta = `{if up then "+" else ""}{result.delta}`, rank = afterName, points = result.after })
				.. change,
			TextSize = 20,
			Size = UDim2.fromScale(1, 1),
			Parent = body,
		})
		rankedToast = holder
	end

	local function leaveToMenu(message)
		if session.closed then
			return
		end
		Match.stop()
		if opts.onMenu then
			opts.onMenu(message)
		end
	end

	local function worldFrom(snapshot, decoded)
		return {
			tick = snapshot.tick,
			arena = welcome.arena,
			heroes = decoded,
			projectiles = snapshot.projectiles or {},
			zones = snapshot.zones or {},
			obstacles = welcome.obstacles or {},
			bushes = welcome.bushes or {},
			match = snapshot.match,
			objective = snapshot.objective,
			chaos = snapshot.chaos,
			events = snapshot.events or {},
			nextId = 0,
			rngState = 1,
			waiting = snapshot.waiting,
		}
	end

	local function onSnapshot(message)
		local decoded = Net.decodeHeroes(heroes, message.heroes or {})
		local alive = {}
		for _, h in decoded do
			alive[h.id] = true
		end
		for id in heroes do
			if not alive[id] then
				heroes[id] = nil
			end
		end
		if message.names then
			names = Net.fromIdMap(message.names)
		end
		if message.bots then
			botSeats = message.bots
		end
		if message.looks then
			looks = Net.fromIdMap(message.looks)
		end
		status.show(if message.waiting then "🏆 " .. L("RANQUEADA — Procurando jogadores… {n}s", { n = message.waiting }) else nil)
		local world = worldFrom(message, decoded)
		if world.match and world.match.phase == "ended" and not endedAt then
			endedAt = os.clock()
			showChestWhenReady()
		end
		if not gameView then
			gameView = Game.new({
				App = App,
				world = world,
				playerId = welcome.heroId,
				viewerTeam = welcome.team,
				names = names,
				botSeats = botSeats,
				looks = looks,
				roomCode = welcome.roomCode,
				roomBotLevel = welcome.botLevel,
				roomEqualLevels = welcome.equalLevels,
				onSwitchTeam = if welcome.roomCode then function(team)
					TeamRemote:FireServer(team)
				end else nil,
				onEmote = function(emote)
					EmoteRemote:FireServer(emote)
				end,
				modeIntro = not welcome.tutorial,
				onPlayAgain = function()
					-- Online rooms restart by themselves; training starts a fresh one.
					if welcome.training then
						Match.start(opts)
					end
				end,
				onMenu = function()
					leaveToMenu(nil)
				end,
				pausable = welcome.training or welcome.tutorial,
				onPauseChange = function(open)
					if welcome.training or welcome.tutorial then
						task.spawn(App.api, "pause", { paused = open })
					end
				end,
			})
			controls = Controls.new(gameView, App.screenGui, App.selection.superKey, gameView:superButton())
			gameView.shotPrediction = shots
			gameView.onSuper = function()
				if controls then
					controls:pressSuper()
				end
			end
		else
			gameView:snapshotPrevious()
			gameView:setWorld(world)
			gameView.names = names
			gameView.botSeats = botSeats
			if message.looks then
				gameView:setLooks(looks)
			end
		end
		gameView:handleEvents(world.events, os.clock() - start)
		local ack = message.acks and message.acks[tostring(welcome.heroId)]
		if ack then
			local keep = {}
			for _, p in pending do
				if p.seq > ack then
					table.insert(keep, p)
				end
			end
			pending = keep
			shots:ack(ack)
		end
		lastSnapshotAt = os.clock()

		if message.tutorial and TutorialCard then
			if not tutorialCard then
				tutorialCard = TutorialCard.new(App, function()
					leaveToMenu(nil)
				end)
			end
			tutorialCard:show(message.tutorial.step)
			if message.tutorial.step == "done" and not tutorialDoneSent then
				tutorialDoneSent = true
				App.meta.tutorialDone = true
				task.spawn(App.api, "tutorialDone")
			end
		end
	end

	table.insert(session.connections, MsgRemote.OnClientEvent:Connect(function(message)
		if session.closed or type(message) ~= "table" then
			return
		end
		local t = message.t
		if t == "snapshot" then
			if welcome then
				local ok, err = pcall(onSnapshot, message)
				if not ok then
					warn("[Match] snapshot failed: " .. tostring(err))
				end
			end
		elseif t == "welcome" then
			seq = 0
			pending = {}
			welcome = message
			heroes = {}
			shots:reset()
			names = Net.fromIdMap(message.names)
			botSeats = message.bots or {}
			looks = Net.fromIdMap(message.looks)
			endedAt = nil
			if rankedToast then
				rankedToast:Destroy()
				rankedToast = nil
			end
			status.show(if message.waiting then "🏆 " .. L("RANQUEADA — Procurando jogadores… {n}s", { n = message.waiting }) else nil)
			resetGame()
		elseif t == "progress" then
			App.setProfile(message.profile)
			reward = { reward = message.reward, profile = message.profile }
			showChestWhenReady()
		elseif t == "ranked" then
			App.setProfile(message.profile)
			showRanked(message.result)
		elseif t == "purchase" then
			App.setProfile(message.profile)
		elseif t == "error" then
			-- Server errors carry the Portuguese text, and optionally a `key` with `vars` to fill in.
			leaveToMenu(L(message.key or message.message, message.vars))
		end
		App.messageReceived:fire(message)
	end))

	table.insert(session.connections, RunService.RenderStepped:Connect(function(frameDt)
		if session.closed or not gameView or not controls then
			return
		end
		local now = os.clock()
		local player = gameView:player()
		controls:setVisible(not gameView:matchOver())
		if now - lastSendAt >= INPUT_SEND and player and player.alive then
			local away = gameView:menuOpen() or chestOpen
			local input = if away then { move = { x = 0, y = 0 }, aim = { x = 0, y = 0 }, attack = false, super = false } else controls:read()
			if away then
				controls:hideAim()
			end
			seq += 1
			local flags = (if input.attack then Net.ATTACK else 0) + (if input.super then Net.SUPER else 0)
			InputRemote:FireServer(input.move.x, input.move.y, input.aim.x, input.aim.y, flags, seq)
			lastSendAt = now
			table.insert(pending, { seq = seq, move = S.clampLength(input.move, 1) })
			if #pending > MAX_PENDING_INPUTS then
				pending = {}
			end
			session.lastMove = input.move
			session.sentInput = input
			session.sentSeq = seq
		end
		if not (player and player.alive) then
			controls:hideAim()
		end
		local sent = nil
		if session.sentSeq == seq and session.sentInput then
			sent = session.sentInput
			session.sentInput = nil
		end
		local predicted = nil
		if player and player.alive and S.predictMovement then
			local moves = {}
			for i, p in pending do
				moves[i] = p.move
			end
			local ok, result = pcall(S.predictMovement, gameView.world, player, moves)
			if ok and result then
				predicted = result
				local m = session.lastMove
				predicted.moving = m ~= nil and (m.x ~= 0 or m.y ~= 0)
			end
		end
		gameView:setPrediction(predicted)
		if sent and player and predicted then
			local ghost = table.clone(player)
			ghost.pos = { x = predicted.pos.x, y = predicted.pos.y }
			shots:fire(gameView.world, ghost, sent, seq, now)
		end
		if player then
			shots:update(gameView.world, player.id, frameDt, now)
		end
		local alpha = math.min(1, (now - lastSnapshotAt) / SNAPSHOT_INTERVAL)
		gameView:render(alpha, frameDt, now - start)
	end))

	session.stop = function()
		session.closed = true
		for _, c in session.connections do
			c:Disconnect()
		end
		LeaveRemote:FireServer()
		if chest then
			pcall(chest.close, chest)
		end
		if tutorialCard then
			pcall(tutorialCard.destroy, tutorialCard)
		end
		if rankedToast then
			rankedToast:Destroy()
		end
		status.destroy()
		resetGame()
	end

	status.show(if opts.ranked then L("Procurando partida ranqueada…") else L("Procurando partida…"))
	JoinRemote:FireServer({
		mode = opts.mode,
		character = opts.character,
		room = opts.room,
		create = opts.create,
		botLevel = opts.botLevel,
		equalLevels = opts.equalLevels,
		ranked = opts.ranked,
		training = opts.training,
		tutorial = opts.tutorial,
	})
end

function Match.stop()
	if current then
		local s = current
		current = nil
		s.stop()
	end
end

function Match.running()
	return current ~= nil
end

return Match
