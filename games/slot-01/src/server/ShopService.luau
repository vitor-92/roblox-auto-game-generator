--!strict
-- Seed Shop and Market. Stock comes from ShopRules (same in every server
-- for a restock window); the server checks stock, coins and that the
-- player stands at the counter.
--
-- Remotes:
--   BuySeed(plantId, quantity)  RemoteFunction -> { ok, error? }
--   SellAll()                   RemoteFunction -> { ok, coins?, error? }

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ServerStorage.Common.Net)
local PlayerData = require(ServerStorage.Common.PlayerData)
local Telemetry = require(ServerStorage.Common.Telemetry)
local Rng = require(ReplicatedStorage.CommonClient.Rng)
local Config = require(ReplicatedStorage.Shared.Config)
local GardenRules = require(ReplicatedStorage.Shared.GardenRules)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local GardenService = require(script.Parent.GardenService)
local PlotService = require(script.Parent.PlotService)

local ShopService = {}

local function atCounter(player: Player, stallName: string): boolean
	local map = Workspace:FindFirstChild("Map")
	local stall = map and map:FindFirstChild(stallName)
	local counter = stall and stall:FindFirstChild("Counter")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not counter or not counter:IsA("BasePart") or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - counter.Position).Magnitude <= Config.shop.reach
end

local function buySeed(player: Player, plantId: string, quantity: number): { [string]: any }
	local data = PlayerData.get(player)
	if not data then
		return { ok = false, error = "Still loading" }
	end
	if not atCounter(player, "SeedShop") then
		return { ok = false, error = "Walk to the Seed Shop" }
	end
	local window = ShopRules.window(os.time(), Config.shop.restockSeconds)
	local ok, shop, cost, err =
		ShopRules.buy(Config, Rng, data.shop, data.coins, window, plantId, quantity)
	if ok then
		data.shop = shop
		data.coins -= cost
		data.seeds[plantId] = (data.seeds[plantId] or 0) + quantity
		Telemetry.event(player, "buy_seed_" .. plantId, quantity)
		Telemetry.event(player, "coins_spent_seeds", cost)
	end
	GardenService.sendStats(player)
	return { ok = ok, error = err }
end

local function sellAll(player: Player): { [string]: any }
	local data = PlayerData.get(player)
	if not data then
		return { ok = false, error = "Still loading" }
	end
	if not atCounter(player, "Market") then
		return { ok = false, error = "Walk to the Market" }
	end
	if #data.fruits == 0 then
		return { ok = false, error = "No fruit to sell" }
	end
	local coins = GardenRules.totalValue(Config, data.fruits)
	data.fruits = {}
	data.coins += coins
	Telemetry.event(player, "sell", coins)
	GardenService.onboard(player, "sold")
	GardenService.sendStats(player)
	return { ok = true, coins = coins }
end

-- Quick travel from the HUD: to a stall's counter or back to the garden.
local function goTo(player: Player, place: string): { [string]: any }
	local character = player.Character
	if not character or not character:FindFirstChild("HumanoidRootPart") then
		return { ok = false }
	end
	if place == "Garden" then
		local spot = PlotService.spawnCFrame(player)
		if not spot then
			return { ok = false }
		end
		character:PivotTo(spot)
		return { ok = true }
	end
	local map = Workspace:FindFirstChild("Map")
	local stall = map and map:FindFirstChild(place)
	local counter = stall and stall:FindFirstChild("Counter")
	if not counter or not counter:IsA("BasePart") then
		return { ok = false }
	end
	-- Stand in front of the counter (plaza side), facing it.
	local spot = counter.Position + Vector3.new(0, 3, counter.Size.Z / 2 + 5)
	character:PivotTo(
		CFrame.lookAt(spot, Vector3.new(counter.Position.X, spot.Y, counter.Position.Z))
	)
	Telemetry.event(player, "goto_" .. string.lower(place))
	return { ok = true }
end

function ShopService.start()
	Net.handle(
		"GoTo",
		{ Net.t.oneOf({ "SeedShop", "Market", "Garden" }) },
		goTo,
		{ rate = 1, burst = 3 }
	)
	local ids = {}
	for id in Config.plants do
		table.insert(ids, id)
	end
	Net.handle(
		"BuySeed",
		{ Net.t.oneOf(ids), Net.t.integerRange(1, 50) },
		buySeed,
		{ rate = 5, burst = 8 }
	)
	Net.handle("SellAll", {}, sellAll, { rate = 2, burst = 3 })
end

return ShopService
