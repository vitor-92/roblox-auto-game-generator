--!strict
-- Star Garden HUD: coins, fruit bag, meteor shower countdown, the seed bar
-- (pick what to plant), Harvest All and the onboarding hint line.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Hints = require(ReplicatedStorage.Shared.Hints)
local UIKit = require(ReplicatedStorage.CommonClient.UIKit)
local ClientState = require(script.Parent.ClientState)
local BuildClient = require(script.Parent.BuildClient)
local CraftClient = require(script.Parent.CraftClient)
local ShopClient = require(script.Parent.ShopClient)

local Hud = {}

local function panel(
	gui: ScreenGui,
	position: UDim2,
	size: UDim2,
	anchor: Vector2?
): (Frame, TextLabel)
	local frame = Instance.new("Frame")
	frame.Position = position
	frame.Size = size
	frame.AnchorPoint = anchor or Vector2.zero
	frame.BackgroundColor3 = UIKit.theme.background
	frame.BackgroundTransparency = 0.2
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UIKit.theme.corner
	corner.Parent = frame
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -16, 1, 0)
	label.Position = UDim2.fromOffset(8, 0)
	label.FontFace = UIKit.theme.font
	label.TextSize = 24
	label.TextWrapped = true
	label.TextColor3 = UIKit.theme.text
	label.Parent = frame
	frame.Parent = gui
	return frame, label
end

