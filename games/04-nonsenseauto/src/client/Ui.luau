-- UI construction helpers and theme.

local TweenService = game:GetService("TweenService")

local Ui = {}

Ui.FONT = Enum.Font.FredokaOne
Ui.FONT_BODY = Enum.Font.GothamBold

Ui.colors = {
	panel = Color3.fromRGB(28, 26, 40),
	card = Color3.fromRGB(45, 42, 62),
	cardLight = Color3.fromRGB(62, 58, 84),
	text = Color3.fromRGB(255, 255, 255),
	muted = Color3.fromRGB(170, 165, 195),
	green = Color3.fromRGB(70, 210, 100),
	red = Color3.fromRGB(240, 70, 80),
	gold = Color3.fromRGB(255, 205, 50),
	blue = Color3.fromRGB(70, 150, 255),
	purple = Color3.fromRGB(170, 90, 255),
	gray = Color3.fromRGB(95, 92, 115),
	cash = Color3.fromRGB(255, 215, 60),
	income = Color3.fromRGB(140, 255, 140),
}

function Ui.create(className: string, props: { [string]: any }?, children: { Instance }?): any
	local instance = Instance.new(className)
	local parent = nil
	for key, value in props or {} do
		if key == "Parent" then
			parent = value
		else
			(instance :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

function Ui.corner(radius: number?)
	return Ui.create("UICorner", { CornerRadius = UDim.new(0, radius or 10) })
end

function Ui.stroke(thickness: number?, color: Color3?)
	return Ui.create("UIStroke", {
		Thickness = thickness or 2,
		Color = color or Color3.new(0, 0, 0),
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
	})
end

function Ui.padding(all: number)
	local u = UDim.new(0, all)
	return Ui.create("UIPadding", { PaddingTop = u, PaddingBottom = u, PaddingLeft = u, PaddingRight = u })
end

function Ui.list(padding: number?, horizontal: boolean?, align: Enum.HorizontalAlignment?)
	return Ui.create("UIListLayout", {
		Padding = UDim.new(0, padding or 6),
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
	})
end

function Ui.label(props: { [string]: any }): TextLabel
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or Ui.FONT
	props.TextColor3 = props.TextColor3 or Ui.colors.text
	if props.TextScaled == nil then
		props.TextScaled = true
	end
	local children = { Ui.stroke(props.StrokeThickness or 2) }
	props.StrokeThickness = nil
	return Ui.create("TextLabel", props, children)
end

function Ui.pop(target: GuiObject, amount: number?)
	local scale = target:FindFirstChildOfClass("UIScale") or Ui.create("UIScale", { Parent = target })
	scale.Scale = 1 + (amount or 0.1)
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

function Ui.shake(target: GuiObject)
	task.spawn(function()
		local origin = target.Position
		for _, offset in { 8, -8, 5, -5, 2, 0 } do
			target.Position = origin + UDim2.fromOffset(offset, 0)
			task.wait(0.03)
		end
		target.Position = origin
	end)
end

-- Rounded, outlined button with a press animation.
function Ui.button(props: { [string]: any }, onClick: () -> ()): TextButton
	props.Font = props.Font or Ui.FONT
	props.TextColor3 = props.TextColor3 or Ui.colors.text
	props.BackgroundColor3 = props.BackgroundColor3 or Ui.colors.green
	props.AutoButtonColor = true
	if props.TextScaled == nil then
		props.TextScaled = true
	end
	local button = Ui.create("TextButton", props, {
		Ui.corner(10),
		Ui.stroke(2.5),
		Ui.create("UIPadding", {
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
			PaddingTop = UDim.new(0, 3),
			PaddingBottom = UDim.new(0, 3),
		}),
	})
	-- Text stroke for readability on bright buttons.
	button.TextStrokeTransparency = 0.6
	button.Activated:Connect(function()
		Ui.pop(button, 0.12)
		onClick()
	end)
	return button
end

return Ui
