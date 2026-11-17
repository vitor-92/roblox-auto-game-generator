--!strict
-- Planting, growing and harvesting on the player's plot. Growth runs on
-- os.time, so it continues while the player is away. Tiles carry the
-- state clients draw from:
--   Plant (plantId), PlantedAt, ReadyAt (os.time), Mutations ("a,b").
--
-- Remotes:
--   Plant(index, plantId)  RemoteFunction -> { ok, error? }
--   Harvest(index)         RemoteFunction -> { ok, error? }
--   HarvestAll()           RemoteFunction -> { ok, count }
--   Stats                  RemoteEvent, server -> client (see statsFor)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Net = require(ServerStorage.Common.Net)
local PlayerData = require(ServerStorage.Common.PlayerData)
local Telemetry = require(ServerStorage.Common.Telemetry)
local Config = require(ReplicatedStorage.Shared.Config)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local GardenRules = require(ReplicatedStorage.Shared.GardenRules)
local PlotService = require(script.Parent.PlotService)

local GardenService = {}

local random = Random.new()

local function plantIds(): { string }
	local ids = {}
	for id in Config.plants do
		table.insert(ids, id)
	end
	return ids
end

-- Logs onboarding step `name` the first time this player reaches it.
function GardenService.onboard(player: Player, name: string)
	local data = PlayerData.get(player)
	local step = table.find(Config.onboardingSteps, name)
	if not data or not step or data.onboarding >= step then
		return
	end
	data.onboarding = step
	Telemetry.onboardingStep(player, step, name)
end

function GardenService.statsFor(player: Player): { [string]: any }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local planted = 0
	for _ in data.tiles do
		planted += 1
	end
	return {
		planted = planted,
		coins = data.coins,
		seeds = data.seeds,
		fruits = #data.fruits,
		fruitValue = GardenRules.totalValue(Config, data.fruits),
		maxFruits = Config.maxFruits,
		shop = data.shop,
		tileCount = data.tileCount,
		expansionCost = GardenRules.expansionCost(Config, data.tileCount),
		harvested = data.harvested,
		mutated = data.mutated,
		materials = data.materials,
		blocks = data.blocks,
		items = data.items,
		discovered = data.discovered,
		built = BuildRules.count(data.build),
		maxBlocks = Config.build.maxBlocks,
	}
end

function GardenService.sendStats(player: Player)
	local stats = GardenService.statsFor(player)
	if stats then
		Net.fire(player, "Stats", stats)
	end
end

-- Copies a saved tile onto its part so every client can draw it.
local function drawTile(player: Player, index: number)
	local data = PlayerData.get(player)
	local part = PlotService.tile(player, index)
	if not data or not part then
		return
	end
	local tile = data.tiles[tostring(index)]
	if tile and Config.plants[tile.p] then
		part:SetAttribute("Plant", tile.p)
		part:SetAttribute("PlantedAt", tile.at)
		part:SetAttribute("ReadyAt", GardenRules.readyAt(Config, tile))
		part:SetAttribute("Mutations", table.concat(tile.m, ","))
	else
		part:SetAttribute("Plant", nil)
		part:SetAttribute("PlantedAt", nil)
		part:SetAttribute("ReadyAt", nil)
		part:SetAttribute("Mutations", nil)
	end
end

local function drawAll(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	PlotService.showTiles(player, data.tileCount)
	for index = 1, data.tileCount do
		drawTile(player, index)
	end
end

-- The owner must stand near the tile (their own plot, not across the map).
local function nearTile(player: Player, index: number): boolean
	local part = PlotService.tile(player, index)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not part or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - part.Position).Magnitude <= Config.map.reach
end

local function plant(player: Player, index: number, plantId: string): { [string]: any }
	local data = PlayerData.get(player)
	if not data then
		return { ok = false, error = "Still loading" }
	end
	if index > data.tileCount then
		return { ok = false, error = "Tile locked" }
	end
	if data.tiles[tostring(index)] then
		return { ok = false, error = "Already planted" }
	end
	if (data.seeds[plantId] or 0) < 1 then
		return { ok = false, error = "No seeds of that kind" }
	end
	if not nearTile(player, index) then
		return { ok = false, error = "Walk closer to your garden" }
	end
	data.seeds[plantId] -= 1
	data.tiles[tostring(index)] = GardenRules.newTile(plantId, os.time())
	drawTile(player, index)
	Telemetry.event(player, "plant_" .. plantId)
	GardenService.onboard(player, "planted")
	GardenService.sendStats(player)
	return { ok = true }
