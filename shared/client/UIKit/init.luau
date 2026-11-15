--!strict
-- Client UI building blocks shared by every game, made for touch first.
-- Lives in ReplicatedStorage.CommonClient; require from LocalScripts only.
--
--   local UIKit = require(ReplicatedStorage.CommonClient.UIKit)
--   local gui = UIKit.screen("Hud")
--   local shop = UIKit.window(gui, { title = "Shop" })
--   UIKit.button(gui, { text = "Shop", onClick = shop.toggle, position = UDim2.new(0, 16, 0.5, 0) })
--   UIKit.card(shop.content, { title = "VIP", subtitle = "2x coins", action = "R$ 249", onPress = buy })
--   UIKit.notify("Saved!", "success")
--   UIKit.listenToServer() -- shows notifications sent through the "Notify" remote
--
-- Every screen gets a UIScale that follows the viewport, so layouts are
-- written once at 1280x720 and fit phones and monitors.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Layout = require(script.Layout)

export type Kind = "info" | "success" | "warning" | "error"
export type Window = {
	frame: Frame,
	content: ScrollingFrame,
	open: () -> (),
	close: () -> (),
	toggle: () -> (),
	isOpen: () -> boolean,
}

local UIKit = {}
UIKit.Layout = Layout

UIKit.theme = {
	background = Color3.fromRGB(24, 26, 38),
	surface = Color3.fromRGB(38, 42, 60),
	text = Color3.fromRGB(245, 246, 250),
	muted = Color3.fromRGB(170, 176, 196),
	primary = Color3.fromRGB(64, 156, 255),
	success = Color3.fromRGB(66, 196, 110),
	warning = Color3.fromRGB(250, 186, 50),
	error = Color3.fromRGB(235, 80, 80),
	robux = Color3.fromRGB(46, 180, 90),
	font = Font.fromEnum(Enum.Font.GothamBold),
	bodyFont = Font.fromEnum(Enum.Font.GothamMedium),
	corner = UDim.new(0, 12),
}

local player = Players.LocalPlayer
local currentScale = 1
local toastHolder: Frame? = nil

local function corner(parent: Instance, radius: UDim?)
	local instance = Instance.new("UICorner")
	instance.CornerRadius = radius or UIKit.theme.corner
	instance.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number)
	local instance = Instance.new("UIStroke")
	instance.Color = color
	instance.Thickness = thickness
	instance.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	instance.Parent = parent
end

local function label(
	parent: Instance,
	text: string,
	size: number,
	font: Font?,
	color: Color3?
): TextLabel
	local instance = Instance.new("TextLabel")
	instance.BackgroundTransparency = 1
	instance.Text = text
	instance.TextSize = size
	instance.FontFace = font or UIKit.theme.bodyFont
	instance.TextColor3 = color or UIKit.theme.text
	instance.TextWrapped = true
	instance.Parent = parent
	return instance
end

-- A ScreenGui with viewport-following scale. Reuses one with the same name.
function UIKit.screen(name: string, displayOrder: number?): ScreenGui
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	local existing = playerGui:FindFirstChild(name)
	if existing and existing:IsA("ScreenGui") then
		return existing
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = displayOrder or 0

	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	local function update()
		local camera = Workspace.CurrentCamera
		if camera then
			currentScale = Layout.scale(camera.ViewportSize.X, camera.ViewportSize.Y)
			uiScale.Scale = currentScale
		end
	end
	update()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	end

	gui.Parent = playerGui
	return gui
end

export type ButtonOptions = {
	text: string,
	onClick: () -> (),
	color: Color3?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	textSize: number?,
}

