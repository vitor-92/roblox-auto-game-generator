--!nocheck
-- Jogar com amigos (friendsScreen in menu.ts): join a private room by code, create one in the chosen
-- mode (optionally with everyone at level 1), the bot level, and invite Roblox friends: rooms live
-- inside this Roblox server, so friends have to join the same server first.
local SocialService = game:GetService("SocialService")

local Locale = require(script.Parent.Parent.Locale)
local L = Locale.t

local MenuFriends = {}

-- Same alphabet and length as the server's room codes (src/server/Lobby.luau).
local ROOM_CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
local ROOM_CODE_LENGTH = 5

local function normalizeRoomCode(raw)
	local code = string.upper((string.gsub(raw or "", "%s", "")))
	if #code ~= ROOM_CODE_LENGTH then
		return nil
	end
	for i = 1, #code do
		if not string.find(ROOM_CODE_ALPHABET, string.sub(code, i, i), 1, true) then
			return nil
		end
	end
	return code
end

function MenuFriends.new(ctx, parent)
	local App, S, Kit, C = ctx.App, ctx.S, ctx.Kit, ctx.C
	local screen = {}
	local list = ctx.scroll({ Name = "Friends", gap = 16, Parent = parent })
	local maxWidth = Kit.new("UISizeConstraint", { MaxSize = Vector2.new(760, math.huge) })

	local function card(order, title, hint)
		local holder, body = ctx.panel({ Name = title, gap = 10, LayoutOrder = order, Parent = list })
		maxWidth:Clone().Parent = holder
		ctx.label({ Text = title, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = body })
		local hintLabel = ctx.label({ Text = hint or "", TextSize = 15, Font = Kit.FONT_BODY, TextColor3 = C.soil, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = body })
		return body, hintLabel
	end

	---------------------------------------------------------------- join by code
	local joinBody = card(1, "🔑 " .. L("Entrar com código"), L("Quem entra pelo código joga o modo da sala. A sala precisa estar neste servidor do Roblox."))
	local joinRow = Kit.new("Frame", { Name = "Join", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 54), LayoutOrder = 3, Parent = joinBody })
	local box = Kit.new("TextBox", {
		Name = "Code",
		PlaceholderText = L("Código da sala"),
		Text = "",
		ClearTextOnFocus = false,
		Font = Kit.FONT,
		TextSize = 24,
		TextColor3 = C.outline,
		PlaceholderColor3 = C.gray,
		BackgroundColor3 = C.white,
		Size = UDim2.new(0.55, -6, 1, -6),
		Parent = joinRow,
	}, { Kit.corner(12), Kit.stroke(3) })
	local codeError = ctx.label({
		Text = L("Código inválido: são 5 letras ou números."),
		TextSize = 14,
		Font = Kit.FONT_BODY,
		TextColor3 = C.tomato,
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = false,
		LayoutOrder = 4,
		Parent = joinBody,
	})
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = string.upper((string.gsub(box.Text, "[^%w]", "")))
		if #clean > 8 then
			clean = string.sub(clean, 1, 8)
		end
		if clean ~= box.Text then
			box.Text = clean
		end
		codeError.Visible = false
	end)
	local function join()
		local code = normalizeRoomCode(box.Text)
		codeError.Visible = code == nil
		if code then
			ctx.play({ room = code })
		end
	end
	box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			join()
		end
	end)
	ctx.button({
		Name = "JoinButton",
		Text = L("Entrar na sala"),
		TextSize = 19,
		light = true,
		color = C.cream,
		Size = UDim2.new(0.45, -6, 1, 0),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = joinRow,
		onClick = join,
	})

	---------------------------------------------------------------- create
	local createBody, createHint = card(2, "🏠 " .. L("Criar sala privada"), "")
	local function drawCreateHint()
		local mode = ctx.modeCard(App.selection.mode)
		createHint.Text = L(
			"Modo: <b>{mode}</b> (troque no Início). Passe o código para os amigos que estão neste servidor; os lugares vazios ficam com bots.",
			{ mode = `{mode.icon} {L(mode.name)}` }
		)
	end
	drawCreateHint()
	local equalRow = Kit.new("Frame", { Name = "EqualLevels", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 3, Parent = createBody })
	ctx.switch({
		value = App.selection.equalLevels == true,
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = equalRow,
		onChange = function(value)
			App.selection.equalLevels = value
			ctx.save()
		end,
	})
	ctx.label({ Text = L("Níveis iguais: todos jogam no nível 1"), TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -84, 1, 0), Position = UDim2.fromOffset(80, 0), Parent = equalRow })
	ctx.button({
		Name = "Create",
		Text = L("Criar sala privada"),
		TextSize = 21,
		color = C.carrot,
		Size = UDim2.new(1, 0, 0, 54),
		LayoutOrder = 4,
		Parent = createBody,
		onClick = function()
			ctx.play({ create = true, equalLevels = App.selection.equalLevels == true })
		end,
	})

	---------------------------------------------------------------- invite
	local inviteBody = card(3, "📨 " .. L("Convidar amigos"), L("Salas privadas valem dentro deste servidor do Roblox: convide seus amigos para entrarem aqui com você e passe o código da sala."))
	ctx.button({
		Name = "Invite",
		Text = L("Convidar amigos"),
		TextSize = 20,
		color = C.blue,
		Size = UDim2.new(1, 0, 0, 50),
		LayoutOrder = 3,
		Parent = inviteBody,
		onClick = function()
			task.spawn(function()
				local player = App.player
				local okCan, can = pcall(function()
					return SocialService:CanSendGameInviteAsync(player)
				end)
				if okCan and can then
					local ok = pcall(function()
						SocialService:PromptGameInvite(player)
					end)
					if ok then
						return
					end
				end
				ctx.toast(L("Convites não estão disponíveis agora."), "error")
			end)
		end,
	})

	---------------------------------------------------------------- bot level
	local botsBody = card(4, "🤖 " .. L("Nível dos bots"), L("Vale no treino e nas salas privadas que você criar."))
	local levels = Kit.new("Frame", { Name = "Levels", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 50), LayoutOrder = 3, Parent = botsBody })
	local levelButtons = {}
	local function drawLevels()
		for level, face in levelButtons do
			local selected = App.selection.botLevel == level
			ctx.recolor(face, if selected then C.leaf else C.cream)
			face.TextColor3 = if selected then C.white else C.outline
			local stroke = face:FindFirstChildOfClass("UIStroke")
			stroke.Thickness = if selected then 4 else 3
		end
	end
	local count = #S.BOT_LEVELS
	for i, level in S.BOT_LEVELS do
		levelButtons[level] = ctx.button({
			Name = level,
			Text = if ctx.LEVEL_LABEL[level] then L(ctx.LEVEL_LABEL[level]) else level,
			TextSize = 19,
			light = true,
			color = C.cream,
			Size = UDim2.new(1 / count, -8, 1, -4),
			Position = UDim2.new((i - 1) / count, 4, 0, 0),
			Parent = levels,
			onClick = function()
				App.selection.botLevel = level
				ctx.save()
				drawLevels()
			end,
		})
	end
	drawLevels()

	function screen.refresh()
		drawCreateHint()
		drawLevels()
	end
	function screen.destroy() end
	return screen
end

return MenuFriends
