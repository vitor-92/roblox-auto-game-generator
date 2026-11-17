--!strict
-- Meteor Rush HUD: coins and backpack, the upgrades window, landing
-- markers for falling meteors and health bars on landed ones.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local MeteorRules = require(ReplicatedStorage.Shared.MeteorRules)
local UIKit = require(ReplicatedStorage.CommonClient.UIKit)

local Hud = {}

type Stats = {
	coins: number,
	backpack: { units: number, value: number },
	capacity: number,
	levels: { [string]: number },
	damage: number,
	meteorsBroken: number,
}

local ITEMS = {
	{ id = "pickaxe", name = "Pickaxe", stat = "damage" },
	{ id = "backpack", name = "Backpack", stat = "capacity" },
	{ id = "boots", name = "Boots", stat = "speed" },
	{ id = "radar", name = "Radar", stat = "range" },
}

local TAG = "Meteor"

local function remote(name: string): Instance
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
end

local function panel(gui: ScreenGui, position: UDim2, size: UDim2): (Frame, TextLabel)
	local frame = Instance.new("Frame")
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = UIKit.theme.background
	frame.BackgroundTransparency = 0.2
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UIKit.theme.corner
	corner.Parent = frame
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = UIKit.theme.font
	label.TextSize = 26
	label.TextColor3 = UIKit.theme.text
	label.Parent = frame
	frame.Parent = gui
	return frame, label
end

-- Red ring on the ground where a falling meteor will land.
local function watchLanding(meteor: BasePart)
	local landAt = meteor:GetAttribute("LandAt")
	if typeof(landAt) ~= "Vector3" or meteor:GetAttribute("Landed") == true then
		return
	end
	local ring = Instance.new("Part")
	ring.Name = "LandingMarker"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 70, 50)
	ring.Transparency = 0.4
	ring.Size = Vector3.new(0.2, meteor.Size.X * 1.4, meteor.Size.X * 1.4)
	ring.CFrame = CFrame.new(landAt.X, 0.15, landAt.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	local function cleanup()
		if ring.Parent then
			ring:Destroy()
		end
	end
	meteor:GetAttributeChangedSignal("Landed"):Connect(cleanup)
	meteor.Destroying:Connect(cleanup)
end

-- Health bar over a meteor, driven by its Health/MaxHealth attributes.
local function watchHealth(meteor: BasePart)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(120, 14)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, meteor.Size.Y / 2 + 2, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 120
	billboard.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	back.Parent = billboard
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = UIKit.theme.success
	fill.BorderSizePixel = 0
	fill.Parent = back
	billboard.Parent = meteor

	local function update()
		local health = meteor:GetAttribute("Health")
		local maxHealth = meteor:GetAttribute("MaxHealth")
		if typeof(health) == "number" and typeof(maxHealth) == "number" and maxHealth > 0 then
			fill.Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)
			billboard.Enabled = meteor:GetAttribute("Landed") == true and health < maxHealth
		end
	end
	meteor:GetAttributeChangedSignal("Health"):Connect(update)
	meteor:GetAttributeChangedSignal("Landed"):Connect(update)
	update()
end

local function onMeteor(instance: Instance)
	if instance:IsA("BasePart") then
		watchLanding(instance)
		watchHealth(instance)
	end
end

function Hud.start()
	local gui = UIKit.screen("Hud")
	-- Below the Roblox top bar.
	local _, coinsLabel = panel(gui, UDim2.fromOffset(16, 64), UDim2.fromOffset(220, 52))
	coinsLabel.TextColor3 = UIKit.theme.warning
	local _, bagLabel = panel(gui, UDim2.fromOffset(16, 124), UDim2.fromOffset(220, 52))
	coinsLabel.Text = "Coins: ..."
	bagLabel.Text = "Ore: ..."

	-- Onboarding line above the toolbar; hidden once the player knows the loop.
	local hintFrame, hintLabel =
		panel(gui, UDim2.new(0.5, -300, 1, -150), UDim2.fromOffset(600, 48))
	hintLabel.TextSize = 22
	hintLabel.TextWrapped = true
	hintFrame.Visible = false

	local stats: Stats? = nil
	local window = UIKit.window(gui, { title = "Upgrades" })

	local function renderUpgrades()
		for _, child in window.content:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local current = stats
		if not current then
			return
		end
		for order, item in ITEMS do
			local equipment = (Config.equipment :: any)[item.id]
			local level = current.levels[item.id] or 1
			local cost = MeteorRules.upgradeCost(equipment, level)
			local now = MeteorRules.value(equipment, level)
			local nextValue = if cost then MeteorRules.value(equipment, level + 1) else now
			local title = `{item.name} Lv {level}`
			if item.id == "pickaxe" then
				local look = MeteorRules.pickaxeLook(Config.pickaxeLooks, level)
				title = `{look.name} Pickaxe Lv {level}`
			end
			UIKit.card(window.content, {
				title = title,
				subtitle = if cost
					then `{item.stat}: {now} → {nextValue}`
					else `{item.stat}: {now} (max)`,
				action = if cost then UIKit.Layout.formatNumber(cost) .. " coins" else "Max",
				actionColor = if cost and current.coins >= cost
					then UIKit.theme.success
					else UIKit.theme.surface,
				order = order,
				onPress = function()
					if not cost then
						return
					end
					local upgrade = remote("Upgrade") :: RemoteFunction
					local ok, result = pcall(upgrade.InvokeServer, upgrade, item.id)
					if
						ok
						and typeof(result) == "table"
						and not result.ok
						and typeof(result.error) == "string"
					then
						UIKit.notify(result.error, "warning")
					end
				end,
			})
		end
	end

	UIKit.button(gui, {
		text = "Upgrades",
		color = UIKit.theme.primary,
		position = UDim2.new(0, 16, 0.5, 0),
		onClick = function()
			window.toggle()
			renderUpgrades()
		end,
	})

	local statsRemote = remote("Stats") :: RemoteEvent
	statsRemote.OnClientEvent:Connect(function(value: any)
		if typeof(value) ~= "table" then
			return
		end
		stats = value
		coinsLabel.Text = "Coins: " .. UIKit.Layout.formatNumber(value.coins)
		local full = value.backpack.units >= value.capacity
		bagLabel.Text = `Ore: {value.backpack.units}/{value.capacity}`
			.. (if full then "  FULL" else "")
		bagLabel.TextColor3 = if full then UIKit.theme.error else UIKit.theme.text
		local text = MeteorRules.hint(value, Config.equipment :: any)
		hintFrame.Visible = text ~= nil
		hintLabel.Text = text or ""
		if window.isOpen() then
			renderUpgrades()
		end
	end)

	for _, meteor in CollectionService:GetTagged(TAG) do
		onMeteor(meteor)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(onMeteor)
end

return Hud
