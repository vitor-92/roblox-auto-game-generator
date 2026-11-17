--!nocheck
-- UI kit in the web version's style (packages/client/src/style.css): cream cards with a
-- thick dark outline, rounded corners, a hard drop shadow, bold rounded font.
local Locale = require(script.Parent.Parent.Locale)

local Kit = {}

Kit.COLORS = {
	cream = Color3.fromHex("fff3d6"),
	outline = Color3.fromHex("1a1a1a"),
	soil = Color3.fromHex("1d2b1a"),
	leaf = Color3.fromHex("4caf50"),
	leafDark = Color3.fromHex("355f2a"),
	grass = Color3.fromHex("8fc94f"),
	carrot = Color3.fromHex("ff8a1f"),
	tomato = Color3.fromHex("ff4d4d"),
	blue = Color3.fromHex("3d8bff"),
	red = Color3.fromHex("ff4d4d"),
	gold = Color3.fromHex("ffb300"),
	mint = Color3.fromHex("7cfccf"),
	green = Color3.fromHex("6ee26e"),
	white = Color3.new(1, 1, 1),
	gray = Color3.fromHex("9e9e9e"),
	shadow = Color3.fromHex("000000"),
}
Kit.FONT = Enum.Font.FredokaOne
Kit.FONT_BODY = Enum.Font.GothamBold

-- Instance helper: Kit.new("Frame", { Size = ..., Parent = ... }, { children })
function Kit.new(className, props, children)
	local inst = Instance.new(className)
	for k, v in props or {} do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function Kit.corner(radius)
	return Kit.new("UICorner", { CornerRadius = UDim.new(0, radius or 14) })
end

function Kit.stroke(thickness, color)
	return Kit.new("UIStroke", { Thickness = thickness or 3, Color = color or Kit.COLORS.outline, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function Kit.textStroke(thickness)
	return Kit.new("UIStroke", { Thickness = thickness or 2, Color = Kit.COLORS.outline, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual })
end

function Kit.padding(px)
	local u = UDim.new(0, px or 10)
	return Kit.new("UIPadding", { PaddingLeft = u, PaddingRight = u, PaddingTop = u, PaddingBottom = u })
end

function Kit.list(direction, gap, align)
	return Kit.new("UIListLayout", {
		FillDirection = direction or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 8),
		HorizontalAlignment = align or Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

-- Card: cream panel, dark outline, rounded, with a hard shadow behind it.
function Kit.card(props)
	props = props or {}
	local holder = Kit.new("Frame", {
		Name = props.Name or "Card",
		Size = props.Size or UDim2.fromOffset(300, 200),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	})
	Kit.new("Frame", {
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 6),
		BackgroundColor3 = Kit.COLORS.outline,
		ZIndex = 1,
		Parent = holder,
	}, { Kit.corner(props.radius or 18) })
	local body = Kit.new("Frame", {
		Name = "Body",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = props.color or Kit.COLORS.cream,
		ZIndex = 2,
		Parent = holder,
	}, { Kit.corner(props.radius or 18), Kit.stroke(3) })
	return holder, body
end

function Kit.label(props)
	props = props or {}
	local l = Kit.new("TextLabel", {
		Name = props.Name or "Label",
		Text = props.Text or "",
		Size = props.Size or UDim2.new(1, 0, 0, props.TextSize and props.TextSize + 8 or 28),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		Font = props.Font or Kit.FONT,
		TextSize = props.TextSize or 20,
		TextColor3 = props.TextColor3 or Kit.COLORS.outline,
		TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Center,
		TextYAlignment = props.TextYAlignment or Enum.TextYAlignment.Center,
		TextWrapped = props.TextWrapped ~= false,
		RichText = props.RichText or false,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 3,
		Parent = props.Parent,
	})
	if props.stroke then
		Kit.textStroke(props.stroke).Parent = l
	end
	return l
end

-- Chunky button with a hard shadow; `onClick` fires on activation. Returns the TextButton.
function Kit.button(props)
	props = props or {}
	local size = props.Size or UDim2.fromOffset(220, 56)
	local holder = Kit.new("Frame", {
		Name = props.Name or "Button",
		Size = size,
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 3,
		Parent = props.Parent,
	})
	Kit.new("Frame", {
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 5),
		BackgroundColor3 = Kit.COLORS.outline,
		ZIndex = (props.ZIndex or 3),
		Parent = holder,
	}, { Kit.corner(props.radius or 14) })
	local button = Kit.new("TextButton", {
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = props.color or Kit.COLORS.carrot,
		Text = props.Text or "",
		Font = props.Font or Kit.FONT,
		TextSize = props.TextSize or 22,
		TextColor3 = props.TextColor3 or Kit.COLORS.white,
		TextWrapped = true,
		AutoButtonColor = true,
		ZIndex = (props.ZIndex or 3) + 1,
		Parent = holder,
	}, { Kit.corner(props.radius or 14), Kit.stroke(3) })
	if props.textStroke ~= false then
		Kit.textStroke(2).Parent = button
	end
	if props.onClick then
		button.Activated:Connect(props.onClick)
	end
	return button, holder
end

-- Formats 1234567 as "1.234.567" (Portuguese, Spanish) or "1,234,567" (English).
function Kit.number(n)
	local s = tostring(math.floor(n))
	local sep = if Locale.lang == "en" then "," else "."
	local out = s:reverse():gsub("(%d%d%d)", "%1" .. sep):reverse()
	if out:sub(1, 1) == sep then
		out = out:sub(2)
	end
	return out

end

-- mm:ss
function Kit.clock(seconds)
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return Kit
