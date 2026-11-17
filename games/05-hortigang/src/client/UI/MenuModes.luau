--!nocheck
-- Modos (modeScreen in menu.ts): Partida rápida on top, then a card per mode with its description,
-- format, duration and goal. Choosing one sets App.selection.mode and goes back to Início.
local Locale = require(script.Parent.Parent.Locale)
local L = Locale.t

local MenuModes = {}

function MenuModes.new(ctx, parent)
	local App, S, Kit, C = ctx.App, ctx.S, ctx.Kit, ctx.C
	local screen = {}
	local list = ctx.scroll({ Name = "Modes", gap = 12, Parent = parent })

	local function choose(mode)
		App.selection.mode = mode
		ctx.save()
		ctx.goHome()
	end

	ctx.label({ Text = L("Escolha o modo"), TextSize = 28, TextColor3 = C.cream, stroke = 2, LayoutOrder = 1, Parent = list })

	-- Partida rápida.
	local selectedQuick = App.selection.mode == S.QUICK_MATCH
	local quick = ctx.button({
		Name = "Quick",
		light = true,
		color = Color3.fromHex("ffe08a"),
		Size = UDim2.new(1, 0, 0, 104),
		LayoutOrder = 2,
		Parent = list,
		onClick = function()
			choose(S.QUICK_MATCH)
		end,
	})
	if selectedQuick then
		quick:FindFirstChildOfClass("UIStroke").Color = C.leafDark
		quick:FindFirstChildOfClass("UIStroke").Thickness = 5
	end
	ctx.label({ Text = "⚡", TextSize = 44, Size = UDim2.new(0, 70, 1, 0), Position = UDim2.fromOffset(6, 0), Parent = quick })
	local quickTexts = ctx.stack({ gap = 2, Size = UDim2.new(1, -200, 1, 0), Position = UDim2.fromOffset(78, 0), Parent = quick })
	ctx.label({ Text = L("Partida rápida"), TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = quickTexts })
	local rotation = ctx.label({ TextSize = 14, Font = Kit.FONT_BODY, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = quickTexts })
	local tag = Kit.new("Frame", {
		Name = "Tag",
		Size = UDim2.fromOffset(108, 40),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = C.carrot,
		Rotation = -3,
		Parent = quick,
	}, { Kit.corner(10), Kit.stroke(3) })
	ctx.label({ Text = L("JOGAR JÁ"), TextSize = 18, TextColor3 = C.white, Size = UDim2.fromScale(1, 1), stroke = 2, Parent = tag })

	local function drawRotation()
		local now = ctx.now()
		local current = S.MODES[S.quickRotationMode(now)]
		rotation.Text = L(
			"Entra na partida online com mais gente, em qualquer modo. Sem ninguém on-line, o modo da vez é <b>{mode}</b> (troca a cada {minutes} min).",
			{ mode = if current then L(current.name) else "?", minutes = S.QUICK_ROTATION_MINUTES }
		)
	end
	drawRotation()

	ctx.label({ Text = L("Ou escolha um modo"), TextSize = 22, TextColor3 = C.cream, stroke = 2, LayoutOrder = 3, Parent = list })

	-- Grid of mode cards.
	local columns = math.max(1, math.floor((ctx.contentSize.X - 20) / 300))
	local grid = Kit.new("Frame", { Name = "Grid", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 4, Parent = list }, {
		Kit.new("UIGridLayout", {
			CellSize = UDim2.new(1 / columns, -12, 0, 178),
			CellPadding = UDim2.fromOffset(12, 14),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	})
	for i, id in S.MODE_IDS do
		local def = S.MODES[id]
		local card = ctx.MODE_CARD[id] or { icon = "🎮", color = C.leaf, goal = "" }
		local face = ctx.button({
			Name = id,
			light = true,
			color = C.cream,
			Size = UDim2.fromScale(1, 1),
			LayoutOrder = i,
			Parent = grid,
			onClick = function()
				choose(id)
			end,
		})
		face.ClipsDescendants = true
		if App.selection.mode == id then
			local stroke = face:FindFirstChildOfClass("UIStroke")
			stroke.Color = C.leafDark
			stroke.Thickness = 5
		end
		-- Colored band with the icon (stands in for the map thumbnail).
		local band = Kit.new("Frame", { Name = "Band", Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = card.color, BorderSizePixel = 0, Parent = face }, { Kit.corner(14) })
		Kit.new("Frame", { Name = "Square", Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 1, -14), BackgroundColor3 = card.color, BorderSizePixel = 0, Parent = band })
		ctx.label({
			Text = `{card.icon} {L(def.name)}`,
			TextSize = 21,
			TextColor3 = C.white,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(1, -20, 1, 0),
			Position = UDim2.fromOffset(12, 0),
			stroke = 2,
			ZIndex = 2,
			Parent = band,
		})
		ctx.label({
			Text = L(def.description),
			TextSize = 14,
			Font = Kit.FONT_BODY,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Size = UDim2.new(1, -20, 1, -96),
			Position = UDim2.fromOffset(10, 54),
			AutomaticSize = Enum.AutomaticSize.None,
			Parent = face,
		})
		local tags = ctx.stack({
			horizontal = true,
			gap = 6,
			Size = UDim2.new(1, -20, 0, 26),
			Position = UDim2.new(0, 10, 1, -34),
			Parent = face,
		})
		local duration = def.durationSeconds or 0
		for j, text in { if ctx.MODE_FORMAT[id] then L(ctx.MODE_FORMAT[id]) else "3v3", string.format("%d:%02d", duration // 60, duration % 60), L(card.goal) } do
			local p = ctx.pill({ Text = text, color = C.outline, TextColor3 = C.cream, TextSize = 13, LayoutOrder = j, Parent = tags })
			p.ZIndex = 2
		end
	end

	screen.tick = drawRotation
	function screen.refresh() end
	function screen.destroy() end
	return screen
end

return MenuModes
