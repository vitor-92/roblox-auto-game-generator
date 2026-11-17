--!strict
-- Server side of a run: start pad, checkpoints, finish, falls, hazards and
-- respawns, with the clock kept on the server.
--
-- Clients get "RaceState" updates: { state = "idle" | "running" |
-- "finished", startedAt, checkpoint, finishedMs?, best?, suspicious? }.
-- Times are Workspace:GetServerTimeNow() seconds so the HUD can run the
-- clock locally between updates.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Metrics = require(ServerStorage.Common.Metrics)
local Monetization = require(ServerStorage.Common.Monetization)
local Net = require(ServerStorage.Common.Net)
local StreakRules = require(ServerStorage.Common.DailyReward.Core)
local PlayerData = require(ServerStorage.Common.PlayerData)
local Telemetry = require(ServerStorage.Common.Telemetry)
local Config = require(ReplicatedStorage.Shared.Config)
local RaceRules = require(ReplicatedStorage.Shared.RaceRules)
local Rewards = require(ReplicatedStorage.Shared.Rewards)
local SegmentBuilder = require(script.Parent.SegmentBuilder)
local EndlessService = require(script.Parent.EndlessService)
local Products = require(script.Parent.Products)
local RankService = require(script.Parent.RankService)
local TowerService = require(script.Parent.TowerService)

local RaceService = {}

local KEEP_BEST_DAYS = 14

local VOID_HEIGHT = -40
local WATCH_SECONDS = 0.25
local FUNNEL = "run"

local runs: { [Player]: RaceRules.Run } = {}
local funnelIds: { [Player]: string } = {} -- analytics session per run
local furthest: { [Player]: number } = {} -- furthest segment completed this run
local stuck: { [Player]: { segment: number, falls: number } } = {} -- for the skip offer
local runEarned: { [Player]: number } = {} -- coins earned this run before multipliers
local strikes: { [Player]: number } = {}
local respawnCooldown: { [Player]: number } = {}

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function playerFromHit(hit: BasePart): Player?
	local model = hit:FindFirstAncestorOfClass("Model")
	return if model then Players:GetPlayerFromCharacter(model) else nil
end

local function sendState(player: Player)
	local run = runs[player]
	local data = PlayerData.get(player)
	local today = TowerService.current().tower.day
	local best = data and data.bestTime[tostring(today)]
	local streak = 0
	if data then
		local state = data.towerStreak
		streak = Rewards.activeStreak(state.lastDay, state.streak, today)
	end
	if not run then
		Net.fire(player, "RaceState", {
			state = "idle",
			best = best,
			streak = streak,
			skips = if data then data.skipCredits else 0,
		})
		return
	end
	Net.fire(player, "RaceState", {
		state = if run.finished then "finished" else "running",
		startedAt = run.startedAt,
		checkpoint = run.checkpoint,
		finishedMs = run.finishedMs,
		suspicious = run.suspicious,
		best = best,
		streak = streak,
		assisted = run.assisted,
		skips = if data then data.skipCredits else 0,
		-- What VIP would have added to this run, shown on the result screen.
		vipBonus = if run.finished and Products.coinMultiplier(player) == 1
			then (runEarned[player] or 0) * (Config.vipCoinMultiplier - 1)
			else nil,
	})
end

local function sendCoins(player: Player)
	local data = PlayerData.get(player)
	if data then
		Net.fire(player, "Coins", data.coins)
	end
end

local function addCoins(player: Player, amount: number, reason: string)
	local data = PlayerData.get(player)
	if not data or amount <= 0 then
		return
	end
	runEarned[player] = (runEarned[player] or 0) + amount
	amount *= Products.coinMultiplier(player)
	data.coins += amount
	Telemetry.event(player, "coins_" .. reason, amount)
	sendCoins(player)
end

