-- Modal panel manager: one panel open at a time, built lazily, refreshed on state changes.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Lang = require(script.Parent.Lang)
local Sound = require(script.Parent.Sound)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local Panels = {}

export type PanelDef = {
	titleKey: string,
	color: Color3?,
	-- Builds content into `content` (a vertical scrolling frame). Returns a refresh function.
	build: (content: ScrollingFrame) -> (state: { [string]: any }) -> (),
}

local player = Players.LocalPlayer
local gui = Ui.create("ScreenGui", {
	Name = "Panels",
	ResetOnSpawn = false,
	DisplayOrder = 10,
	Parent = player:WaitForChild("PlayerGui"),
})

local defs: { [string]: PanelDef } = {}
local built: { [string]: { frame: Frame, refresh: (any) -> () } } = {}
local openName: string? = nil

function Panels.register(name: string, def: PanelDef)
	defs[name] = def
end

local function build(name: string)
	local def = defs[name]
	local frame = Ui.create("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.62, 0.74),
		BackgroundColor3 = Ui.colors.panel,
		Visible = false,
		Parent = gui,
	}, {
		Ui.corner(16),
		Ui.stroke(3),
		Ui.create("UISizeConstraint", { MinSize = Vector2.new(320, 280), MaxSize = Vector2.new(680, 540) }),
	})
	local header = Ui.create("Frame", {
		Size = UDim2.new(1, 0, 0, 50),
		BackgroundColor3 = def.color or Ui.colors.purple,
		Parent = frame,
	}, { Ui.corner(16) })
	Ui.label({
		Text = Lang.t(def.titleKey),
		Size = UDim2.new(1, -110, 1, -10),
		Position = UDim2.fromOffset(16, 5),
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 3,
		Parent = header,
	})
	Ui.button({
		Text = "X",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = Ui.colors.red,
		Parent = header,
	}, function()
		Panels.close()
	end)

	local content = Ui.create("ScrollingFrame", {
		Position = UDim2.fromOffset(10, 58),
		Size = UDim2.new(1, -20, 1, -66),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = frame,
	})
	local refresh = def.build(content)
	built[name] = { frame = frame, refresh = refresh }
end

function Panels.isOpen(name: string): boolean
	return openName == name
end

function Panels.open(name: string)
	if not defs[name] then
		return
	end
	if openName and openName ~= name then
		Panels.close()
	end
	if not built[name] then
		build(name)
	end
	local panel = built[name]
	openName = name
	panel.frame.Visible = true
	local scale = panel.frame:FindFirstChildOfClass("UIScale") or Ui.create("UIScale", { Parent = panel.frame })
	scale.Scale = 0.7
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	Sound.play("Click")
	if Store.state then
		panel.refresh(Store.state)
	end
end

function Panels.close()
	if openName and built[openName] then
		built[openName].frame.Visible = false
	end
	openName = nil
end

function Panels.toggle(name: string)
	if openName == name then
		Panels.close()
	else
		Panels.open(name)
	end
end

function Panels.init()
	Store.onChanged(function(state)
		if openName and built[openName] then
			built[openName].refresh(state)
		end
	end)
	-- Some panels show timers; refresh the open one every second.
	task.spawn(function()
		while true do
			task.wait(1)
			if openName and built[openName] and Store.state then
				built[openName].refresh(Store.state)
			end
		end
	end)
end

-- Shared building blocks for panels ----------------------------------------------

-- A horizontal card row: returns the card frame.
function Panels.card(parent: Instance, height: number, order: number): Frame
	return Ui.create("Frame", {
		Size = UDim2.new(1, -8, 0, height),
		BackgroundColor3 = Ui.colors.card,
		LayoutOrder = order,
		Parent = parent,
	}, { Ui.corner(10) })
end

function Panels.section(parent: Instance, text: string, order: number): TextLabel
	return Ui.label({
		Text = text,
		Size = UDim2.new(1, -8, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Ui.colors.gold,
		LayoutOrder = order,
		Parent = parent,
	})
end

return Panels
