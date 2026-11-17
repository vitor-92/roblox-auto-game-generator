--!strict
-- Hands each player a plot when their profile loads and frees it when
-- they leave. The plot shows the owner's name and their unlocked tiles.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local PlotService = {}

local plotsFolder: Folder? = nil
local owned: { [Player]: Model } = {}

-- Hooks: after a plot is assigned (BuildService draws the house) and
-- after it is freed (BuildService clears it).
PlotService.onAssigned = function(_player: Player, _plot: Model) end
PlotService.onReleased = function(_plot: Model) end

-- Plot indices from the middle of the rows outward, so the first players
-- of a server get the plots closest to the shops.
local function plotOrder(): { number }
	local order = {}
	for index = 1, Config.maxPlayers do
		table.insert(order, index)
	end
	local center = (Config.map.plotsPerRow - 1) / 2
	table.sort(order, function(a, b)
		local da = math.abs((a - 1) % Config.map.plotsPerRow - center)
		local db = math.abs((b - 1) % Config.map.plotsPerRow - center)
		if da ~= db then
			return da < db
		end
		return a < b
	end)
	return order
end

local function freePlot(): Model?
	assert(plotsFolder, "PlotService not started")
	for _, index in plotOrder() do
		local plot = plotsFolder:FindFirstChild(`Plot_{index}`)
		if plot and plot:IsA("Model") and plot:GetAttribute("Owner") == 0 then
			return plot
		end
	end
	return nil
end

local function ownerLabel(plot: Model): TextLabel?
	local post = plot:FindFirstChild("SignPost")
	local billboard = post and post:FindFirstChild("Sign")
	local label = billboard and billboard:FindFirstChildOfClass("TextLabel")
	return label
end

function PlotService.plotOf(player: Player): Model?
	return owned[player]
end

function PlotService.tile(player: Player, index: number): BasePart?
	local plot = owned[player]
	local tiles = plot and plot:FindFirstChild("Tiles")
	local tile = tiles and tiles:FindFirstChild(`Tile_{index}`)
	return if tile and tile:IsA("BasePart") then tile else nil
end

-- Shows tiles 1..count as soil and hides the rest.
function PlotService.showTiles(player: Player, count: number)
	local plot = owned[player]
	local tiles = plot and plot:FindFirstChild("Tiles")
	if not tiles then
		return
	end
	for _, tile in tiles:GetChildren() do
		if tile:IsA("BasePart") then
			local unlocked = (tile:GetAttribute("Index") :: number) <= count
			tile:SetAttribute("Locked", not unlocked)
			tile.Transparency = if unlocked then 0 else 1
			tile.CanQuery = unlocked
		end
	end
end

-- Spawn point in front of the player's garden, facing it.
function PlotService.spawnCFrame(player: Player): CFrame?
	local plot = owned[player]
	local base = plot and plot.PrimaryPart
	if not base then
		return nil
	end
	local front = base.CFrame
		* CFrame.new(Config.map.garden.originX + 15, 4, -Config.map.plotSize[2] / 2 + 4)
	return CFrame.lookAt(front.Position, (base.CFrame * CFrame.new(-36, 4, 0)).Position)
end

function PlotService.assign(player: Player): Model?
	if owned[player] then
		return owned[player]
	end
	local plot = freePlot()
	if not plot then
		warn("[PlotService] no free plot for", player.UserId)
		return nil
	end
	plot:SetAttribute("Owner", player.UserId)
	owned[player] = plot
	local label = ownerLabel(plot)
	if label then
		label.Text = `{player.DisplayName}'s Garden`
		local billboard = label.Parent :: BillboardGui
		billboard.Enabled = true
	end
	player:SetAttribute("Plot", plot:GetAttribute("Index"))
	PlotService.onAssigned(player, plot)
	return plot
end

local function release(player: Player)
	local plot = owned[player]
	if not plot then
		return
	end
	owned[player] = nil
	plot:SetAttribute("Owner", 0)
	PlotService.onReleased(plot)
	local label = ownerLabel(plot)
	if label then
		label.Text = ""
		local billboard = label.Parent :: BillboardGui
		billboard.Enabled = false
	end
	local tiles = plot:FindFirstChild("Tiles")
	if tiles then
		for _, tile in tiles:GetChildren() do
			if tile:IsA("BasePart") then
				tile:SetAttribute("Plant", nil)
				tile:SetAttribute("PlantedAt", nil)
				tile:SetAttribute("ReadyAt", nil)
				tile:SetAttribute("Mutations", nil)
				tile:SetAttribute("Locked", true)
				tile.Transparency = 1
				tile.CanQuery = false
			end
		end
	end
end

function PlotService.start(folder: Folder)
	plotsFolder = folder
	Players.PlayerRemoving:Connect(release)
end

return PlotService