function UIKit.button(parent: Instance, options: ButtonOptions): TextButton
	local size = options.size or UDim2.fromOffset(160, 56)
	-- The touch minimum only applies to axes sized in pixels; an axis with a
	-- Scale part follows its parent and must keep its offset as given.
	local width, height = Layout.touchSize(size.X.Offset, size.Y.Offset, currentScale)
	if size.X.Scale ~= 0 then
		width = size.X.Offset
	end
	if size.Y.Scale ~= 0 then
		height = size.Y.Offset
	end

	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.BackgroundColor3 = options.color or UIKit.theme.primary
	button.Size = UDim2.new(size.X.Scale, width, size.Y.Scale, height)
	button.Position = options.position or UDim2.new()
	button.AnchorPoint = options.anchor or Vector2.new(0, 0.5)
	button.Text = options.text
	button.TextSize = options.textSize or 24
	button.FontFace = UIKit.theme.font
	button.TextColor3 = UIKit.theme.text
	button.TextScaled = false
	corner(button)
	stroke(button, Color3.new(0, 0, 0), 2)

	local press = Instance.new("UIScale")
	press.Parent = button
	local tweenInfo = TweenInfo.new(0.08, Enum.EasingStyle.Quad)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(press, tweenInfo, { Scale = 0.94 }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(press, tweenInfo, { Scale = 1 }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(press, tweenInfo, { Scale = 1 }):Play()
	end)
	button.Activated:Connect(options.onClick)

	button.Parent = parent
	return button
end

export type WindowOptions = { title: string, size: UDim2? }

-- A centered panel with a title, close button and scrolling content area.
-- Opening one window closes any other window open on the same screen.
function UIKit.window(parent: Instance, options: WindowOptions): Window
	local frame = Instance.new("Frame")
	frame.Name = options.title
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = options.size or UDim2.fromOffset(760, 500)
	frame.BackgroundColor3 = UIKit.theme.background
	frame.Visible = false
	frame:SetAttribute("UIKitWindow", true)
	corner(frame, UDim.new(0, 18))
	stroke(frame, UIKit.theme.surface, 3)

	local title = label(frame, options.title, 32, UIKit.theme.font)
	title.Size = UDim2.new(1, -140, 0, 60)
	title.Position = UDim2.fromOffset(24, 4)
	title.TextXAlignment = Enum.TextXAlignment.Left

	local content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.Position = UDim2.fromOffset(20, 72)
	content.Size = UDim2.new(1, -40, 1, -92)
	content.ScrollBarThickness = 6
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.CanvasSize = UDim2.new()
	content.Parent = frame

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(220, 260)
	grid.CellPadding = UDim2.fromOffset(16, 16)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = content

	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local window: Window
	local function open()
		for _, sibling in parent:GetChildren() do
			if
				sibling ~= frame
				and sibling:IsA("Frame")
				and sibling:GetAttribute("UIKitWindow")
			then
				sibling.Visible = false
			end
		end
		scale.Scale = 0.85
		frame.Visible = true
		TweenService:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	local function close()
		frame.Visible = false
	end
	window = {
		frame = frame,
		content = content,
		open = open,
		close = close,
		toggle = function()
			if frame.Visible then
				close()
			else
				open()
			end
		end,
		isOpen = function()
			return frame.Visible
		end,
	}

	UIKit.button(frame, {
		text = "X",
		onClick = close,
		color = UIKit.theme.error,
		size = UDim2.fromOffset(52, 52),
		position = UDim2.new(1, -12, 0, 12),
		anchor = Vector2.new(1, 0),
	})

	frame.Parent = parent
	return window
end

export type CardOptions = {
	title: string,
	subtitle: string?,
	action: string, -- button text, e.g. a price
	onPress: () -> (),
	actionColor: Color3?,
	order: number?,
}

-- An item card for shops and upgrade lists. Use inside a window's content.
function UIKit.card(parent: Instance, options: CardOptions): Frame
	local frame = Instance.new("Frame")
	frame.Name = options.title
	frame.BackgroundColor3 = UIKit.theme.surface
	frame.LayoutOrder = options.order or 0
	corner(frame)

	local title = label(frame, options.title, 24, UIKit.theme.font)
	title.Size = UDim2.new(1, -20, 0, 60)
	title.Position = UDim2.fromOffset(10, 10)

	if options.subtitle then
		local subtitle = label(frame, options.subtitle, 18, nil, UIKit.theme.muted)
		subtitle.Size = UDim2.new(1, -20, 0, 90)
		subtitle.Position = UDim2.fromOffset(10, 74)
		subtitle.TextYAlignment = Enum.TextYAlignment.Top
	end

	UIKit.button(frame, {
		text = options.action,
		onClick = options.onPress,
		color = options.actionColor or UIKit.theme.robux,
		size = UDim2.new(1, -20, 0, 56),
		position = UDim2.new(0.5, 0, 1, -12),
		anchor = Vector2.new(0.5, 1),
	})

	frame.Parent = parent
	return frame
end

-- A short message at the top of the screen that fades out by itself.
function UIKit.notify(text: string, kind: Kind?, seconds: number?)
	if not toastHolder then
		local gui = UIKit.screen("UIKitToasts", 100)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0)
		-- Below the top HUD band (games keep their run/coin panels above 120).
		holder.Position = UDim2.new(0.5, 0, 0, 130)
		holder.Size = UDim2.fromOffset(560, 400)
		local list = Instance.new("UIListLayout")
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.Padding = UDim.new(0, 8)
		list.Parent = holder
		holder.Parent = gui
		toastHolder = holder
	end

	local colors: { [string]: Color3 } = {
		info = UIKit.theme.primary,
		success = UIKit.theme.success,
		warning = UIKit.theme.warning,
		error = UIKit.theme.error,
	}
	local toast = Instance.new("Frame")
	toast.Size = UDim2.fromOffset(540, 56)
	toast.BackgroundColor3 = UIKit.theme.background
	corner(toast)
	stroke(toast, colors[kind or "info"], 3)
	local message = label(toast, text, 22, UIKit.theme.font)
	message.Size = UDim2.new(1, -24, 1, 0)
	message.Position = UDim2.fromOffset(12, 0)
	toast.Parent = toastHolder

	task.delay(seconds or 3, function()
		local fade = TweenInfo.new(0.3)
		TweenService:Create(toast, fade, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(message, fade, { TextTransparency = 1 }):Play()
		task.wait(0.3)
		toast:Destroy()
	end)
end

-- Shows notifications the server sends with Net.fire(player, "Notify", text, kind).
-- The server must call Net.declare("Notify") at startup.
function UIKit.listenToServer()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		local remote = remotes:WaitForChild("Notify") :: RemoteEvent
		remote.OnClientEvent:Connect(function(text: any, kind: any)
			if typeof(text) == "string" then
				UIKit.notify(text, if typeof(kind) == "string" then kind :: Kind else nil)
			end
		end)
	end)
end

return UIKit
