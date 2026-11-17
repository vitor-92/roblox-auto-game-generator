--!nocheck
-- ⚙️ Configurações (openSettings in menu.ts + packages/client/src/settings.ts): interface language,
-- sound effects and music on or off, and on a computer the key that arms the super (hold it and
-- click to fire). Saved in App.selection (lang, sfx, music, superKey = Enum.KeyCode name) with
-- App.saveSelection(); a new language goes through ctx.setLanguage, which redraws the menu.
local UserInputService = game:GetService("UserInputService")

local Locale = require(script.Parent.Parent.Locale)
local L = Locale.t

local MenuSettings = {}

MenuSettings.DEFAULT_SUPER_KEY = "Q"

-- Keys the game already uses: moving, attacking, emotes, menus (and Roblox's own: chat, console).
MenuSettings.RESERVED = {
	W = true,
	A = true,
	S = true,
	D = true,
	Up = true,
	Down = true,
	Left = true,
	Right = true,
	Space = true,
	Escape = true,
	Tab = true,
	Return = true,
	One = true,
	Two = true,
	Three = true,
	Four = true,
	Five = true,
	Six = true,
	LeftSuper = true,
	RightSuper = true,
	Slash = true, -- opens the chat
	F9 = true, -- developer console
	Unknown = true,
}

local DIGITS = { Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9" }
local NAMES = {
	LeftShift = "Shift",
	RightShift = "Shift direito",
	LeftControl = "Ctrl",
	RightControl = "Ctrl direito",
	LeftAlt = "Alt",
	RightAlt = "Alt Gr",
	CapsLock = "Caps Lock",
	Backquote = "'",
	Minus = "-",
	Equals = "=",
	LeftBracket = "[",
	RightBracket = "]",
	Semicolon = ";",
	Quote = "~",
	BackSlash = "\\",
	Comma = ",",
	Period = ".",
	Backspace = "Backspace",
}

-- Whether a key (Enum.KeyCode name) may be the super key.
function MenuSettings.canBeSuperKey(name)
	if type(name) ~= "string" or name == "" or MenuSettings.RESERVED[name] then
		return false
	end
	local ok, code = pcall(function()
		return Enum.KeyCode[name]
	end)
	return ok and code ~= nil
end

-- The saved super key, or the default when it is missing or not allowed.
function MenuSettings.superKey(App)
	local name = App.selection.superKey
	return if MenuSettings.canBeSuperKey(name) then name else MenuSettings.DEFAULT_SUPER_KEY
end

-- How a key is shown to the player: "Q", "F", "Shift", "Ctrl", "4"…
function MenuSettings.keyLabel(name)
	if #name == 1 then
		return name
	end
	if DIGITS[name] then
		return DIGITS[name]
	end
	local pad = string.match(name, "^Keypad(%a+)$")
	if pad then
		return "Num " .. (DIGITS[pad] or pad)
	end
	local named = NAMES[name]
	if named then
		-- Words ("Shift direito") are translated; symbols are shown as they are.
		return if string.find(named, "%a%a") then L(named) else named
	end
	return name
end

function MenuSettings.open(ctx)
	local App, Kit, C = ctx.App, ctx.Kit, ctx.C
	local listening = nil
	local keyboard = UserInputService.KeyboardEnabled
	local height = if keyboard then 560 else 420
	local modal
	modal = ctx.modal({
		Name = "Settings",
		Size = UDim2.fromOffset(math.min(540, ctx.contentSize.X - 10), math.min(height, ctx.size.Y - 30)),
		gap = 10,
		onClose = function()
			if listening then
				listening:Disconnect()
				listening = nil
			end
		end,
	})
	local sheet = modal.sheet
	-- The sheet scrolls when the screen is short.
	local list = ctx.scroll({ Name = "List", gap = 10, padTop = 0, Parent = sheet })
	list:FindFirstChildOfClass("UIListLayout").HorizontalAlignment = Enum.HorizontalAlignment.Left

	local head = Kit.new("Frame", { Name = "Head", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 1, Parent = list })
	ctx.label({ Text = "⚙️ " .. L("Configurações"), TextSize = 28, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -60, 1, 0), Parent = head })
	ctx.button({
		Text = "X", -- the game font has no "✕" glyph
		TextSize = 24,
		light = true,
		color = C.cream,
		Size = UDim2.fromOffset(44, 40),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = head,
		onClick = modal.close,
	})

	local order = 1
	local function section(text)
		order += 1
		ctx.label({ Text = text, TextSize = 20, TextColor3 = C.leafDark, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, Parent = list })
	end
	local function toggleRow(text, value, onChange)
		order += 1
		local row = Kit.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44), LayoutOrder = order, Parent = list })
		ctx.label({ Text = text, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -90, 1, 0), Parent = row })
		ctx.switch({ value = value, Position = UDim2.new(1, -4, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = row, onChange = onChange })
	end

	section(L("Idioma"))
	order += 1
	local langs = ctx.stack({ horizontal = true, gap = 10, Size = UDim2.new(1, 0, 0, 46), LayoutOrder = order, Parent = list })
	for i, lang in Locale.LANGS do
		local current = lang == Locale.lang
		ctx.button({
			Name = "Lang_" .. lang,
			Text = Locale.NAMES[lang],
			TextSize = 18,
			light = true,
			color = if current then C.gold else C.white,
			Size = UDim2.fromOffset(150, 44),
			LayoutOrder = i,
			Parent = langs,
			onClick = function()
				if lang ~= Locale.lang and ctx.setLanguage then
					ctx.setLanguage(lang)
				end
			end,
		})
	end

	section(L("Som"))
	toggleRow("🔊 " .. L("Efeitos sonoros"), App.selection.sfx ~= false, function(value)
		App.selection.sfx = value
		ctx.save()
	end)
	toggleRow("🎵 " .. L("Música"), App.selection.music ~= false, function(value)
		App.selection.music = value
		ctx.save()
	end)

	if keyboard then
		section(L("Controles no computador"))
		order += 1
		local row = Kit.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = list })
		local texts = ctx.stack({ gap = 2, Size = UDim2.new(1, -170, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = row })
		ctx.label({ Text = L("Tecla do super"), TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = texts })
		ctx.label({
			Text = L("Segure e clique para soltar o super. Soltou sem clicar, cancela. O botão direito solta na hora."),
			TextSize = 13,
			Font = Kit.FONT_BODY,
			TextColor3 = C.soil,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 2,
			Parent = texts,
		})
		order += 1
		local note = ctx.label({ Text = "", TextSize = 14, Font = Kit.FONT_BODY, TextColor3 = C.tomato, TextXAlignment = Enum.TextXAlignment.Left, Visible = false, LayoutOrder = order, Parent = list })
		local keyButton
		keyButton = ctx.button({
			Text = MenuSettings.keyLabel(MenuSettings.superKey(App)),
			TextSize = 20,
			light = true,
			color = C.white,
			Size = UDim2.fromOffset(160, 46),
			Position = UDim2.new(1, -4, 0, 0),
			AnchorPoint = Vector2.new(1, 0),
			Parent = row,
			onClick = function()
				if listening then
					return
				end
				keyButton.Text = L("Aperte uma tecla…")
				keyButton.TextSize = 15
				ctx.recolor(keyButton, C.gold)
				listening = UserInputService.InputBegan:Connect(function(input)
					if input.UserInputType ~= Enum.UserInputType.Keyboard then
						return
					end
					local name = input.KeyCode.Name
					if name ~= "Escape" then
						if not MenuSettings.canBeSuperKey(name) then
							note.Visible = true
							note.Text = L("A tecla {key} já é usada no jogo (andar, atacar, emotes). Escolha outra.", { key = MenuSettings.keyLabel(name) })
							return
						end
						note.Visible = false
						App.selection.superKey = name
						ctx.save()
					end
					if listening then
						listening:Disconnect()
						listening = nil
					end
					keyButton.Text = MenuSettings.keyLabel(MenuSettings.superKey(App))
					keyButton.TextSize = 20
					ctx.recolor(keyButton, C.white)
				end)
			end,
		})
	end

	section(L("Conta"))
	order += 1
	local player = App.player
	ctx.label({
		Text = L("Jogando como <b>{name}</b> (@{user}). Seu progresso fica salvo na sua conta do Roblox.", {
			name = ctx.escape(player and player.DisplayName or L("Jogador")),
			user = ctx.escape(player and player.Name or "?"),
		}),
		TextSize = 15,
		Font = Kit.FONT_BODY,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = order,
		Parent = list,
	})
	return modal
end

return MenuSettings