end

-- Adds building materials to the player's inventory.
function GardenService.addMaterial(player: Player, id: string, amount: number)
	local data = PlayerData.get(player)
	if not data or not Config.materials[id] or amount <= 0 then
		return
	end
	data.materials[id] = (data.materials[id] or 0) + amount
	data.discovered[id] = true
	Telemetry.event(player, "material_" .. id, amount)
end

-- Tells the player which materials a harvest gave: "+2 Star Wood".
local function announceGains(player: Player, gains: { [string]: number })
	local parts = {}
	for id, amount in gains do
		table.insert(parts, `+{amount} {Config.materials[id].name}`)
	end
	if #parts > 0 then
		table.sort(parts)
		Net.fire(player, "Notify", table.concat(parts, ", "), "info")
	end
end

-- Harvests one tile without sending stats; returns an error or nil.
-- Materials from the plant are added to the player and to `gains`.
local function harvestOne(
	player: Player,
	data: any,
	index: number,
	gains: { [string]: number }
): string?
	local tile = data.tiles[tostring(index)]
	if not tile then
		return "Nothing planted"
	end
	if not GardenRules.isReady(Config, tile, os.time()) then
		return "Not ready yet"
	end
	if #data.fruits >= Config.maxFruits then
		return "Fruit bag full! Sell at the Market."
	end
	local fruit, after = GardenRules.harvest(Config, tile, os.time(), random:NextNumber())
	table.insert(data.fruits, fruit)
	for _, mutation in fruit.m do
		data.discovered["mut:" .. mutation] = true
	end
	data.tiles[tostring(index)] = after
	data.harvested += 1
	local material = Config.plants[tile.p].material
	if material then
		GardenService.addMaterial(player, material.id, material.amount)
		gains[material.id] = (gains[material.id] or 0) + material.amount
	end
	drawTile(player, index)
	Telemetry.event(player, "harvest_" .. tile.p)
	return nil
end

local function harvest(player: Player, index: number): { [string]: any }
	local data = PlayerData.get(player)
	if not data then
		return { ok = false, error = "Still loading" }
	end
	if not nearTile(player, index) then
		return { ok = false, error = "Walk closer to your garden" }
	end
	local gains = {}
	local err = harvestOne(player, data, index, gains)
	if not err then
		GardenService.onboard(player, "harvested")
	end
	announceGains(player, gains)
	GardenService.sendStats(player)
	return { ok = err == nil, error = err }
end

local function harvestAll(player: Player): { [string]: any }
	local data = PlayerData.get(player)
	if not data or not PlotService.plotOf(player) then
		return { ok = false, count = 0 }
	end
	local count = 0
	local gains = {}
	for index = 1, data.tileCount do
		local tile = data.tiles[tostring(index)]
		if tile and nearTile(player, index) and GardenRules.isReady(Config, tile, os.time()) then
			if harvestOne(player, data, index, gains) then
				break -- bag full
			end
			count += 1
		end
	end
	if count > 0 then
		GardenService.onboard(player, "harvested")
	end
	announceGains(player, gains)
	GardenService.sendStats(player)
	return { ok = count > 0, count = count }
end

-- Unlocks the next row of garden tiles for coins.
local function expand(player: Player): { [string]: any }
	local data = PlayerData.get(player)
	if not data then
		return { ok = false, error = "Still loading" }
	end
	local cost = GardenRules.expansionCost(Config, data.tileCount)
	if not cost then
		return { ok = false, error = "Your garden is already at full size" }
	end
	if data.coins < cost then
		return { ok = false, error = "Not enough coins" }
	end
	data.coins -= cost
	data.tileCount = math.min(data.tileCount + Config.expansion.step, Config.map.maxTiles)
	drawAll(player)
	Telemetry.event(player, "expand_garden", data.tileCount)
	Telemetry.event(player, "coins_spent_expansion", cost)
	GardenService.sendStats(player)
	return { ok = true }
