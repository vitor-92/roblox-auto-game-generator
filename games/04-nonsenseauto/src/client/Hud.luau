-- Main HUD: cash counter, income, multipliers, side buttons, gift timer, event bar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventsConfig = require(Shared.Config.Events)
local Format = require(Shared.Format)
local Retention = require(Shared.Config.Retention)

local Lang = require(script.Parent.Lang)
local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local Hud = {}

local player = Players.LocalPlayer

local gui = Ui.create("ScreenGui", {
	Name = "Hud",
	ResetOnSpawn = false,
	DisplayOrder = 5,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Top: cash ---------------------------------------------------------------------

local top = Ui.create("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 4),
	Size = UDim2.fromOffset(360, 100),
	BackgroundTransparency = 1,
	Parent = gui,
})
local cashLabel = Ui.label({
	Text = "💰 0",
	Size = UDim2.new(1, 0, 0, 52),
	TextColor3 = Ui.colors.cash,
	StrokeThickness = 3,
	Parent = top,
})
local incomeLabel = Ui.label({
	Text = "+0/s",
	Position = UDim2.fromOffset(0, 52),
	Size = UDim2.new(1, 0, 0, 26),
	TextColor3 = Ui.colors.income,
	Parent = top,
})
local chips = Ui.create("Frame", {
	Position = UDim2.fromOffset(0, 80),
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	Parent = top,
}, { Ui.list(8, true, Enum.HorizontalAlignment.Center) })
local multChip = Ui.label({ Size = UDim2.fromOffset(150, 20), TextColor3 = Ui.colors.purple, Parent = chips })
local boostChip =
	Ui.label({ Size = UDim2.fromOffset(150, 20), TextColor3 = Ui.colors.gold, Visible = false, Parent = chips })

-- Left: buttons -------------------------------------------------------------------

local left = Ui.create("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 8, 0.5, 0),
	Size = UDim2.fromOffset(84, 420),
	BackgroundTransparency = 1,
	Parent = gui,
}, { Ui.list(8) })

local buttons = {
	{ panel = "Shop", icon = "🛒", key = "Button_Shop", color = Ui.colors.gold },
	{ panel = "Index", icon = "📖", key = "Button_Index", color = Ui.colors.blue },
	{ panel = "Quests", icon = "📜", key = "Button_Quests", color = Ui.colors.green },
	{ panel = "Rebirth", icon = "🔁", key = "Button_Rebirth", color = Ui.colors.purple },
	{ panel = "Codes", icon = "🎟️", key = "Button_Codes", color = Ui.colors.blue },
	{ panel = "Settings", icon = "⚙️", key = "Button_Settings", color = Ui.colors.gray },
}
local badges: { [string]: TextLabel } = {}

for i, def in buttons do
	local button = Ui.button({
		Text = "",
		Size = UDim2.fromOffset(78, 62),
		BackgroundColor3 = def.color,
		LayoutOrder = i,
		Parent = left,
	}, function()
		Panels.toggle(def.panel)
	end)
	Ui.label({ Text = def.icon, Size = UDim2.fromScale(1, 0.6), Parent = button })
	Ui.label({
		Text = Lang.t(def.key),
		Position = UDim2.fromScale(0, 0.6),
		Size = UDim2.fromScale(1, 0.4),
		Parent = button,
	})
	local badge = Ui.label({
		Text = "!",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 0,
		BackgroundColor3 = Ui.colors.red,
		Visible = false,
		ZIndex = 3,
		Parent = button,
	})
	Ui.corner(11).Parent = badge
	badges[def.panel] = badge
end

-- Right: gift + home ------------------------------------------------------------------

local right = Ui.create("Frame", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Size = UDim2.fromOffset(120, 200),
	BackgroundTransparency = 1,
	Parent = gui,
}, { Ui.list(8, false, Enum.HorizontalAlignment.Right) })

local giftButton = Ui.button({
	Text = "",
	Size = UDim2.fromOffset(110, 76),
	BackgroundColor3 = Ui.colors.red,
	LayoutOrder = 1,
	Parent = right,
}, function()
	Panels.open("Quests")
end)
Ui.label({ Text = "🎁", Size = UDim2.fromScale(1, 0.55), Parent = giftButton })
local giftLabel =
	Ui.label({ Text = "", Position = UDim2.fromScale(0, 0.55), Size = UDim2.fromScale(1, 0.45), Parent = giftButton })

Ui.button({
	Text = "🏠 " .. Lang.t("Button_Home"),
	Size = UDim2.fromOffset(110, 44),
	BackgroundColor3 = Ui.colors.blue,
	LayoutOrder = 2,
	Parent = right,
}, function()
	Store.request("home")
end)

