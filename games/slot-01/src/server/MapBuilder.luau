--!strict
-- Builds the Star Garden map from Config: ground, plaza with the Seed
-- Shop and the Market, and one plot per player slot with all its garden
-- tiles (locked tiles stay hidden until the owner unlocks them).
--
-- Workspace.Map
--   Ground, Plaza, SeedShop (Counter + prompt), Market (Counter + prompt)
--   Plots/Plot_<n>: Base, Sign, Tiles/Tile_<i> (tagged "GardenTile")
-- Tile attributes: Plot (n), Index (i). Plot attributes: Index, Owner.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local PlotLayout = require(ReplicatedStorage.Shared.PlotLayout)

local MapBuilder = {}

MapBuilder.TILE_TAG = "GardenTile"

local function part(props: { [string]: any }): Part
	local instance = Instance.new("Part")
	instance.Anchored = true
	instance.TopSurface = Enum.SurfaceType.Smooth
	instance.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(instance :: any)[key] = value
	end
	return instance
end

local function sign(parent: BasePart, text: string, color: Color3, height: number): TextLabel
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Sign"
	billboard.Size = UDim2.fromOffset(260, 60)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	billboard.MaxDistance = 300
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Parent = billboard
	billboard.Parent = parent
	return label
end

local function stall(parent: Instance, name: string, title: string, x: number, color: Color3)
	local model = Instance.new("Model")
	model.Name = name
	local counter = part({
		Name = "Counter",
		Size = Vector3.new(16, 4, 6),
		CFrame = CFrame.new(x, 2, 0),
		Color = color,
		Material = Enum.Material.WoodPlanks,
	})
	counter.Parent = model
	local roof = part({
		Name = "Roof",
		Size = Vector3.new(18, 1, 8),
		CFrame = CFrame.new(x, 10, 0),
		Color = color:Lerp(Color3.new(1, 1, 1), 0.3),
		Material = Enum.Material.SmoothPlastic,
	})
	roof.Parent = model
	for _, offset in { -8, 8 } do
		local post = part({
			Name = "Post",
			Size = Vector3.new(1, 8, 1),
			CFrame = CFrame.new(x + offset, 6, 0),
			Color = Color3.fromRGB(90, 70, 60),
		})
		post.Parent = model
	end
	sign(roof, title, Color3.fromRGB(255, 230, 120), 3)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Prompt"
	prompt.ActionText = "Open"
	prompt.ObjectText = title
	prompt.MaxActivationDistance = Config.shop.reach - 4
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	model.PrimaryPart = counter
	model.Parent = parent
end

local function buildPlot(parent: Instance, index: number)
	local map = Config.map
	local cx, cz, yaw = PlotLayout.plot(map, index)
	local origin = CFrame.new(cx, 0, cz) * CFrame.Angles(0, math.rad(yaw), 0)

	local model = Instance.new("Model")
	model.Name = `Plot_{index}`
	model:SetAttribute("Index", index)
	model:SetAttribute("Owner", 0)

	-- Invisible anchor for the plot's local space (spawn point, layout).
	local base = part({
		Name = "Base",
		Size = Vector3.new(map.plotSize[1], 1, map.plotSize[2]),
		CFrame = origin * CFrame.new(0, 0.5, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	base.Parent = model
	model.PrimaryPart = base

	-- The visible ground is two slabs side by side, never stacked: stacked
	-- surfaces this close flicker (z-fighting) from a distance.
	local split = map.buildArea.centerX - map.buildArea.size / 2
	local left, right = -map.plotSize[1] / 2, map.plotSize[1] / 2
	local garden = part({
		Name = "GardenGround",
		Size = Vector3.new(split - left, 1, map.plotSize[2]),
		CFrame = origin * CFrame.new((left + split) / 2, 0.5, 0),
		Color = Color3.fromRGB(70, 140, 80),
		Material = Enum.Material.Grass,
	})
	garden.Parent = model
	local build = part({
		Name = "BuildArea",
		Size = Vector3.new(right - split, 1, map.plotSize[2]),
		CFrame = origin * CFrame.new((split + right) / 2, 0.5, 0),
		Color = Color3.fromRGB(95, 160, 100),
		Material = Enum.Material.Grass,
	})
	build.Parent = model

	local post = part({
		Name = "SignPost",
		Size = Vector3.new(1, 6, 1),
		CFrame = origin * CFrame.new(0, 4, -map.plotSize[2] / 2 + 2),
		Color = Color3.fromRGB(110, 80, 60),
	})
	post.Parent = model
	-- Owner name; hidden while the plot is free so the plaza stays readable.
	local ownerSign = sign(post, "", Color3.new(1, 1, 1), 5)
	ownerSign.Name = "OwnerLabel"
	local billboard = ownerSign.Parent :: BillboardGui
	billboard.Enabled = false
	billboard.MaxDistance = 150

	local tiles = Instance.new("Folder")
	tiles.Name = "Tiles"
	tiles.Parent = model
	local size = map.garden.tileSize
	for tileIndex = 1, map.maxTiles do
		local x, z = PlotLayout.tile(map, tileIndex)
		local tile = part({
			Name = `Tile_{tileIndex}`,
			Size = Vector3.new(size, 0.6, size),
			CFrame = origin * CFrame.new(x, 1.3, z),
			Color = Color3.fromRGB(95, 65, 45),
			Material = Enum.Material.Ground,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
		})
		tile:SetAttribute("Plot", index)
		tile:SetAttribute("Index", tileIndex)
		tile:SetAttribute("Locked", true)
		CollectionService:AddTag(tile, MapBuilder.TILE_TAG)
		tile.Parent = tiles
	end
	model.Parent = parent
end

-- Template places (Baseplate) ship a ground plate whose top sits at the
-- same height as ours, which flickers (z-fighting), and a spawn that
-- competes with ours. The game brings its own of both.
local function removeTemplateParts()
	for _, child in Workspace:GetChildren() do
		if child.Name == "Baseplate" or child:IsA("SpawnLocation") then
			child:Destroy()
		end
	end
end

function MapBuilder.build(): Folder
	removeTemplateParts()
	local map = Config.map
	local folder = Instance.new("Folder")
	folder.Name = "Map"

	local width = map.plotsPerRow * map.plotSpacing + 80
	local depth = (map.rowOffset + map.plotSize[2]) * 2 + 60
	local ground = part({
		Name = "Ground",
		Size = Vector3.new(width, 2, depth),
		CFrame = CFrame.new(0, -1, 0),
		Color = Color3.fromRGB(55, 60, 85),
		Material = Enum.Material.Ground,
	})
	ground.Parent = folder

	local plaza = part({
		Name = "Plaza",
		Size = Vector3.new(map.plazaSize[1], 0.4, map.plazaSize[2]),
		CFrame = CFrame.new(0, 0.2, 0),
		Color = Color3.fromRGB(150, 150, 175),
		Material = Enum.Material.Pavement,
	})
	plaza.Parent = folder

	stall(folder, "SeedShop", "SEED SHOP", -20, Color3.fromRGB(90, 170, 90))
	stall(folder, "Market", "MARKET", 20, Color3.fromRGB(200, 140, 60))

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(0, 0.5, 14)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Parent = folder

	local plots = Instance.new("Folder")
	plots.Name = "Plots"
	plots.Parent = folder
	for index = 1, Config.maxPlayers do
		buildPlot(plots, index)
	end

	folder.Parent = Workspace
	return folder
end

return MapBuilder
