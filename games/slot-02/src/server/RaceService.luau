--!strict
-- Server side of a run: start pad, checkpoints, finish, falls, hazards and
-- respawns, with the clock kept on the server.
--
-- Clients get "RaceState" updates: { state = "idle" | "running" |
-- "finished", startedAt, checkpoint, finishedMs?, best?, suspicious? }.
-- Times are Workspace:GetServerTimeNow() seconds so the HUD can run the
-- clock locally between updates.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ServerStorage.Common.Net)
local PlayerData = require(ServerStorage.Common.PlayerData)
local Telemetry = require(ServerStorage.Common.Telemetry)
local RaceRules = require(ReplicatedStorage.Shared.RaceRules)
local SegmentBuilder = require(script.Parent.SegmentBuilder)
local TowerService = require(script.Parent.TowerService)

local RaceService = {}

local VOID_HEIGHT = -40
local WATCH_SECONDS = 0.25
local FUNNEL = "run"

local runs: { [Player]: RaceRules.Run } = {}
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
	local day = tostring(TowerService.current().tower.day)
	local best = data and data.bestTime[day]
	if not run then
		Net.fire(player, "RaceState", { state = "idle", best = best })
		return
	end
	Net.fire(player, "RaceState", {
		state = if run.finished then "finished" else "running",
		startedAt = run.startedAt,
		checkpoint = run.checkpoint,
		finishedMs = run.finishedMs,
		suspicious = run.suspicious,
		best = best,
	})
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
local function respawn(player: Player)
	local clock = os.clock()
	if (respawnCooldown[player] or 0) > clock then
		return
	end
	respawnCooldown[player] = clock + 0.5
	local run = runs[player]
	if run and not run.finished then
		teleport(player, TowerService.respawnCFrame(run.checkpoint))
	else
		teleport(player, TowerService.current().spawn.CFrame + Vector3.new(0, 4, 0))
	end
end

local function padPosition(checkpoint: number): Vector3
	local built = TowerService.current()
	if checkpoint == 0 then
		return built.startPad.Position
	end
	return built.checkpoints[checkpoint].Position
end

local function onStart(player: Player)
	local run = runs[player]
	if run and not run.finished and run.checkpoint == 0 and now() - run.startedAt < 1 then
		return -- still standing on the pad; avoid restarting every touch
	end
	runs[player] = RaceRules.start(now())
	strikes[player] = 0
	Telemetry.funnelStep(player, FUNNEL, 1, "left_lobby")
	sendState(player)
end

local function onCheckpoint(player: Player, number: number, part: BasePart)
	local run = runs[player]
	if not run then
		return
	end
	local distance = (part.Position - padPosition(run.checkpoint)).Magnitude
	if RaceRules.reachCheckpoint(run, number, now(), distance) then
		Telemetry.funnelStep(player, FUNNEL, number + 1, "checkpoint_" .. number)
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
	if not RaceRules.finish(run, now(), distance) then
		return
	end
	local ms = run.finishedMs :: number
	Telemetry.funnelStep(player, FUNNEL, RaceRules.CHECKPOINTS + 2, "finished")
	Telemetry.event(player, "run_time_s", ms // 1000)

	local data = PlayerData.get(player)
	if data then
		local day = tostring(TowerService.current().tower.day)
		local previous = data.bestTime[day]
		if previous == nil then
			data.towersCompleted += 1
		end
		if not run.suspicious and (previous == nil or ms < previous) then
			data.bestTime[day] = ms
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
			Telemetry.event(player, "hazard_hit")
			respawn(player)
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
end

local function watchPlayers()
	while true do
		task.wait(WATCH_SECONDS)
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if not root then
				continue
			end
			if root.Position.Y < VOID_HEIGHT then
				Telemetry.event(player, "fall")
				respawn(player)
				continue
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
	end
end

function RaceService.start()
	Net.declare("RaceState")
	Net.declare("Notify")

	wireTower(TowerService.current())
	TowerService.changed:Connect(function(built)
		wireTower(built)
		for _, player in Players:GetPlayers() do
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

	local function onCharacter(player: Player, character: Model)
		character:WaitForChild("HumanoidRootPart", 10)
		local run = runs[player]
		if run and not run.finished then
			task.defer(teleport, player, TowerService.respawnCFrame(run.checkpoint))
		end
	end

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		PlayerData.waitFor(player)
		if player.Parent then
			sendState(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
		strikes[player] = nil
		respawnCooldown[player] = nil
	end)

	task.spawn(watchPlayers)
end

return RaceService