local vaultLabel = Ui.label({
	Text = "",
	Size = UDim2.fromOffset(120, 40),
	TextColor3 = Ui.colors.cash,
	LayoutOrder = 3,
	Parent = right,
})
local pedestalLabel = Ui.label({
	Text = "",
	Size = UDim2.fromOffset(120, 22),
	Font = Ui.FONT_BODY,
	LayoutOrder = 4,
	Parent = right,
})

-- Bottom: event bar ----------------------------------------------------------------------

local eventBar = Ui.create("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	Size = UDim2.fromOffset(420, 64),
	BackgroundColor3 = Color3.fromRGB(20, 20, 30),
	BackgroundTransparency = 0.2,
	Visible = false,
	Parent = gui,
}, { Ui.corner(12), Ui.stroke(3) })
local eventTitle = Ui.label({ Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 4), Parent = eventBar })
local eventDesc = Ui.label({
	Size = UDim2.new(1, -16, 0, 22),
	Position = UDim2.fromOffset(8, 36),
	Font = Ui.FONT_BODY,
	Parent = eventBar,
})

-- Counter animation --------------------------------------------------------------------------

local shownCoins = 0
local targetCoins = 0

RunService.RenderStepped:Connect(function(dt)
	if shownCoins ~= targetCoins then
		local diff = targetCoins - shownCoins
		if math.abs(diff) < 1 then
			shownCoins = targetCoins
		else
			shownCoins += diff * math.min(1, dt * 8)
		end
		cashLabel.Text = "💰 " .. Format.short(shownCoins)
	end
end)

local currentEvent: { key: string, endsAt: number }? = nil

local function giftStatus(state): (number?, boolean)
	local session = Store.sessionSeconds()
	local claimed = state.playtime and state.playtime.claimed or {}
	for i, gift in Retention.PLAYTIME_GIFTS do
		if not (claimed[i] or claimed[tostring(i)]) then
			local remaining = gift.minutes * 60 - session
			return remaining, remaining <= 0
		end
	end
	return nil, false
end

local function hasClaimable(state): boolean
	if state.daily and state.daily.canClaim then
		return true
	end
	for _, quest in state.quests or {} do
		if not quest.claimed and quest.progress >= quest.target then
			return true
		end
	end
	local _, ready = giftStatus(state)
	return ready
end

local function refreshTimers()
	local state = Store.state
	if not state then
		return
	end
	local remaining, ready = giftStatus(state)
	if remaining == nil then
		giftButton.Visible = false
	elseif ready then
		giftLabel.Text = Lang.t("Hud_GiftReady")
		giftButton.BackgroundColor3 = Ui.colors.green
	else
		giftLabel.Text = Lang.duration(remaining :: number)
		giftButton.BackgroundColor3 = Ui.colors.red
	end
	badges.Quests.Visible = hasClaimable(state)
	badges.Rebirth.Visible = state.coins >= state.rebirthCost

	-- endsAt is the server's os.time(); compare against server time, not the device clock.
	local serverNow = workspace:GetServerTimeNow()
	if currentEvent and currentEvent.endsAt > serverNow then
		local def = EventsConfig.byKey[currentEvent.key]
		eventBar.Visible = true
		eventTitle.Text = Lang.t("Event_" .. currentEvent.key)
			.. " - "
			.. Lang.duration(currentEvent.endsAt - serverNow)
		eventTitle.TextColor3 = def and def.color or Ui.colors.text
		eventDesc.Text = Lang.t("Event_" .. currentEvent.key .. "_Desc")
	else
		eventBar.Visible = false
	end
	if state.boostRemaining and state.boostRemaining > 0 then
		boostChip.Visible = true
		boostChip.Text = "⚡ " .. Lang.t("Hud_Boost", { time = Lang.duration(state.boostRemaining) })
	else
		boostChip.Visible = false
	end
end

function Hud.setEvent(event: { key: string, endsAt: number }?)
	currentEvent = event
	refreshTimers()
end

function Hud.cashLabel(): TextLabel
	return cashLabel
end

function Hud.init()
	Store.onUpdated(function(state)
		if state.coins > targetCoins + 0.5 and targetCoins > 0 then
			Ui.pop(cashLabel, 0.06)
		end
		targetCoins = state.coins
		if shownCoins == 0 then
			shownCoins = state.coins
			cashLabel.Text = "💰 " .. Format.short(shownCoins)
		end
		incomeLabel.Text = "+" .. Format.short(state.incomePerSecond) .. Lang.t("Hud_PerSecond")
		multChip.Text = "✖️ " .. string.format("%.2f", state.multiplier):gsub("%.?0+$", "")
		local hasAuto = state.passes and state.passes.AutoCollect
		vaultLabel.Visible = not hasAuto
		vaultLabel.Text = "🏦 " .. Format.short(state.vault or 0)
		if state.characters then
			pedestalLabel.Text = Lang.t("Hud_Pedestals", { used = #state.characters, max = state.maxPedestals })
		end
	end)
	task.spawn(function()
		while true do
			refreshTimers()
			task.wait(1)
		end
	end)
end

return Hud
