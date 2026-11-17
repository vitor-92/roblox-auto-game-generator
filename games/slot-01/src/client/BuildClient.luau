--!strict
-- Build mode: a palette to pick block, shape and rotation, a translucent
-- ghost where the block would go, and taps to place or remove. Only short
-- taps act, so dragging to turn the camera never places by accident.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local UIKit = require(ReplicatedStorage.CommonClient.UIKit)
local ClientState = require(script.Parent.ClientState)

local BuildClient = {}

local TAP_PIXELS = 12
local TAP_SECONDS = 0.35

local player = Players.LocalPlayer
-- What taps place: a block kind (in the current shape) or a furniture item.
local selected: { kind: string, id: string }? = nil
local shapeIndex = 1
local rotation = 0
local removing = false
local ghost: BasePart? = nil

local palette: Frame
local blockBar: ScrollingFrame
local modeLabel: TextLabel
local shopWindow: UIKit.Window
local renderBlocks: () -> ()

local function rgb(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

local function shape(): string
	return Config.shapeOrder[shapeIndex]
end

local function myPlot(): Model?
	local index = player:GetAttribute("Plot")
	local map = Workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild(`Plot_{index}`)
	return if plot and plot:IsA("Model") then plot else nil
end

-- The cell a ray from the camera points at: for removal the block hit,
-- for placement the free cell against the face hit (or on the ground).
local function target(ray: Ray): (number?, number?, number?)
	local plot = myPlot()
	local base = plot and plot.PrimaryPart
	local ground = plot and plot:FindFirstChild("BuildArea")
	if not plot or not base or not ground then
		return nil, nil, nil
	end
	local include: { Instance } = { ground }
	local house = plot:FindFirstChild("House")
	if house then
		table.insert(include, house)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	if not result then
		return nil, nil, nil
	end
	local hit = result.Instance
	local cellKey = hit:GetAttribute("Cell")
	if typeof(cellKey) == "string" then
		if removing then
			return BuildRules.parse(cellKey)
		end
		local point = result.Position + result.Normal * (Config.build.cell / 2)
		local lp = base.CFrame:PointToObjectSpace(point)
		return BuildRules.cellAt(Config, lp.X, lp.Y, lp.Z)
	end
	if removing then
		return nil, nil, nil
	end
	local lp = base.CFrame:PointToObjectSpace(result.Position + Vector3.new(0, 0.1, 0))
	return BuildRules.cellAt(Config, lp.X, lp.Y, lp.Z)
end

local function selectedColor(): Color3
	local pick = selected
	if not pick then
		return Color3.new(1, 1, 1)
	end
	if pick.kind == "block" then
		return rgb(Config.blocks[pick.id].color)
	end
	return rgb(Config.items[pick.id].parts[1].color)
end

local function updateGhost(ray: Ray?)
	local part = ghost
	if not part then
		return
	end
	local plot = myPlot()
	local base = plot and plot.PrimaryPart
	local x, y, z
	if ray then
		x, y, z = target(ray)
	end
	if not base or not x or not y or not z or (not removing and not selected) then
		part.Transparency = 1
		return
	end
	-- Items show as a slightly smaller box filling their cell.
	local isItem = not removing and selected ~= nil and selected.kind == "item"
	local shapeId = if removing or isItem then "cube" else shape()
	local size = Config.shapes[shapeId].size
	local shrink = if isItem then 0.4 else -0.1
	part.Size = Vector3.new(size[1] - shrink, size[2] - shrink, size[3] - shrink)
	local lx, ly, lz = BuildRules.localCenter(Config, x, y, z, shapeId)
	part.CFrame = base.CFrame
		* CFrame.new(lx, ly, lz)
		* CFrame.Angles(0, math.rad(90 * rotation), 0)
	part.Color = if removing then Color3.fromRGB(255, 70, 70) else selectedColor()
	part.Transparency = 0.55
end

local function act(ray: Ray)
	local x, y, z = target(ray)
	if not x or not y or not z then
		return
	end
	local result
	local pick = selected
	if removing then
		result = ClientState.invoke("Remove", x, y, z)
	elseif pick and pick.kind == "block" then
		result = ClientState.invoke("Place", x, y, z, pick.id, shape(), rotation)
	elseif pick then
		result = ClientState.invoke("PlaceItem", x, y, z, pick.id, rotation)
	else
		UIKit.notify("Pick a block below first. Buy some in the Shop.", "info", 2)
		return
	end
	if result and not result.ok and result.error then
		UIKit.notify(result.error, "warning", 2)
	end
end

local function paletteButton(
	order: number,
	kind: string,
	id: string,
	name: string,
	count: number,
	color: Color3
)
	local isSelected = selected ~= nil
		and selected.kind == kind
		and selected.id == id
		and not removing
	local button = UIKit.button(blockBar, {
		text = `{name}\nx{count}`,
		textSize = 16,
		color = if isSelected then UIKit.theme.primary else UIKit.theme.surface,
		size = UDim2.fromOffset(120, 76),
		anchor = Vector2.zero,
		onClick = function()
			selected = { kind = kind, id = id }
			removing = false
			renderBlocks()
		end,
	})
	button.LayoutOrder = order
	button.TextWrapped = true
	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.new(1, -16, 0, 6)
	swatch.Position = UDim2.new(0, 8, 1, -12)
	swatch.BackgroundColor3 = color
	swatch.BorderSizePixel = 0
	swatch.Parent = button
end

renderBlocks = function()
	for _, child in blockBar:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local stats = ClientState.stats
	if not stats then
		return
	end
	local entries = {}
	for id, count in stats.blocks do
		if count > 0 and Config.blocks[id] then
			table.insert(
				entries,
				{ kind = "block", id = id, name = Config.blocks[id].name, count = count }
			)
		end
	end
	for id, count in stats.items or {} do
		if count > 0 and Config.items[id] then
			table.insert(
				entries,
				{ kind = "item", id = id, name = Config.items[id].name, count = count }
			)
		end
	end
	-- Blocks first, then furniture, each alphabetical.
	table.sort(entries, function(a, b)
		if a.kind ~= b.kind then
			return a.kind == "block"
		end
		return a.name < b.name
	end)
	local pick = selected
	if pick then
		local still = false
		for _, entry in entries do
			still = still or (entry.kind == pick.kind and entry.id == pick.id)
		end
		if not still then
			selected = nil
		end
	end
	for order, entry in entries do
		local color = if entry.kind == "block"
			then rgb(Config.blocks[entry.id].color)
			else rgb(Config.items[entry.id].parts[1].color)
		paletteButton(order, entry.kind, entry.id, entry.name, entry.count, color)
	end
	local built = stats.built or 0
	local mode = if removing
		then "Removing"
		elseif selected and selected.kind == "item" then "Furniture"
		else `Shape: {Config.shapes[shape()].name}`
	modeLabel.Text = `{mode}   Pieces: {built}/{stats.maxBlocks}`
end

local function renderShop()
	for _, child in shopWindow.content:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local stats = ClientState.stats
	local ids = {}
	for id, block in Config.blocks do
		if block.price then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		return Config.blocks[a].price < Config.blocks[b].price
	end)
	for order, id in ids do
		local block = Config.blocks[id]
		local owned = if stats then stats.blocks[id] or 0 else 0
		UIKit.card(shopWindow.content, {
			title = block.name,
			subtitle = `{block.pack} blocks\nYou have {owned}\nMore blocks come from recipes`,
			action = `{block.price} coins`,
			actionColor = if stats and stats.coins >= block.price
				then UIKit.theme.success
				else UIKit.theme.surface,
			order = order,
			onPress = function()
				local result = ClientState.invoke("BuyBlocks", id)
				if result and not result.ok and result.error then
					UIKit.notify(result.error, "warning", 2)
				end
			end,
		})
	end