local function clock(seconds: number): string
	local total = math.max(math.ceil(seconds), 0)
	return string.format("%d:%02d", total // 60, total % 60)
end

local function color(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- Plant ids sorted by seed cost, so the bar reads cheap to rare.
local function sortedPlants(): { string }
	local ids = {}
	for id in Config.plants do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return Config.plants[a].cost < Config.plants[b].cost
	end)
	return ids
end

function Hud.start()
	local gui = UIKit.screen("Hud")

	-- Left column, below the Roblox top bar.
	local _, coinsLabel = panel(gui, UDim2.fromOffset(16, 64), UDim2.fromOffset(230, 50))
	coinsLabel.TextColor3 = UIKit.theme.warning
	coinsLabel.Text = "Coins: ..."
	local _, bagLabel = panel(gui, UDim2.fromOffset(16, 120), UDim2.fromOffset(230, 64))
	bagLabel.TextSize = 20
	bagLabel.Text = "Fruit: ..."

	-- Shower countdown, top center.
	local showerFrame, showerLabel =
		panel(gui, UDim2.new(0.5, 0, 0, 64), UDim2.fromOffset(360, 50), Vector2.new(0.5, 0))
	showerLabel.TextSize = 22

	-- Hint line above the seed bar.
	local hintFrame, hintLabel =
		panel(gui, UDim2.new(0.5, 0, 1, -128), UDim2.fromOffset(620, 46), Vector2.new(0.5, 1))
	hintLabel.TextSize = 20
	hintFrame.Visible = false

	-- Seed bar, bottom center.
	local bar = Instance.new("ScrollingFrame")
	bar.Name = "SeedBar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -12)
	bar.Size = UDim2.fromOffset(720, 104)
	bar.BackgroundTransparency = 1
	bar.BorderSizePixel = 0
	bar.ScrollBarThickness = 4
	bar.ScrollingDirection = Enum.ScrollingDirection.X
	bar.AutomaticCanvasSize = Enum.AutomaticSize.X
	bar.CanvasSize = UDim2.new()
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = bar
	bar.Parent = gui

	-- Garden expansion, above Harvest All; text and color follow the stats.
	local expandButton = UIKit.button(gui, {
		text = "Expand",
		color = UIKit.theme.surface,
		position = UDim2.new(1, -16, 1, -250),
		anchor = Vector2.new(1, 1),
		size = UDim2.fromOffset(180, 56),
		textSize = 18,
		onClick = function()
			local result = ClientState.invoke("Expand")
			if result and result.ok then
				UIKit.notify("Garden expanded! +6 tiles", "success", 2)
			elseif result and result.error then
				UIKit.notify(result.error, "warning", 2)
			end
		end,
	})
	expandButton.Visible = false

	UIKit.button(gui, {
		text = "Harvest All",
		color = UIKit.theme.success,
		position = UDim2.new(1, -16, 1, -180),
		anchor = Vector2.new(1, 1),
		size = UDim2.fromOffset(180, 56),
		onClick = function()
			local result = ClientState.invoke("HarvestAll")
			if result and result.count == 0 then
				UIKit.notify("Nothing ready nearby. Stand in your garden.", "info", 2)
			elseif result then
				UIKit.notify(`Harvested {result.count}!`, "success", 2)
			end
		end,
	})

	-- Travel shortcuts, left column under the fruit bag.
	local shortcuts = {
		{ text = "Seeds", color = UIKit.theme.success, action = ShopClient.openSeedShop },
		{ text = "Sell", color = UIKit.theme.warning, action = ShopClient.sellAll },
		{ text = "Garden", color = UIKit.theme.primary, action = ShopClient.goToGarden },
		{ text = "Build", color = Color3.fromRGB(150, 90, 200), action = BuildClient.toggle },
		{ text = "Craft", color = Color3.fromRGB(200, 120, 60), action = CraftClient.open },
	}
	-- A list layout stacks them: UIKit grows buttons to a touch minimum on
	-- small screens, so fixed offsets would overlap.
	local column = Instance.new("Frame")
	column.Name = "Shortcuts"
	column.BackgroundTransparency = 1
	column.Position = UDim2.fromOffset(16, 196)
	column.Size = UDim2.fromOffset(150, 0)
	column.AutomaticSize = Enum.AutomaticSize.Y
	local stack = Instance.new("UIListLayout")
	stack.Padding = UDim.new(0, 8)
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	stack.Parent = column
	column.Parent = gui
	for position, shortcut in shortcuts do
		local button = UIKit.button(column, {
			text = shortcut.text,
			color = shortcut.color,
			anchor = Vector2.zero,
			size = UDim2.fromOffset(150, 54),
			onClick = shortcut.action,
		})
		button.LayoutOrder = position
	end

	local order = sortedPlants()
	local function renderBar()
		for _, child in bar:GetChildren() do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		local stats = ClientState.stats
		if not stats then
			return
		end
		for position, id in order do
			local count = stats.seeds[id] or 0
			if count > 0 then
				local plant = Config.plants[id]
				local selected = ClientState.selectedSeed == id
				local button = UIKit.button(bar, {
					text = `{plant.name}\nx{count}`,
					textSize = 18,
					color = if selected then UIKit.theme.primary else UIKit.theme.surface,
					size = UDim2.fromOffset(130, 88),
					anchor = Vector2.zero,
					onClick = function()
						ClientState.select(if ClientState.selectedSeed == id then nil else id)
					end,
				})
				button.LayoutOrder = position
				button.TextWrapped = true
				local swatch = Instance.new("Frame")
				swatch.Size = UDim2.new(1, -16, 0, 6)
				swatch.Position = UDim2.new(0, 8, 1, -12)
				swatch.BackgroundColor3 = color(plant.color)
				swatch.BorderSizePixel = 0
				swatch.Parent = button
			end
		end
	end

	local function render()
		local stats = ClientState.stats
		if not stats then
			return
		end
		coinsLabel.Text = "Coins: " .. UIKit.Layout.formatNumber(stats.coins)
		bagLabel.Text = `Fruit: {stats.fruits}/{stats.maxFruits}\nworth {UIKit.Layout.formatNumber(
			stats.fruitValue
		)}`
		bagLabel.TextColor3 = if stats.fruits >= stats.maxFruits
			then UIKit.theme.error
			else UIKit.theme.text
		local cost = stats.expansionCost
		-- Shown once the player has sold something, so it does not distract
		-- from the first plant-harvest-sell loop.
		expandButton.Visible = cost ~= nil and stats.harvested > 0
		if cost then
			expandButton.Text = `Expand +6\n{UIKit.Layout.formatNumber(cost)} coins`
			expandButton.BackgroundColor3 = if stats.coins >= cost
				then UIKit.theme.success
				else UIKit.theme.surface
		end
		local building = ClientState.mode == "build"
		bar.Visible = not building
		local hint = Hints.pick(Config, stats :: any)
		hintFrame.Visible = hint ~= nil and not building
		hintLabel.Text = hint or ""
		renderBar()
	end
	ClientState.changed:Connect(render)

	-- Countdown refresh.
	task.spawn(function()
		while true do
			local start = Workspace:GetAttribute("ShowerStart")
			local finish = Workspace:GetAttribute("ShowerEnd")
			local now = ClientState.now()
			if typeof(start) == "number" and typeof(finish) == "number" then
				showerFrame.Visible = true
				if now >= start and now < finish then
					showerLabel.Text = `METEOR SHOWER! {clock(finish - now)}`
					showerLabel.TextColor3 = UIKit.theme.warning
				else
					showerLabel.Text = `Meteor shower in {clock(start - now)}`
					showerLabel.TextColor3 = UIKit.theme.text
				end
			else
				showerFrame.Visible = false
			end
			task.wait(0.5)
		end
	end)
end

return Hud
