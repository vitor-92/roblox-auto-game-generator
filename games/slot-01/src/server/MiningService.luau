--!strict
-- Mining, selling and upgrades for Meteor Rush. The client only says
-- "I hit this meteor" or "buy this upgrade"; reach, swing rate, damage,
-- prices and balances are all decided here.
--
-- Remotes:
--   Mine(meteor)        RemoteEvent, client -> server
--   Upgrade(item)       RemoteFunction -> { ok, error?, stats }
--   Stats               RemoteEvent, server -> client: { coins, backpack,
--                       capacity, levels, damage }
-- Selling: touching the base with ore in the backpack sells it all.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ServerStorage.Common.Net)
local PlayerData = require(ServerStorage.Common.PlayerData)
local Telemetry = require(ServerStorage.Common.Telemetry)
local Config = require(ReplicatedStorage.Shared.Config)
local MeteorRules = require(ReplicatedStorage.Shared.MeteorRules)
local MeteorService = require(script.Parent.MeteorService)

local MiningService = {}

local SELL_COOLDOWN = 1
local ITEMS = { "pickaxe", "backpack", "boots", "radar" }

local lastSwing: { [Player]: number } = {}
local lastSell: { [Player]: number } = {}

local function statsFor(player: Player): { [string]: any }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	return {
		coins = data.coins,
		backpack = data.backpack,
		capacity = MeteorRules.value(Config.equipment.backpack, data.levels.backpack),
		levels = data.levels,
		damage = MeteorRules.value(Config.equipment.pickaxe, data.levels.pickaxe),
	}
end

local function sendStats(player: Player)
	local stats = statsFor(player)
	if stats then
		Net.fire(player, "Stats", stats)
	end
end

local function applyWalkSpeed(player: Player)
	local data = PlayerData.get(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if data and humanoid then
		humanoid.WalkSpeed = MeteorRules.value(Config.equipment.boots, data.levels.boots)
	end
end

local function isMeteor(value: any): boolean
	return typeof(value) == "Instance"
		and value:IsA("BasePart")
		and CollectionService:HasTag(value, MeteorService.TAG)
end

local function onMine(player: Player, meteor: BasePart)
	local data = PlayerData.get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not data or not root or not root:IsA("BasePart") then
		return
	end
	local clock = os.clock()
	-- 80% of the client's swing interval: network jitter can bunch two
	-- legit swings together, and dropping them feels like lag.
	if clock - (lastSwing[player] or 0) < Config.mining.swingSeconds * 0.8 then
		return
	end
	local distance = (root.Position - meteor.Position).Magnitude
	if not MeteorRules.inReach(distance, meteor.Size.X, Config.mining.reach) then
		return
	end
	lastSwing[player] = clock
	local damage = MeteorRules.value(Config.equipment.pickaxe, data.levels.pickaxe)
	if MeteorService.damage(player, meteor, damage) == 0 then
		-- Broken: the reward changed the backpack.
		sendStats(player)
	end
end

local function sell(player: Player)
	local data = PlayerData.get(player)
	local clock = os.clock()
	if not data or data.backpack.units == 0 or clock - (lastSell[player] or 0) < SELL_COOLDOWN then
		return
	end
	lastSell[player] = clock
	local coins, empty = MeteorRules.sell(data.backpack)
	data.backpack = empty
	data.coins += coins
	Telemetry.event(player, "sell", coins)
	Net.fire(player, "Notify", `Sold ore for {coins} coins`, "success")
	sendStats(player)
end

local function upgrade(player: Player, item: string): { [string]: any }
	local data = PlayerData.get(player)
	if not data then
		return { ok = false, error = "Still loading" }
	end
	local ok, levels, coins, err =
		MeteorRules.upgrade(data.levels, data.coins, item, Config.equipment)
	if ok then
		data.levels = levels
		data.coins = coins
		Telemetry.event(player, `upgrade_{item}`, levels[item])
		if item == "boots" then
			applyWalkSpeed(player)
		end
	end
	sendStats(player)
	return { ok = ok, error = err, stats = statsFor(player) }
end

function MiningService.start()
	Net.declare("Stats")
	Net.declare("Notify")
	-- Validators run before the handler; rate limit sits above swingSeconds
	-- so legit swings are never dropped by the token bucket.
	Net.on("Mine", { isMeteor }, onMine, { rate = 6, burst = 8 })
	Net.handle("Upgrade", { Net.t.oneOf(ITEMS) }, upgrade, { rate = 3, burst = 5 })

	local base = Workspace:WaitForChild("Map"):WaitForChild("Base") :: BasePart
	base.Touched:Connect(function(hit: BasePart)
		local model = hit:FindFirstAncestorOfClass("Model")
		local player = model and Players:GetPlayerFromCharacter(model)
		if player then
			sell(player)
		end
	end)

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid", 10)
			applyWalkSpeed(player)
		end)
		PlayerData.waitFor(player)
		if player.Parent then
			applyWalkSpeed(player)
			sendStats(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastSwing[player] = nil
		lastSell[player] = nil
	end)
end

return MiningService