end

function BuildClient.isActive(): boolean
	return ClientState.mode == "build"
end

function BuildClient.toggle()
	local entering = ClientState.mode ~= "build"
	ClientState.setMode(if entering then "build" else "garden")
	palette.Visible = entering
	if not entering then
		shopWindow.close()
		updateGhost(nil)
	else
		renderBlocks()
		UIKit.notify("Build mode: tap your house area to place blocks", "info", 3)
	end
end

function BuildClient.start()
	local gui = UIKit.screen("Build", 5)
	shopWindow = UIKit.window(gui, { title = "Build Shop", size = UDim2.fromOffset(780, 520) })

	palette = Instance.new("Frame")
	palette.Name = "Palette"
	palette.AnchorPoint = Vector2.new(0.5, 1)
	palette.Position = UDim2.new(0.5, 0, 1, -8)
	palette.Size = UDim2.fromOffset(760, 190)
	palette.BackgroundColor3 = UIKit.theme.background
	palette.BackgroundTransparency = 0.25
	palette.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UIKit.theme.corner
	corner.Parent = palette
	palette.Parent = gui

	modeLabel = Instance.new("TextLabel")
	modeLabel.BackgroundTransparency = 1
	modeLabel.Position = UDim2.fromOffset(12, 4)
	modeLabel.Size = UDim2.new(1, -24, 0, 24)
	modeLabel.FontFace = UIKit.theme.font
	modeLabel.TextSize = 18
	modeLabel.TextColor3 = UIKit.theme.text
	modeLabel.TextXAlignment = Enum.TextXAlignment.Left
	modeLabel.Parent = palette

	local tools = Instance.new("Frame")
	tools.BackgroundTransparency = 1
	tools.Position = UDim2.fromOffset(8, 30)
	tools.Size = UDim2.new(1, -16, 0, 60)
	local toolList = Instance.new("UIListLayout")
	toolList.FillDirection = Enum.FillDirection.Horizontal
	toolList.Padding = UDim.new(0, 6)
	toolList.SortOrder = Enum.SortOrder.LayoutOrder
	toolList.VerticalAlignment = Enum.VerticalAlignment.Center
	toolList.Parent = tools
	tools.Parent = palette

	local actions = {
		{
			text = "Shape",
			color = UIKit.theme.primary,
			run = function()
				shapeIndex = shapeIndex % #Config.shapeOrder + 1
				removing = false
			end,
		},
		{
			text = "Rotate",
			color = UIKit.theme.primary,
			run = function()
				rotation = (rotation + 1) % 4
			end,
		},
		{
			text = "Remove",
			color = UIKit.theme.error,
			run = function()
				removing = not removing
			end,
		},
		{
			text = "Shop",
			color = UIKit.theme.success,
			run = function()
				renderShop()
				shopWindow.open()
			end,
		},
		{ text = "Exit", color = UIKit.theme.surface, run = BuildClient.toggle },
	}
	for order, action in actions do
		local button = UIKit.button(tools, {
			text = action.text,
			color = action.color,
			textSize = 18,
			size = UDim2.fromOffset(120, 52),
			anchor = Vector2.zero,
			onClick = function()
				action.run()
				renderBlocks()
			end,
		})
		button.LayoutOrder = order
	end

	blockBar = Instance.new("ScrollingFrame")
	blockBar.BackgroundTransparency = 1
	blockBar.BorderSizePixel = 0
	blockBar.Position = UDim2.fromOffset(8, 98)
	blockBar.Size = UDim2.new(1, -16, 0, 86)
	blockBar.ScrollBarThickness = 4
	blockBar.ScrollingDirection = Enum.ScrollingDirection.X
	blockBar.AutomaticCanvasSize = Enum.AutomaticSize.X
	blockBar.CanvasSize = UDim2.new()
	local blockList = Instance.new("UIListLayout")
	blockList.FillDirection = Enum.FillDirection.Horizontal
	blockList.Padding = UDim.new(0, 6)
	blockList.SortOrder = Enum.SortOrder.LayoutOrder
	blockList.Parent = blockBar
	blockBar.Parent = palette

	local part = Instance.new("Part")
	part.Name = "BuildGhost"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = 1
	part.Parent = Workspace
	ghost = part

	ClientState.changed:Connect(function()
		if BuildClient.isActive() then
			renderBlocks()
			if shopWindow.isOpen() then
				renderShop()
			end
		end
	end)

	-- Ghost follows the mouse on computers; on touch it shows the last tap.
	RunService.RenderStepped:Connect(function()
		if not BuildClient.isActive() or UserInputService.TouchEnabled then
			return
		end
		local camera = Workspace.CurrentCamera
		if camera then
			local mouse = UserInputService:GetMouseLocation() -- viewport coordinates
			updateGhost(camera:ViewportPointToRay(mouse.X, mouse.Y))
		end
	end)

	local downAt: Vector2? = nil
	local downTime = 0
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not BuildClient.isActive() then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			downAt = Vector2.new(input.Position.X, input.Position.Y)
			downTime = os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject, processed: boolean)
		local start = downAt
		downAt = nil
		if processed or not start or not BuildClient.isActive() then
			return
		end
		local position = Vector2.new(input.Position.X, input.Position.Y)
		if (position - start).Magnitude > TAP_PIXELS or os.clock() - downTime > TAP_SECONDS then
			return -- a drag (camera), not a tap
		end
		local camera = Workspace.CurrentCamera
		if camera then
			local ray = camera:ScreenPointToRay(position.X, position.Y) -- screen coordinates
			updateGhost(ray)
			act(ray)
		end
	end)
end

return BuildClient