-- Per-segment stats, by segment type, in the daily Metrics:
--   seg_done_<type>  segments completed
--   seg_fall_<type>  falls and hazard hits while on it
--   seg_quit_<type>  runs abandoned on it (restart, leave, new tower)
--   seg_skip_<type>  paid skips used while on it
-- Fall rate = fall / (done + quit); quit rate = quit / (done + quit).
local function segmentType(index: number): string?
	local segment = TowerService.current().tower.segments[index]
	return segment and segment.type
end

local function recordCurrent(player: Player, stat: string)
	local run = runs[player]
	if not run or run.finished then
		return
	end
	local kind = segmentType((furthest[player] or 0) + 1)
	if kind then
		Metrics.add(`seg_{stat}_{kind}`)
	end
end

local function onSegment(player: Player, index: number)
	local run = runs[player]
	local data = PlayerData.get(player)
	-- No `finished` check: the top landing is both the finish and segment
	-- 25, and Roblox does not order the two Touched handlers.
	if not run or not data then
		return
	end
	for _, completed in RaceRules.completedSegments(furthest[player] or 0, index) do
		local kind = segmentType(completed)
		if kind then
			Metrics.add("seg_done_" .. kind)
		end
		furthest[player] = completed
	end
	local day = TowerService.current().tower.day
	local paid, progress = Rewards.segment(data.dayProgress, day, index, Config.coins)
	data.dayProgress = progress
	addCoins(player, paid, "segment")
end