end

-- Adds a mutation to a planted tile (meteor impact). Returns the plant
-- name when the mutation was new, nil otherwise.
function GardenService.mutate(player: Player, index: number, mutationId: string): string?
	local data = PlayerData.get(player)
	local tile = data and data.tiles[tostring(index)]
	if not data or not tile then
		return nil
	end
	local mutations, changed = GardenRules.addMutation(Config, tile.m, mutationId)
	if not changed then
		return nil
	end
	tile.m = mutations
	data.mutated += 1
	drawTile(player, index)
	Telemetry.event(player, "mutation_" .. mutationId)
	GardenService.onboard(player, "mutation")
	return Config.plants[tile.p].name
end

-- Planted tile indices and the unlocked tile count, for shower targeting.
function GardenService.planted(player: Player): ({ number }, number)
	local data = PlayerData.get(player)
	if not data then
		return {}, 0
	end
	local list = {}
	for index = 1, data.tileCount do
		if data.tiles[tostring(index)] then
			table.insert(list, index)
		end
	end
	return list, data.tileCount
end

local function moveToPlot(player: Player)
	local spot = PlotService.spawnCFrame(player)
	local character = player.Character
	if spot and character then
		character:PivotTo(spot)
	end
end

local function onLoaded(player: Player, data: { [string]: any })
	if not data.starterGiven then
		for id, count in Config.starterSeeds do
			data.seeds[id] = (data.seeds[id] or 0) + count
		end
		data.starterGiven = true
	end
	-- Studio playtests on a throwaway profile (no DataStore access) start
	-- rich, so build mode and the workbench can be tried right away.
	if RunService:IsStudio() and not PlayerData.isPersistent(player) then
		data.coins += 5000
		for id in Config.materials do
			data.materials[id] = (data.materials[id] or 0) + 10
		end
		Net.fire(player, "Notify", "Studio test: +5000 coins and 10 of each material", "info")
	end
	-- Never stuck: no coins for the cheapest seed, no seeds, plants or fruit.
	local seedCount = 0
	for _, count in data.seeds do
		seedCount += count
	end
	if
		seedCount == 0
		and next(data.tiles) == nil
		and #data.fruits == 0
		and data.coins < Config.plants.lunar_carrot.cost
	then
		data.seeds.lunar_carrot = 1
		Telemetry.event(player, "rescue_seed")
	end
	-- Drop tiles of plants removed from Config so they never break drawing.
	for key, tile in data.tiles do
		if not Config.plants[tile.p] then
			data.tiles[key] = nil
		end
	end
	-- Discoveries reveal recipes; backfill from what the player owns.
	for id, count in data.materials do
		if count > 0 then
			data.discovered[id] = true
		end
	end
	for _, fruit in data.fruits do
		for _, mutation in fruit.m do
			data.discovered["mut:" .. mutation] = true
		end
	end
	GardenService.onboard(player, "joined")
	if PlotService.assign(player) then
		drawAll(player)
		moveToPlot(player)
	else
		Net.fire(player, "Notify", "Server full of gardens, try another server.", "error")
	end
	GardenService.sendStats(player)
end

function GardenService.start()
	Net.declare("Stats")
	Net.declare("Notify")
	local ids = plantIds()
	local tileIndex = Net.t.integerRange(1, Config.map.maxTiles)
	Net.handle("Plant", { tileIndex, Net.t.oneOf(ids) }, plant, { rate = 8, burst = 12 })
	Net.handle("Harvest", { tileIndex }, harvest, { rate = 8, burst = 12 })
	Net.handle("HarvestAll", {}, harvestAll, { rate = 1, burst = 2 })
	Net.handle("Expand", {}, expand, { rate = 1, burst = 2 })

	PlayerData.onLoaded(onLoaded)
	local function watchSpawns(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			task.defer(moveToPlot, player)
		end)
	end
	Players.PlayerAdded:Connect(watchSpawns)
	for _, player in Players:GetPlayers() do
		watchSpawns(player)
	end
end

return GardenService
