--!strict
-- House building on the player's plot: place, remove and buy blocks. The
-- server validates every placement (BuildRules) and draws the house as
-- parts in the plot's House folder, so every player sees it.
--
-- Remotes:
--   Place(x, y, z, blockId, shape, rotation)  RemoteFunction -> { ok, error? }
--   Remove(x, y, z)                           RemoteFunction -> { ok, error? }
--   BuyBlocks(blockId)                        RemoteFunction -> { ok, error? } (one pack)
-- House parts carry attributes Plot (index) and Cell ("x,y,z").

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Net = require(ServerStorage.Common.Net)
local PlayerData = require(ServerStorage.Common.PlayerData)
local Telemetry = require(ServerStorage.Common.Telemetry)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local GardenService = require(script.Parent.GardenService)
local PlotService = require(script.Parent.PlotService)

local BuildService = {}

local function houseFolder(plot: Model): Folder
	local existing = plot:FindFirstChild("House")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "House"
	folder.Parent = plot
	return folder
end

local function draw(plot: Model, key: string, placed: BuildRules.Placed)
	local base = plot.PrimaryPart
	local block = Config.blocks[placed.b]
	local shape = Config.shapes[placed.s]
	local x, y, z = BuildRules.parse(key)
	if not base or not block or not shape or not x or not y or not z then
		return
	end
	local part: BasePart = if shape.wedge then Instance.new("WedgePart") else Instance.new("Part")
	part.Name = key
	part.Anchored = true
	part.Size = Vector3.new(shape.size[1], shape.size[2], shape.size[3])
	part.Color = Color3.fromRGB(block.color[1], block.color[2], block.color[3])
	part.Material = (Enum.Material :: any)[block.material]
	part.Transparency = block.transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local lx, ly, lz = BuildRules.localCenter(Config, x, y, z, placed.s)
	part.CFrame = base.CFrame
		* CFrame.new(lx, ly, lz)
		* CFrame.Angles(0, math.rad(90 * placed.r), 0)
	part:SetAttribute("Plot", plot:GetAttribute("Index"))
	part:SetAttribute("Cell", key)
	part.Parent = houseFolder(plot)
end

local function drawHouse(player: Player, plot: Model)
	local data = PlayerData.get(player)
	local folder = houseFolder(plot)
	folder:ClearAllChildren()
	if not data then
		return
	end
	for key, placed in data.build do
		draw(plot, key, placed)
	end
end

local function place(
	player: Player,
	x: number,
	y: number,
	z: number,
	blockId: string,
	shape: string,
	rotation: number
): { [string]: any }
	local data = PlayerData.get(player)
	local plot = PlotService.plotOf(player)
	if not data or not plot then
		return { ok = false, error = "Still loading" }
	end
	local err =
		BuildRules.placeError(Config, data.build, data.blocks, x, y, z, blockId, shape, rotation)
	if err then
		return { ok = false, error = err }
	end
	local key = BuildRules.key(x, y, z)
	local placed = { b = blockId, s = shape, r = rotation }
	data.blocks[blockId] -= 1
	data.build[key] = placed
	draw(plot, key, placed)
	Telemetry.event(player, "build_place")
	GardenService.sendStats(player)
	return { ok = true }
end

local function remove(player: Player, x: number, y: number, z: number): { [string]: any }
	local data = PlayerData.get(player)
	local plot = PlotService.plotOf(player)
	if not data or not plot then
		return { ok = false, error = "Still loading" }
	end
	local key = BuildRules.key(x, y, z)
	local placed = data.build[key]
	if not placed then
		return { ok = false, error = "Nothing there" }
	end
	data.build[key] = nil
	data.blocks[placed.b] = (data.blocks[placed.b] or 0) + 1
	local part = houseFolder(plot):FindFirstChild(key)
	if part then
		part:Destroy()
	end
	Telemetry.event(player, "build_remove")
	GardenService.sendStats(player)
	return { ok = true }
end

local function buyBlocks(player: Player, blockId: string): { [string]: any }
	local data = PlayerData.get(player)
	local block = Config.blocks[blockId]
	if not data then
		return { ok = false, error = "Still loading" }
	end
	if not block or not block.price then
		return { ok = false, error = "Not sold in the shop" }
	end
	if data.coins < block.price then
		return { ok = false, error = "Not enough coins" }
	end
	data.coins -= block.price
	data.blocks[blockId] = (data.blocks[blockId] or 0) + block.pack
	Telemetry.event(player, "buy_blocks_" .. blockId, block.pack)
	Telemetry.event(player, "coins_spent_blocks", block.price)
	GardenService.sendStats(player)
	return { ok = true }
end

function BuildService.start()
	local blockIds, shapeIds = {}, {}
	for id in Config.blocks do
		table.insert(blockIds, id)
	end
	for id in Config.shapes do
		table.insert(shapeIds, id)
	end
	local side = BuildRules.side(Config)
	local coordinate = Net.t.integerRange(0, side - 1)
	local level = Net.t.integerRange(0, Config.build.levels - 1)
	Net.handle("Place", {
		coordinate,
		level,
		coordinate,
		Net.t.oneOf(blockIds),
		Net.t.oneOf(shapeIds),
		Net.t.integerRange(0, 3),
	}, place, { rate = 8, burst = 12 })
	Net.handle("Remove", { coordinate, level, coordinate }, remove, { rate = 8, burst = 12 })
	Net.handle("BuyBlocks", { Net.t.oneOf(blockIds) }, buyBlocks, { rate = 3, burst = 5 })

	PlotService.onAssigned = drawHouse
	PlotService.onReleased = function(plot: Model)
		houseFolder(plot):ClearAllChildren()
	end
end

return BuildService