local function teleport(player: Player, cframe: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(cframe)
		local root = rootOf(player)
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

-- Sends the player back to their last checkpoint, or the start pad.
-- Returns false when skipped because the player was just respawned.
-- Where a player in a run goes back to: their last checkpoint, or, with
-- "checkpoints everywhere" active today, the last landing they reached
-- (which makes the run assisted).
local function respawnTarget(player: Player, run: RaceRules.Run): CFrame
	local data = PlayerData.get(player)
	local reached = furthest[player] or 0
	local built = TowerService.current()
	if data and data.checkpointsDay == built.tower.day and reached > 0 then
		local checkpointSegment = built.tower.checkpoints[run.checkpoint] or 0
		if reached > checkpointSegment then
			run.assisted = true
			local landing = built.segmentLandings[reached]
			return landing.CFrame + Vector3.new(0, landing.Size.Y / 2 + 3, 0)
		end
	end
	return TowerService.respawnCFrame(run.checkpoint)
end

local function respawn(player: Player): boolean
	local clock = os.clock()
	if (respawnCooldown[player] or 0) > clock then
		return false
	end
	respawnCooldown[player] = clock + 0.5
	local run = runs[player]
	if run and not run.finished then
		teleport(player, respawnTarget(player, run))
	else
		teleport(player, TowerService.current().spawn.CFrame + Vector3.new(0, 4, 0))
	end
	return true
end

-- After several falls on the same segment, offer a skip (or remind the
-- player of skips they already own). Once per segment per run.
local function offerSkipIfStuck(player: Player)
	local run = runs[player]
	if not run or run.finished or run.checkpoint >= RaceRules.CHECKPOINTS then
		return
	end
	local segment = (furthest[player] or 0) + 1
	local entry = stuck[player]
	if not entry or entry.segment ~= segment then
		entry = { segment = segment, falls = 0 }
		stuck[player] = entry
	end
	entry.falls += 1
	if entry.falls ~= Config.offers.skipAfterFalls then
		return
	end
	local data = PlayerData.get(player)
	if data and data.skipCredits > 0 then
		Net.fire(player, "Notify", "Stuck? Press Skip to use one of your skips", "info")
	else
		Monetization.promptProduct(player, "skipStage", "five_falls")
	end
end

-- A fall into the void or a hazard hit: count it against the segment the
-- player was on, then send them back.
local function fell(player: Player, reason: string)
	-- Record before respawning, while the run still points at the segment;
	-- skip repeats inside the respawn cooldown (one hit, several touches).
	if (respawnCooldown[player] or 0) > os.clock() then
		return
	end
	if EndlessService.handleFall(player) then
		respawnCooldown[player] = os.clock() + 0.5
		Telemetry.event(player, "endless_" .. reason)
		return
	end
	Telemetry.event(player, reason)
	recordCurrent(player, "fall")
	respawn(player)
	offerSkipIfStuck(player)
end

local function padPosition(checkpoint: number): Vector3
	local built = TowerService.current()
	if checkpoint == 0 then
		return built.startPad.Position
	end
	return built.checkpoints[checkpoint].Position
end

-- Shortest believable run on today's tower, from the straight lines
-- between the start pad, the checkpoints and the finish.
local function routeMinSeconds(): number
	local built = TowerService.current()
	local points = { built.startPad.Position }
	for number = 1, RaceRules.CHECKPOINTS do
		table.insert(points, built.checkpoints[number].Position)
	end
	table.insert(points, built.finish.Position)
	local distances = {}
	for index = 2, #points do
		table.insert(distances, (points[index] - points[index - 1]).Magnitude)
	end
	return RaceRules.minRunSeconds(distances)
end

local function onStart(player: Player)
	EndlessService.leave(player)
	local run = runs[player]
	if run and not run.finished and run.checkpoint == 0 and (furthest[player] or 0) == 0 then
		-- Still on or near the pad: walking on it keeps firing Touched. Just
		-- restart the clock, so it runs from when the player leaves the pad,
		-- without counting a quit or a new funnel attempt.
		run.startedAt = now()
		run.checkpointAt = run.startedAt
		return
	end
	recordCurrent(player, "quit") -- restarting abandons an unfinished run
	runs[player] = RaceRules.start(now())
	furthest[player] = 0
	stuck[player] = nil
	runEarned[player] = 0
	strikes[player] = 0
	funnelIds[player] = HttpService:GenerateGUID(false)
	Telemetry.funnelStep(player, FUNNEL, funnelIds[player], 1, "left_lobby")
	sendState(player)
end

local function onCheckpoint(player: Player, number: number, part: BasePart)
	local run = runs[player]
	if not run then
		return
	end
	local distance = (part.Position - padPosition(run.checkpoint)).Magnitude
	if RaceRules.reachCheckpoint(run, number, now(), distance) then
		Telemetry.funnelStep(player, FUNNEL, funnelIds[player], number + 1, "checkpoint_" .. number)
		Net.fire(player, "Notify", `Checkpoint {number}/{RaceRules.CHECKPOINTS}`, "info")
		sendState(player)
	end
end

local function onFinish(player: Player, part: BasePart)
	local run = runs[player]
	if not run then
		return
	end
	local distance = (part.Position - padPosition(run.checkpoint)).Magnitude
	if not RaceRules.finish(run, now(), distance, routeMinSeconds()) then
		return
	end
	local ms = run.finishedMs :: number
	Telemetry.funnelStep(player, FUNNEL, funnelIds[player], RaceRules.CHECKPOINTS + 2, "finished")
	Telemetry.event(player, "run_time_s", ms // 1000)

	local data = PlayerData.get(player)
	if data then
		local today = TowerService.current().tower.day
		local day = tostring(today)
		local previous = data.bestTime[day]

		-- The streak's lastDay, not bestTime, marks the first finish of the
		-- day: suspicious runs set no best time but must still use up the bonus.
		local firstToday, streakState = StreakRules.claim(data.towerStreak, today)
		if firstToday then
			data.towerStreak = streakState
			data.towersCompleted += 1
			if streakState.lostStreak then
				Telemetry.event(player, "streak_lost", streakState.lostStreak)
			end
			Telemetry.event(player, "streak_day", streakState.streak)
			if streakState.streak > 1 then
				Net.fire(player, "Notify", `{streakState.streak} days in a row!`, "success")
			end
		end
		if run.suspicious then
			-- Exploit protection: impossible runs never mint coins.
			Net.fire(player, "Notify", "Run flagged as impossible: no coins", "warning")
		else
			local pays, finishPay = Rewards.finishPays(data.finishPay, today, Config.coins)
			data.finishPay = finishPay
			if pays then
				addCoins(
					player,
					Rewards.finish(firstToday, data.towerStreak.streak, Config.coins),
					"finish"
				)
			else
				Net.fire(
					player,
					"Notify",
					"Daily coin limit for finishes reached; times still count",
					"info"
				)
			end
		end
		if RaceRules.isRankable(run) then
			-- The tower's day, not the clock: a finish just after midnight
			-- on yesterday's tower belongs on yesterday's board.
			RankService.submit(player, ms, today)
		end
		if RaceRules.isRankable(run) and (previous == nil or ms < previous) then
			data.bestTime[day] = ms
			RaceRules.pruneDays(data.bestTime, TowerService.current().tower.day, KEEP_BEST_DAYS)
			Net.fire(player, "Notify", `New best: {RaceRules.formatTime(ms)}!`, "success")
		else
			Net.fire(player, "Notify", `Finished in {RaceRules.formatTime(ms)}`, "success")
		end
	end
	if run.suspicious then
		Telemetry.event(player, "run_suspicious")
	end
	sendState(player)
end

local function connectTouch(part: BasePart, handler: (player: Player, part: BasePart) -> ())
	part.Touched:Connect(function(hit: BasePart)
		local player = playerFromHit(hit)
		if player then
			handler(player, part)
		end
	end)
end

local hazardsConnected: { [BasePart]: boolean } = {}

local function watchHazard(instance: Instance)
	if not instance:IsA("BasePart") or hazardsConnected[instance] then
		return
	end
	local part = instance :: BasePart
	hazardsConnected[part] = true
	connectTouch(part, function(player)
		-- Lasers drop the tag while off, so check it at touch time.
		if CollectionService:HasTag(part, SegmentBuilder.HAZARD_TAG) then
			fell(player, "hazard_hit")
		end
	end)
	part.Destroying:Connect(function()
		hazardsConnected[part] = nil
	end)
end

local function wireTower(built: TowerService.Built)
	connectTouch(built.startPad, onStart)
	for number, part in built.checkpoints do
		connectTouch(part, function(player)
			onCheckpoint(player, number, part)
		end)
	end
	connectTouch(built.finish, onFinish)
	for index, landing in built.segmentLandings do
		connectTouch(landing, function(player)
			onSegment(player, index)
		end)
	end
end

-- Touched only fires when contact starts, and not for parts moved by
-- setting CFrame, so a laser switching on around a player or a spinner
-- sweeping one standing still would be missed. Poll for overlaps too.
local hazardParams = OverlapParams.new()
hazardParams.FilterType = Enum.RaycastFilterType.Include

local function touchingHazard(root: BasePart): boolean
	local hazards = CollectionService:GetTagged(SegmentBuilder.HAZARD_TAG)
	if #hazards == 0 then
		return false
	end
	hazardParams.FilterDescendantsInstances = hazards
	return #Workspace:GetPartsInPart(root, hazardParams) > 0
end

local function watchPlayer(player: Player)
	local root = rootOf(player)
	if not root then
		return
	end
	if root.Position.Y < VOID_HEIGHT then
		fell(player, "fall")
		return
	end
	if touchingHazard(root) then
		fell(player, "hazard_hit")
		return
	end
	local run = runs[player]
	if run and not run.finished and not run.suspicious then
		local velocity = root.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		local count, flag = RaceRules.speedSample(strikes[player] or 0, speed)
		strikes[player] = count
		if flag then
			run.suspicious = true
		end
	end
end

local function watchPlayers()
	while true do
		task.wait(WATCH_SECONDS)
		for _, player in Players:GetPlayers() do
			-- One player's error must not stop fall and hazard checks for all.
			local ok, err = pcall(watchPlayer, player)
			if not ok then
				warn("[RaceService] watch failed for", player.UserId, err)
			end
		end
	end
end

-- Uses one skip: moves the player to the next checkpoint. Returns false
-- when there is no run to skip in.
local function useSkip(player: Player): boolean
	local run = runs[player]
	if not run then
		return false
	end
	local reached = RaceRules.skip(run, now())
	if not reached then
		return false
	end
	local built = TowerService.current()
	recordCurrent(player, "skip")
	furthest[player] = math.max(furthest[player] or 0, built.tower.checkpoints[reached])
	Telemetry.event(player, "skip_used")
	Telemetry.funnelStep(player, FUNNEL, funnelIds[player], reached + 1, "checkpoint_" .. reached)
	teleport(player, TowerService.respawnCFrame(reached))
	Net.fire(player, "Notify", `Skipped to checkpoint {reached} (run not ranked)`, "info")
	sendState(player)
	return true
end

-- Player pressed Skip: spend a stored credit, or offer the product.
local function onSkipPressed(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	if data.skipCredits > 0 then
		if useSkip(player) then
			data.skipCredits -= 1
			sendState(player)
		end
	else
		Monetization.promptProduct(player, "skipStage", "button")
	end
end

function RaceService.start()
	Net.declare("RaceState")
	Net.declare("Notify")
	Net.declare("Coins")
	-- Entering the endless tower abandons any daily run in progress.
	EndlessService.start({
		onEnter = function(player: Player)
			recordCurrent(player, "quit")
			runs[player] = nil
			sendState(player)
		end,
	})
	Net.on("UseSkip", {}, onSkipPressed, { rate = 1, burst = 2 })
	Net.on("OfferVip", {}, function(player: Player)
		Monetization.promptPass(player, "vip", "result")
	end, { rate = 1, burst = 2 })
	Products.useSkip = useSkip
	Products.sendState = sendState

	wireTower(TowerService.current())
	TowerService.changed:Connect(function(built)
		wireTower(built)
		for _, player in Players:GetPlayers() do
			recordCurrent(player, "quit")
			runs[player] = nil
			Net.fire(player, "Notify", "A new tower has risen!", "info")
			respawn(player)
			sendState(player)
		end
	end)

	for _, part in CollectionService:GetTagged(SegmentBuilder.HAZARD_TAG) do
		watchHazard(part)
	end
	CollectionService:GetInstanceAddedSignal(SegmentBuilder.HAZARD_TAG):Connect(watchHazard)

	-- Roblox moves a new character to the SpawnLocation only after its
	-- appearance loads, which happens after CharacterAdded. Teleporting
	-- before that gets overwritten, so wait for it (with a timeout).
	local function onCharacter(player: Player, character: Model)
		character:WaitForChild("HumanoidRootPart", 10)
		if not player:HasAppearanceLoaded() then
			local loaded = false
			local connection = player.CharacterAppearanceLoaded:Connect(function()
				loaded = true
			end)
			local deadline = os.clock() + 5
			while not loaded and os.clock() < deadline and character.Parent do
				task.wait(0.1)
			end
			connection:Disconnect()
		end
		task.wait()
		local run = runs[player]
		if run and not run.finished and player.Character == character then
			teleport(player, respawnTarget(player, run))
		end
	end

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		local data = PlayerData.waitFor(player)
		if player.Parent then
			sendState(player)
			sendCoins(player)
		end
		-- Returning after a broken streak: offer to save it, once a day.
		local today = TowerService.current().tower.day
		if
			data
			and data.streakOfferDay ~= today
			and Rewards.streakSave(data.towerStreak, today)
		then
			data.streakOfferDay = today
			task.delay(Config.offers.streakOfferDelay, function()
				if player.Parent then
					Net.fire(
						player,
						"Notify",
						`Your {data.towerStreak.streak}-day streak broke. Save it?`,
						"warning"
					)
					Monetization.promptProduct(player, "saveStreak", "return")
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		recordCurrent(player, "quit")
		runs[player] = nil
		furthest[player] = nil
		stuck[player] = nil
		runEarned[player] = nil
		strikes[player] = nil
		respawnCooldown[player] = nil
		funnelIds[player] = nil
	end)

	task.spawn(watchPlayers)
end

return RaceService
