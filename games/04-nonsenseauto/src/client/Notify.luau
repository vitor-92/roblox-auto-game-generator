-- Toast notifications (stacked, top center) and big center banners.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Lang = require(script.Parent.Lang)
local Sound = require(script.Parent.Sound)
local Ui = require(script.Parent.Ui)

local Notify = {}

local player = Players.LocalPlayer
local gui = Ui.create("ScreenGui", {
	Name = "Notifications",
	ResetOnSpawn = false,
	DisplayOrder = 20,
	Parent = player:WaitForChild("PlayerGui"),
})

local toastHolder = Ui.create("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 110),
	Size = UDim2.fromOffset(420, 200),
	BackgroundTransparency = 1,
	Parent = gui,
}, { Ui.list(4, false, Enum.HorizontalAlignment.Center) })

local KIND_COLORS = {
	info = Color3.fromRGB(255, 255, 255),
	success = Color3.fromRGB(120, 255, 140),
	error = Color3.fromRGB(255, 110, 110),
	money = Color3.fromRGB(255, 220, 70),
}

local order = 0

function Notify.toast(text: string, kind: string?)
	order += 1
	local label = Ui.label({
		Text = text,
		TextColor3 = KIND_COLORS[kind or "info"] or KIND_COLORS.info,
		Size = UDim2.fromOffset(420, 30),
		LayoutOrder = order,
		Parent = toastHolder,
	})
	Ui.pop(label, 0.3)
	if kind == "error" then
		Sound.play("Error")
	end
	-- Keep at most 4 toasts.
	local toasts = {}
	for _, child in toastHolder:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(toasts, child)
		end
	end
	if #toasts > 4 then
		table.sort(toasts, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		toasts[1]:Destroy()
	end
	task.delay(2.6, function()
		if label.Parent then
			TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			task.wait(0.4)
			label:Destroy()
		end
	end)
end

function Notify.key(key: string, args: { [string]: any }?, kind: string?)
	Notify.toast(Lang.t(key, args), kind)
end

local bannerLabel = Ui.label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.32),
	Size = UDim2.fromScale(0.7, 0.1),
	Text = "",
	Visible = false,
	StrokeThickness = 4,
	Parent = gui,
})
Ui.create("UISizeConstraint", { MaxSize = Vector2.new(900, 90), Parent = bannerLabel })
local bannerSub = Ui.label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.32, 40),
	Size = UDim2.fromScale(0.5, 0.045),
	Text = "",
	Visible = false,
	Parent = gui,
})
Ui.create("UISizeConstraint", { MaxSize = Vector2.new(600, 36), Parent = bannerSub })

local bannerToken = 0

function Notify.banner(text: string, color: Color3?, subtitle: string?, duration: number?)
	bannerToken += 1
	local token = bannerToken
	bannerLabel.Text = text
	bannerLabel.TextColor3 = color or Color3.new(1, 1, 1)
	bannerLabel.TextTransparency = 0
	bannerLabel.Visible = true
	bannerSub.Text = subtitle or ""
	bannerSub.Visible = subtitle ~= nil
	bannerSub.TextTransparency = 0
	Ui.pop(bannerLabel, 0.7)
	task.delay(duration or 2.2, function()
		if token ~= bannerToken then
			return
		end
		TweenService:Create(bannerLabel, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(bannerSub, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		task.wait(0.4)
		if token == bannerToken then
			bannerLabel.Visible = false
			bannerSub.Visible = false
		end
	end)
end

return Notify
