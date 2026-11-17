--!strict
-- Draws every garden tile's plant from its attributes (Plant, PlantedAt,
-- ReadyAt, Mutations) and turns taps on the player's own tiles into
-- Plant / Harvest requests. Visuals are client-only; the server owns the
-- state.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local UIKit = require(ReplicatedStorage.CommonClient.UIKit)
local ClientState = require(script.Parent.ClientState)

local GardenClient = {}

local TAG = "GardenTile"
local HINT_COOLDOWN = 1.5

type Visual = {
	model: Model,
	stem: Part,
	head: Part,
	label: TextLabel,
	billboard: BillboardGui,
	plant: string,
}

local player = Players.LocalPlayer
local visuals: { [BasePart]: Visual } = {}
local partToTile: { [BasePart]: BasePart } = {}
local folder: Folder
local lastHint = 0

local function hint(text: string, kind: UIKit.Kind?)
	local now = os.clock()
	if now - lastHint >= HINT_COOLDOWN then
		lastHint = now
		UIKit.notify(text, kind or "info", 2)
	end
end

local function rgb(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

local function clock(seconds: number): string
	local total = math.max(math.ceil(seconds), 0)
	if total >= 3600 then
		return string.format("%dh %02dm", total // 3600, (total % 3600) // 60)
	end
	return string.format("%d:%02d", total // 60, total % 60)
end

local function mutationsOf(tile: BasePart): { string }
	local text = tile:GetAttribute("Mutations")
	if typeof(text) ~= "string" or text == "" then
		return {}
	end
	return string.split(text, ",")
end

local function clear(tile: BasePart)
	local visual = visuals[tile]
	if visual then
		partToTile[visual.stem] = nil
		partToTile[visual.head] = nil
		visual.model:Destroy()
		visuals[tile] = nil
	end
end

local function build(tile: BasePart, plantId: string): Visual
	local plant = Config.plants[plantId]
	local model = Instance.new("Model")
	model.Name = plantId
	local stem = Instance.new("Part")
	stem.Name = "Stem"
	stem.Anchored = true
	stem.CanCollide = false
	stem.CanTouch = false
	stem.Material = Enum.Material.Grass
	stem.Color = Color3.fromRGB(70, 170, 70)
	stem.Parent = model
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Anchored = true
	head.CanCollide = false
	head.CanTouch = false
	head.Material = Enum.Material.SmoothPlastic
	head.Color = rgb(plant.color)
	head.Parent = model

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(140, 40)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	billboard.MaxDistance = 45
	billboard.LightInfluence = 0
	billboard.Adornee = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = billboard
	billboard.Parent = model

	model.Parent = folder
	partToTile[stem] = tile
	partToTile[head] = tile
	return {
		model = model,
		stem = stem,
		head = head,
		label = label,
		billboard = billboard,
		plant = plantId,
	}
end

-- Decorates a plant with its strongest mutation: color glow and sparkles.
local function applyMutations(visual: Visual, mutations: { string })
	local best, bestMultiplier = nil, 0
	for _, id in mutations do
		local mutation = Config.mutations[id]
		if mutation and mutation.multiplier > bestMultiplier then
			best, bestMultiplier = mutation, mutation.multiplier
		end
	end
	local light = visual.head:FindFirstChildOfClass("PointLight")
	local sparkles = visual.head:FindFirstChildOfClass("ParticleEmitter")
	if not best then
		visual.head.Material = Enum.Material.SmoothPlastic
		visual.head.Color = rgb(Config.plants[visual.plant].color)
		if light then
			light:Destroy()
		end
		if sparkles then
			sparkles:Destroy()
		end
		return
	end
	local glow = rgb(best.color)
	visual.head.Color = rgb(Config.plants[visual.plant].color):Lerp(glow, 0.6)
	visual.head.Material = Enum.Material.Neon
	if not light then
		light = Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 2
		light.Parent = visual.head
	end
	(light :: PointLight).Color = glow
	if not sparkles then
		sparkles = Instance.new("ParticleEmitter")
		sparkles.Rate = 6
		sparkles.Lifetime = NumberRange.new(0.6, 1.2)
		sparkles.Speed = NumberRange.new(1, 2)
		sparkles.Size = NumberSequence.new(0.25)
		sparkles.LightEmission = 1
		sparkles.Parent = visual.head
	end
	(sparkles :: ParticleEmitter).Color = ColorSequence.new(glow)
end

-- Positions and labels one tile's plant for the current time.
local function update(tile: BasePart)
	local plantId = tile:GetAttribute("Plant")
	local plantedAt = tile:GetAttribute("PlantedAt")
	local readyAt = tile:GetAttribute("ReadyAt")
	if
		typeof(plantId) ~= "string"
		or typeof(plantedAt) ~= "number"
		or typeof(readyAt) ~= "number"
	then
		clear(tile)
		return
	end
	local plant = Config.plants[plantId]
	if not plant then
		clear(tile)
		return
	end
	local visual = visuals[tile]
	if not visual or visual.plant ~= plantId then
		clear(tile)
		visual = build(tile, plantId)
		visuals[tile] = visual
		applyMutations(visual, mutationsOf(tile))
	end
	local current = visual :: Visual

	local now = ClientState.now()
	local progress = math.clamp((now - plantedAt) / math.max(readyAt - plantedAt, 1), 0, 1)
	local rarity = table.find(Config.rarities, plant.rarity) or 1
	local full = 1.6 + rarity * 0.35 -- rarer plants grow bigger
	local scale = 0.25 + 0.75 * progress
	local stemHeight = full * scale
	local headSize = (0.8 + rarity * 0.25) * scale
	local top = tile.Position.Y + tile.Size.Y / 2
	current.stem.Size = Vector3.new(0.3, stemHeight, 0.3)
	current.stem.CFrame = CFrame.new(tile.Position.X, top + stemHeight / 2, tile.Position.Z)
	current.head.Size = Vector3.new(headSize, headSize, headSize) * 1.6
	current.head.CFrame =
		CFrame.new(tile.Position.X, top + stemHeight + headSize * 0.6, tile.Position.Z)

	local ready = now >= readyAt
	local mutations = mutationsOf(tile)
	local names = {}
	for _, id in mutations do
		local mutation = Config.mutations[id]
		if mutation then
			table.insert(names, mutation.name)
		end
	end
	local prefix = if #names > 0 then table.concat(names, " ") .. "\n" else ""
	current.label.Text = prefix .. (if ready then "Ready!" else clock(readyAt - now))
	current.label.TextColor3 = if ready then Color3.fromRGB(120, 255, 120) else Color3.new(1, 1, 1)
end

local function watch(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local tile = instance
	tile:GetAttributeChangedSignal("Plant"):Connect(function()
		update(tile)
	end)
	tile:GetAttributeChangedSignal("ReadyAt"):Connect(function()
		update(tile)
	end)
	tile:GetAttributeChangedSignal("Mutations"):Connect(function()
		local visual = visuals[tile]
		if visual then
			applyMutations(visual, mutationsOf(tile))
		end
		update(tile)
	end)
	tile.Destroying:Connect(function()
		clear(tile)
	end)
	update(tile)
end

local function tileAt(position: Vector2): BasePart?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local ray = camera:ScreenPointToRay(position.X, position.Y)
	local include: { Instance } = CollectionService:GetTagged(TAG)
	table.insert(include, folder)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 400, params)
	local hit = result and result.Instance
	if not hit or not hit:IsA("BasePart") then
		return nil
	end
	if CollectionService:HasTag(hit, TAG) then
		return hit
	end
	return partToTile[hit]
end

local function onTap(position: Vector2)
	if ClientState.mode ~= "garden" then
		return -- build mode handles taps
	end
	local tile = tileAt(position)
	if not tile or tile:GetAttribute("Locked") == true then
		return
	end
	if tile:GetAttribute("Plot") ~= player:GetAttribute("Plot") then
		hint("That's someone else's garden.")
		return
	end
	local index = tile:GetAttribute("Index") :: number
	local plantId = tile:GetAttribute("Plant")
	if typeof(plantId) ~= "string" then
		local seed = ClientState.selectedSeed
		if not seed then
			local stats = ClientState.stats
			local hasSeeds = false
			if stats then
				for _, count in stats.seeds do
					hasSeeds = hasSeeds or count > 0
				end
			end
			hint(
				if hasSeeds
					then "Pick a seed in the bar below first."
					else "Buy seeds at the Seed Shop."
			)
			return
		end
		local result = ClientState.invoke("Plant", index, seed)
		if result and not result.ok and result.error then
			hint(result.error, "warning")
		end
		return
	end
	local readyAt = tile:GetAttribute("ReadyAt")
	if typeof(readyAt) == "number" and ClientState.now() >= readyAt then
		local result = ClientState.invoke("Harvest", index)
		if result and not result.ok and result.error then
			hint(result.error, "warning")
		end
	elseif typeof(readyAt) == "number" then
		hint(`{Config.plants[plantId].name} ready in {clock(readyAt - ClientState.now())}`)
	end
end

function GardenClient.start()
	folder = Instance.new("Folder")
	folder.Name = "PlantVisuals"
	folder.Parent = Workspace

	for _, tile in CollectionService:GetTagged(TAG) do
		watch(tile)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(watch)

	-- Growth animation: refresh sizes and timers a few times a second.
	task.spawn(function()
		while true do
			for tile in visuals do
				update(tile)
			end
			task.wait(0.25)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			onTap(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)
end

return GardenClient
