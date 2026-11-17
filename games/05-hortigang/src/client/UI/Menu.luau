--!nocheck
-- Main menu (port of packages/client/src/menu.ts, nav.ts and the menu part of style.css).
--
--   local menu = Menu.new(App)   -- builds the (hidden) menu under App.screenGui
--   menu:show(screen?)           -- "home" (default), "mode", "character", "shop", "ranking", "friends"
--   menu:hide()                  -- hides it and frees the 3D preview (a match is starting)
--   menu:destroy()
--   menu:setLanguage(lang)       -- "pt" | "en" | "es": saves it and redraws everything (settings panel)
--   menu:relocalize()            -- redraws every text after Locale.lang changed elsewhere
--
-- Screens (all go back to Início):
--   Início (MenuHome), Modos (MenuModes), Personagens (MenuCharacters), Loja (MenuShop),
--   Ranking (MenuRanking), Jogar com amigos (MenuFriends); ⚙️ Configurações is a panel (MenuSettings).
-- Each screen module is `X.new(ctx, parent) -> { refresh(), destroy(), tick()? }`; `ctx` (built here)
-- carries App, the Sim, the shared widgets and navigation, so screens never require this module.
--
-- Layout: everything lives in a "canvas" frame measured in logical pixels (at least 960x540 on one
-- axis) with a UIScale, so the same layout fits phones and monitors. The header sits in the free
-- part of Roblox's top bar (GuiService.TopbarInset) when there is one.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local S = require(ReplicatedStorage.Shared.Sim)
local Kit = require(script.Parent.Kit)
local Preview = require(script.Parent.Preview)
local Locale = require(script.Parent.Parent.Locale)
local L = Locale.t

local SCREENS = {
	home = require(script.Parent.MenuHome),
	mode = require(script.Parent.MenuModes),
	character = require(script.Parent.MenuCharacters),
	shop = require(script.Parent.MenuShop),
	ranking = require(script.Parent.MenuRanking),
	friends = require(script.Parent.MenuFriends),
}
local MenuSettings = require(script.Parent.MenuSettings)

local C = Kit.COLORS

local Menu = {}
Menu.__index = Menu

----------------------------------------------------------------------------
-- Data (characters-ui.ts and the card data of menu.ts)
----------------------------------------------------------------------------
local hex = Color3.fromHex

-- How each character shows up in the interface: short name for small cards, icon, pitch, super, card color.
-- Texts in these tables are Portuguese keys: every place that shows them wraps them with Locale.t.
Menu.CHARACTER_UI = {
	["carrot-sniper"] = { short = "Cenoura", icon = "🥕", tagline = "Mira longe. Recuo maior ainda.", superName = "Chuva de Rodelas", color = hex("ff8a1f") },
	["broccoli-tank"] = { short = "Brócolis", icon = "🥦", tagline = "Duro na queda, macio no florete.", superName = "Floresta Instantânea", color = hex("4caf50") },
	["tomato-kamikaze"] = { short = "Tomate", icon = "🍅", tagline = "Entra inteiro. Sai como molho.", superName = "Explosão Suculenta", color = hex("e53935") },
	["corn-popper"] = { short = "Milho", icon = "🌽", tagline = "Pipoca, pressão e zero moderação.", superName = "Panela de Pressão", color = hex("ffc928") },
	["et-abductor"] = { short = "Abduzidor", icon = "👽", tagline = "Puxa a treta para perto.", superName = "Raio Trator", color = hex("7cfccf") },
	["blender-bot"] = { short = "Liquidificador", icon = "🤖", tagline = "Tritura primeiro. Calcula depois.", superName = "Modo Batida", color = hex("b0bec5") },
	["vacuum-bot"] = { short = "Aspirador", icon = "🌀", tagline = "Suga a briga inteira. E os tiros também.", superName = "Modo Turbo", color = hex("8fa8b8") },
	["toaster-bot"] = { short = "Torradeira", icon = "🍞", tagline = "Torrada na cara, e de tabela.", superName = "Torradeira de Guarda", color = hex("e0b070") },
	["et-scientist"] = { short = "Cientista", icon = "🧪", tagline = "Encolhe os grandões. Em nome da ciência.", superName = "Raio Encolhedor", color = hex("9be7c4") },
	["et-cloner"] = { short = "Clonador", icon = "👯", tagline = "Qual dos dois é o de verdade? O outro explode.", superName = "Clone Isca", color = hex("7fd6c2") },
	["onion-ninja"] = { short = "Cebola", icon = "🧅", tagline = "Rápida, sorrateira e faz todo mundo chorar.", superName = "Sumiço de Lágrimas", color = hex("c9a7e8") },
	["garlic-healer"] = { short = "Alho", icon = "🧄", tagline = "Cura os amigos. Espanta o resto.", superName = "Bafo de Alho", color = hex("e8e0c8") },
	["pepper-flamer"] = { short = "Pimenta", icon = "🌶️", tagline = "Arde na ida. Arde na volta.", superName = "Molho Infernal", color = hex("ff5722") },
	["baler-bot"] = { short = "Enfardadeira", icon = "🌾", tagline = "Fardo na cara. Rolo em todo mundo.", superName = "Rolo Gigante", color = hex("d9534f") },
	["sprinkler-bot"] = { short = "Irrigador", icon = "💦", tagline = "Molha os inimigos. Rega os amigos.", superName = "Chuva Boa", color = hex("4fb3d9") },
	["harvester-bot"] = { short = "Colheitadeira", icon = "🚜", tagline = "Colhe tudo. Inclusive você.", superName = "Colheita Total", color = hex("f2b632") },
	["seeder-bot"] = { short = "Semeadeira", icon = "🌱", tagline = "Planta hoje. Explode amanhã.", superName = "Safra Explosiva", color = hex("ff9a3c") },
}

Menu.ROLE_LABEL = {
	sniper = "Atirador de longe",
	tank = "Tanque",
	assassin = "Assassino",
	dps = "Dano contínuo",
	control = "Controle",
	brawler = "Briguento",
	area = "Dano em área",
	support = "Suporte",
	trickster = "Enganador",
	builder = "Construtor",
}

Menu.FACTION_LABEL = { veggie = "Vegetais", et = "Extraterrestres", robot = "Robôs" }

-- Mode cards: icon, accent color and the short goal (no map thumbnails on Roblox).
Menu.MODE_CARD = {
	["food-fight"] = { icon = "💥", color = hex("ff4d4d"), goal = "10 nocautes" },
	hill = { icon = "👑", color = hex("ffb300"), goal = "40 s na zona" },
	compost = { icon = "🌱", color = hex("9c7449"), goal = "12 sacos" },
	melon = { icon = "🍉", color = hex("4caf50"), goal = "3 gols" },
	potato = { icon = "🥔", color = hex("d9a441"), goal = "menos explosões" },
	salad = { icon = "🥗", color = hex("8bc34a"), goal = "último de pé" },
	harvest = { icon = "🌻", color = hex("3d8bff"), goal = "Horta Mãe" },
}
Menu.QUICK_CARD = { icon = "⚡", color = hex("ffb300"), name = "Partida rápida" }
-- Players per match shown on the card (3v3 when absent).
Menu.MODE_FORMAT = { salad = "todos x todos" }
Menu.LEVEL_LABEL = { easy = "Fácil", medium = "Médio", hard = "Difícil" }
Menu.SCREEN_TITLE = { mode = "Modos de jogo", character = "Personagens", shop = "Loja", ranking = "Ranking", friends = "Jogar com amigos" }

local FALLBACK_UI = { short = "?", icon = "❓", tagline = "", superName = "", color = C.gray }

----------------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------------
local function nowMs()
	return DateTime.now().UnixTimestampMillis
end

-- Text that goes into a RichText label.
local function escape(text)
	return (string.gsub(tostring(text or ""), "[&<>\"']", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" }))
end

local function colorHex(color)
	return "#" .. color:ToHex()
end

-- 6 -> "6", 5.5 -> "5,5" (one decimal at most, in the interface language).
local function decimal(n)
	return Locale.decimal(n)
end

-- "3 dias", "5 h", "12 min" (ranking-ui.ts).
local function timeLeft(ms)
	local minutes = math.max(1, math.floor(ms / 60000 + 0.5))
	if minutes < 60 then
		return L("{n} min", { n = minutes })
	end
	local hours = math.floor(minutes / 60 + 0.5)
	if hours < 48 then
		return L("{n} h", { n = hours })
	end
	return L("{n} dias", { n = math.floor(hours / 24 + 0.5) })
end

-- "5 h 12 min", "12 min" (shop-ui.ts).
local function clockText(ms)
	local minutes = math.max(1, math.ceil(ms / 60000))
	local hours = minutes // 60
	local rest = minutes % 60
	if hours == 0 then
		return L("{n} min", { n = rest })
	elseif rest == 0 then
		return L("{n} h", { n = hours })
	end
	return L("{h} h {m} min", { h = hours, m = rest })
end

-- Calls fn(...) and returns its first result, or nil (and a warning) if it errors.
local function safe(fn, ...)
	local ok, result = pcall(fn, ...)
	if not ok then
		warn("[Menu] " .. tostring(result))
		return nil
	end
	return result
end

----------------------------------------------------------------------------
-- Widgets in the web style (on top of Kit)
----------------------------------------------------------------------------
local DISABLED_COLOR = Color3.fromHex("cfc6b0")

local function label(props)
	props = props or {}
	local p = {
		Name = "Label",
		BackgroundTransparency = 1,
		Font = Kit.FONT,
		TextSize = 18,
		TextColor3 = C.outline,
		TextWrapped = true,
		RichText = true,
		Text = "",
	}
	if props.Size == nil then
		p.Size = UDim2.new(1, 0, 0, 0)
		p.AutomaticSize = Enum.AutomaticSize.Y
	end
	for k, v in props do
		if k ~= "stroke" and k ~= "Parent" then
			p[k] = v
		end
	end
	local l = Kit.new("TextLabel", p)
	if props.stroke then
		Kit.textStroke(props.stroke).Parent = l
	end
	l.Parent = props.Parent
	return l
end

local function setDisabled(face, disabled)
	face:SetAttribute("Disabled", if disabled then true else nil)
	face.AutoButtonColor = not disabled
	face.BackgroundColor3 = if disabled then DISABLED_COLOR else (face:GetAttribute("Color") or C.carrot)
	face.TextTransparency = if disabled then 0.3 else 0
end

local function recolor(face, color)
	face:SetAttribute("Color", color)
	if not face:GetAttribute("Disabled") then
		face.BackgroundColor3 = color
	end
end

-- Kit.button plus: RichText, a disabled state (setDisabled) and clicks ignored while disabled.
-- props.light = true: cream-style button with dark text and no text outline.
local function button(props)
	local color = props.color or C.carrot
	local light = props.light
	local face, holder = Kit.button({
		Name = props.Name,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		Text = props.Text or "",
		TextSize = props.TextSize or 20,
		TextColor3 = props.TextColor3 or (if light then C.outline else nil),
		Font = props.Font,
		color = color,
		radius = props.radius,
		textStroke = if light then false else props.textStroke,
		Parent = props.Parent,
	})
	face.RichText = true
	face:SetAttribute("Color", color)
	if props.onClick then
		face.Activated:Connect(function()
			if face:GetAttribute("Disabled") then
				return
			end
			props.onClick(face)
		end)
	end
	if props.disabled then
		setDisabled(face, true)
	end
	return face, holder
end

-- Card that grows with its content: a dark frame (the hard shadow) holding a cream body with a
-- vertical list. props.fixed = true keeps props.Size instead of growing.
-- Returns holder, body.
local function panel(props)
	props = props or {}
	local shadow = props.shadow or 5
	local fixed = props.fixed == true
	local holder = Kit.new("Frame", {
		Name = props.Name or "Panel",
		BackgroundColor3 = C.outline,
		BorderSizePixel = 0,
		Size = props.Size or UDim2.new(1, 0, 0, 0),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		AutomaticSize = if fixed then Enum.AutomaticSize.None else Enum.AutomaticSize.Y,
		LayoutOrder = props.LayoutOrder or 0,
		Active = props.Active == true,
	}, {
		Kit.corner(props.radius or 16),
		Kit.new("UIPadding", { PaddingBottom = UDim.new(0, shadow) }),
	})
	local body = Kit.new("Frame", {
		Name = "Body",
		BackgroundColor3 = props.color or C.cream,
		BorderSizePixel = 0,
		Size = if fixed then UDim2.fromScale(1, 1) else UDim2.new(1, 0, 0, 0),
		AutomaticSize = if fixed then Enum.AutomaticSize.None else Enum.AutomaticSize.Y,
		ClipsDescendants = props.clip == true,
		Active = props.Active == true,
		Parent = holder,
	}, { Kit.corner(props.radius or 16), Kit.stroke(3), Kit.padding(props.padding or 12) })
	if props.list ~= false then
		Kit.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, props.gap or 8),
			HorizontalAlignment = props.align or Enum.HorizontalAlignment.Left,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = body,
		})
	end
	holder.Parent = props.Parent
	return holder, body
end

-- Vertical scrolling list (grows with its content).
local function scroll(props)
	props = props or {}
	local sf = Kit.new("ScrollingFrame", {
		Name = props.Name or "Scroll",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = C.cream,
		ScrollBarImageTransparency = 0.25,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		LayoutOrder = props.LayoutOrder or 0,
	}, {
		Kit.new("UIPadding", {
			PaddingTop = UDim.new(0, props.padTop or 14),
			PaddingBottom = UDim.new(0, 18),
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 10),
		}),
	})
	if props.list ~= false then
		Kit.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, props.gap or 12),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = sf,
		})
	end
	sf.Parent = props.Parent
	return sf
end

-- Transparent frame with a list layout (vertical by default) that grows with its content.
local function stack(props)
	props = props or {}
	local horizontal = props.horizontal == true
	local f = Kit.new("Frame", {
		Name = props.Name or "Stack",
		BackgroundTransparency = 1,
		Size = props.Size or UDim2.new(1, 0, 0, 0),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		AutomaticSize = props.AutomaticSize or (if props.Size then Enum.AutomaticSize.None else Enum.AutomaticSize.Y),
		LayoutOrder = props.LayoutOrder or 0,
	}, {
		Kit.new("UIListLayout", {
			FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
			Padding = UDim.new(0, props.gap or 8),
			HorizontalAlignment = props.align or Enum.HorizontalAlignment.Left,
			VerticalAlignment = props.valign or Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	f.Parent = props.Parent
	return f
end

-- Progress bar: dark track with a colored fill. Returns the track and a setter for the share (0..1).
local function bar(props)
	local track = Kit.new("Frame", {
		Name = props.Name or "Bar",
		BackgroundColor3 = props.track or C.soil,
		BorderSizePixel = 0,
		Size = props.Size or UDim2.new(1, 0, 0, 14),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
	}, { Kit.corner(999), Kit.stroke(2) })
	local fill = Kit.new("Frame", {
		Name = "Fill",
		BackgroundColor3 = props.color or C.green,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		Parent = track,
	}, { Kit.corner(999) })
	local function set(share)
		share = math.clamp(share or 0, 0, 1)
		fill.Size = UDim2.fromScale(share, 1)
		fill.Visible = share > 0.001
	end
	set(props.share)
	track.Parent = props.Parent
	return track, set
end

-- Rounded tag with text ("⬆ 2", "Skin do dia"). Returns the frame and its label.
local function pill(props)
	local f = Kit.new("Frame", {
		Name = props.Name or "Pill",
		BackgroundColor3 = props.color or C.tomato,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
	}, {
		Kit.corner(999),
		Kit.stroke(2),
		Kit.new("UIPadding", {
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
			PaddingTop = UDim.new(0, 2),
			PaddingBottom = UDim.new(0, 2),
		}),
	})
	local l = label({
		Text = props.Text or "",
		TextSize = props.TextSize or 14,
		TextColor3 = props.TextColor3 or C.white,
		TextWrapped = false,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		Parent = f,
	})
	f.Parent = props.Parent
	return f, l
end

-- On/off switch. Returns the button and set(value).
local function switch(props)
	local value = props.value == true
	local b = Kit.new("TextButton", {
		Name = "Switch",
		Text = "",
		AutoButtonColor = false,
		Size = props.Size or UDim2.fromOffset(68, 36),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundColor3 = C.gray,
	}, { Kit.corner(999), Kit.stroke(3) })
	local knob = Kit.new("Frame", {
		Name = "Knob",
		Size = UDim2.new(0, 26, 0, 26),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = C.white,
		Parent = b,
	}, { Kit.corner(999), Kit.stroke(2) })
	local function set(v)
		value = v == true
		b.BackgroundColor3 = if value then C.leaf else C.gray
		knob.Position = if value then UDim2.new(1, -31, 0.5, 0) else UDim2.new(0, 5, 0.5, 0)
	end
	set(value)
	b.Activated:Connect(function()
		set(not value)
		if props.onChange then
			props.onChange(value)
		end
	end)
	b.Parent = props.Parent
	return b, set
end

-- Big menu button with an icon, a title, a line under it and an optional badge in the corner
-- (Personagens, Loja, Ranking, Modo...). Returns { face, holder, set(fields) } where fields may
-- carry icon, title, sub, badge (text or false), badgeColor, badgeTextColor.
local function entry(props)
	local face, holder = button({
		Name = props.Name or "Entry",
		light = true,
		color = props.color or C.cream,
		Size = props.Size or UDim2.new(1, 0, 0, 64),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		Parent = props.Parent,
		onClick = props.onClick,
	})
	local iconWidth = props.iconWidth or 56
	local icon = label({
		Name = "Icon",
		Text = props.icon or "",
		TextSize = props.iconSize or 30,
		TextWrapped = false,
		Size = UDim2.new(0, iconWidth, 1, 0),
		Position = UDim2.fromOffset(6, 0),
		Parent = face,
	})
	local texts = stack({
		Name = "Texts",
		gap = 0,
		Size = UDim2.new(1, -(iconWidth + 18), 1, 0),
		Position = UDim2.fromOffset(iconWidth + 10, 0),
		Parent = face,
	})
	local title = label({
		Name = "Title",
		Text = props.title or "",
		TextSize = props.titleSize or 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
		Parent = texts,
	})
	local sub = label({
		Name = "Sub",
		Text = props.sub or "",
		TextSize = props.subSize or 14,
		Font = Kit.FONT_BODY,
		TextColor3 = C.leafDark,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 2,
		Visible = (props.sub or "") ~= "",
		Parent = texts,
	})
	-- Inside the card's top-right corner: hanging over the edge, the card above covered it.
	local badge, badgeLabel = pill({ Name = "Badge", Position = UDim2.new(1, -10, 0, 8), AnchorPoint = Vector2.new(1, 0), Parent = face })
	badge.Visible = false
	local obj = { face = face, holder = holder, icon = icon, title = title, sub = sub }
	function obj.set(fields)
		if fields.icon ~= nil then
			icon.Text = fields.icon
		end
		if fields.title ~= nil then
			title.Text = fields.title
		end
		if fields.sub ~= nil then
			sub.Text = fields.sub
			sub.Visible = fields.sub ~= ""
		end
		if fields.badge ~= nil then
			badge.Visible = fields.badge ~= false and fields.badge ~= ""
			if badge.Visible then
				badgeLabel.Text = fields.badge
				badge.BackgroundColor3 = fields.badgeColor or C.tomato
				badgeLabel.TextColor3 = fields.badgeTextColor or C.white
			end
		end
	end
	obj.set(props)
	return obj
end

-- Destroys every child except layout helpers (UIListLayout, UIPadding...).
local function clear(frame)
	for _, child in frame:GetChildren() do
		if not child:IsA("UIComponent") then
			child:Destroy()
		end
	end
end

----------------------------------------------------------------------------
-- Menu
----------------------------------------------------------------------------
local function validateSelection(App)
	local sel = App.selection
	if not S.isCharacterId(sel.character) then
		sel.character = "carrot-sniper"
	end
	if not S.isMatchMode(sel.mode) then
		sel.mode = "food-fight"
	end
	if not S.isBotLevel(sel.botLevel) then
		sel.botLevel = "medium"
	end
	if sel.equalLevels == nil then
		local saved = App.meta and App.meta.settings
		sel.equalLevels = saved ~= nil and saved.equalLevels == true
	end
end

function Menu.new(App)
	local self = setmetatable({}, Menu)
	self.App = App
	self.visible = false
	self.destroyed = false
	self.screen = nil
	self.screenName = nil
	self.connections = {}
	self.modals = {}

	validateSelection(App)

	-- Root: fills the ScreenGui in real pixels (background), canvas inside in logical pixels.
	local root = Kit.new("Frame", {
		Name = "Menu",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.soil,
		BorderSizePixel = 0,
		ZIndex = 5,
		Visible = false,
		Active = true,
	})
	self.root = root
	self:_buildBackdrop()

	local canvas = Kit.new("Frame", { Name = "Canvas", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = root })
	self.uiScale = Kit.new("UIScale", { Scale = 1, Parent = canvas })
	self.canvas = canvas

	self.header = Kit.new("Frame", { Name = "Header", BackgroundTransparency = 1, ZIndex = 2, Parent = canvas })
	self.nav = Kit.new("Frame", { Name = "Nav", BackgroundTransparency = 1, Visible = false, ZIndex = 2, Parent = canvas })
	self.content = Kit.new("Frame", { Name = "Content", BackgroundTransparency = 1, ZIndex = 2, Parent = canvas })
	self.overlay = Kit.new("Frame", { Name = "Overlay", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = canvas })
	self.toastLayer = Kit.new("Frame", { Name = "Toasts", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = canvas })

	self.ctx = self:_makeContext()
	self:_buildHeader()

	root.Parent = App.screenGui

	table.insert(self.connections, root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout()
	end))
	pcall(function()
		table.insert(self.connections, GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(function()
			self:_layout()
		end))
	end)
	self:_layout()

	-- The profile changed (match reward, purchase, level up...): redraw what shows it. Deferred so
	-- App.loadProfile has stored App.meta too.
	table.insert(self.connections, App.profileChanged:connect(function()
		task.defer(function()
			if self.visible and not self.destroyed then
				self:_refresh()
			end
		end)
	end))
	-- Server messages: errors become a toast while the menu is on screen.
	table.insert(self.connections, App.messageReceived:connect(function(message)
		if not self.visible or self.destroyed or type(message) ~= "table" then
			return
		end
		if message.t == "error" and message.message then
			-- `key` + `vars`: a server text with placeholders; otherwise the Portuguese text itself is the key.
			local key = if type(message.key) == "string" then message.key else tostring(message.message)
			self.ctx.toast(L(key, if type(message.vars) == "table" then message.vars else nil), "error")
		elseif message.t == "purchase" and type(message.seeds) == "number" then
			self.ctx.toast("✨ " .. L("+{n} Sementes Mágicas!", { n = message.seeds }), "ok")
		end
	end))

	-- Countdowns (skin of the day, ranked mode of the hour).
	task.spawn(function()
		while not self.destroyed do
			task.wait(1)
			if self.visible and self.screen and self.screen.tick then
				local ok, err = pcall(self.screen.tick)
				if not ok then
					warn("[Menu] tick: " .. tostring(err))
				end
			end
		end
	end)

	return self
end

function Menu:_buildBackdrop()
	local root = self.root
	-- Grass field cut diagonally (#8fc94f / #477630) with darker stripes and a soil vignette.
	local field = Kit.new("Frame", { Name = "Field", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, BorderSizePixel = 0, ZIndex = 1, Parent = root })
	Kit.new("UIGradient", {
		Rotation = 70,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("8fc94f")),
			ColorSequenceKeypoint.new(0.42, hex("8fc94f")),
			ColorSequenceKeypoint.new(0.4201, hex("477630")),
			ColorSequenceKeypoint.new(1, hex("477630")),
		}),
		Parent = field,
	})
	local shade = Kit.new("Frame", { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.soil, BorderSizePixel = 0, ZIndex = 1, Parent = root })
	Kit.new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.82), NumberSequenceKeypoint.new(1, 0.2) }),
		Parent = shade,
	})
	-- Two big pale rings and a few leaves, like .menu-backdrop.
	for _, ring in { { pos = UDim2.fromScale(-0.08, -0.2) }, { pos = UDim2.fromScale(0.82, 0.62) } } do
		local r = Kit.new("Frame", {
			Name = "Ring",
			Size = UDim2.fromScale(0.42, 0.42),
			Position = ring.pos,
			BackgroundTransparency = 1,
			ZIndex = 1,
			Parent = root,
		}, { Kit.corner(9999), Kit.new("UIAspectRatioConstraint", { AspectRatio = 1 }) })
		Kit.new("UIStroke", { Thickness = 22, Color = C.cream, Transparency = 0.92, Parent = r })
	end
	for _, leaf in { { 0.08, 0.3, 35 }, { 0.28, 0.08, 95 }, { 0.9, 0.2, -25 }, { 0.7, 0.88, 135 }, { 0.14, 0.86, 65 } } do
		Kit.new("Frame", {
			Name = "Leaf",
			Size = UDim2.fromOffset(42, 74),
			Position = UDim2.fromScale(leaf[1], leaf[2]),
			Rotation = leaf[3],
			BackgroundColor3 = C.cream,
			BackgroundTransparency = 0.92,
			ZIndex = 1,
			Parent = root,
		}, { Kit.corner(30) })
	end
end

function Menu:_buildHeader()
	local header = self.header
	clear(header)
	-- Logo: "Horti" green, "Gang" carrot, thick outline, a bit tilted.
	local logo = label({
		Name = "Logo",
		Text = `Horti<font color="#ff8a1f">Gang</font>`,
		TextColor3 = C.green,
		TextSize = 34,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(0, 190, 1, 0),
		Rotation = -2,
		stroke = 3,
		Parent = header,
	})
	self.logo = logo
	local tag = Kit.new("Frame", {
		Name = "Tagline",
		BackgroundColor3 = C.outline,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(176, 22),
		Position = UDim2.new(0, 196, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Rotation = 1,
		Parent = header,
	})
	label({ Text = L("TRETA NA HORTA") .. " · 3v3", TextSize = 13, Font = Kit.FONT_BODY, TextColor3 = C.gold, Size = UDim2.fromScale(1, 1), Parent = tag })
	self.tagline = tag

	-- Right: player badge and ⚙️.
	local right = stack({
		Name = "Right",
		horizontal = true,
		gap = 10,
		align = Enum.HorizontalAlignment.Right,
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = header,
	})
	local badge, badgeLabel = pill({
		Name = "Player",
		color = C.cream,
		TextColor3 = C.outline,
		TextSize = 18,
		LayoutOrder = 1,
		Parent = right,
	})
	badgeLabel.Font = Kit.FONT
	self.playerBadge = badgeLabel
	self.playerBadgeFrame = badge
	button({
		Name = "Settings",
		Text = "⚙️",
		TextSize = 22,
		light = true,
		color = C.cream,
		Size = UDim2.fromOffset(44, 40),
		LayoutOrder = 2,
		Parent = right,
		onClick = function()
			MenuSettings.open(self.ctx)
		end,
	})
	self:_refreshHeader()
end

function Menu:_refreshHeader()
	local App = self.App
	local ui = Menu.CHARACTER_UI[App.selection.character] or FALLBACK_UI
	local name = App.player and App.player.DisplayName or L("Jogador")
	self.playerBadge.Text = `{ui.icon} {escape(name)}`
end

-- Builds the bar under the header of every screen but Início: "← Início", the title, and the
-- Sementes Mágicas on the Loja.
function Menu:_buildNav(name)
	local nav = self.nav
	clear(nav)
	self.navBalance = nil
	if name == "home" then
		nav.Visible = false
		return
	end
	nav.Visible = true
	button({
		Name = "Back",
		Text = "← " .. L("Início"),
		TextSize = 20,
		light = true,
		color = C.cream,
		Size = UDim2.new(0, 132, 0, 42),
		Position = UDim2.new(0, 0, 0.5, -3),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = nav,
		onClick = function()
			self.ctx.goHome()
		end,
	})
	label({
		Name = "Title",
		Text = L(Menu.SCREEN_TITLE[name] or ""),
		TextSize = 28,
		TextColor3 = C.cream,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false,
		Size = UDim2.new(1, -150, 1, 0),
		Position = UDim2.fromOffset(148, 0),
		stroke = 2,
		Parent = nav,
	})
	if name == "shop" then
		local f, l = pill({
			Name = "Balance",
			color = C.cream,
			TextColor3 = C.outline,
			TextSize = 18,
			Position = UDim2.new(1, 0, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Parent = nav,
		})
		l.Font = Kit.FONT
		self.navBalance = l
		self.navBalanceFrame = f
		self:_refreshNav()
	end
end

function Menu:_refreshNav()
	if self.navBalance then
		local profile = self.App.profile
		self.navBalanceFrame.Visible = profile ~= nil
		if profile then
			self.navBalance.Text = "✨ " .. L("<b>{n}</b> Sementes Mágicas", { n = Kit.number(profile.magicSeeds or 0) })
		end
	end
end

-- Places header, nav and content for the current screen size.
function Menu:_layout()
	local abs = self.root.AbsoluteSize
	if abs.X < 2 or abs.Y < 2 then
		return
	end
	local s = math.clamp(math.min(abs.X / 960, abs.Y / 540), 0.35, 1.5)
	local ctx = self.ctx
	ctx.scale = s
	self.uiScale.Scale = s
	local W, H = abs.X / s, abs.Y / s
	self.canvas.Size = UDim2.fromOffset(W, H)
	ctx.size = Vector2.new(W, H)

	-- Phones: keep clear of the notch on the sides.
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local side = math.max(16, if touchOnly then 44 / s else 16)

	-- Header: in the free part of Roblox's top bar when there is one, below it otherwise.
	local headerTop, headerH, headerX, headerW
	local okRect, rect = pcall(function()
		return GuiService.TopbarInset
	end)
	if okRect and rect and rect.Width > 300 and rect.Height > 20 then
		headerX = rect.Min.X / s + 8
		headerW = rect.Width / s - 16
		headerTop = rect.Min.Y / s
		headerH = math.max(40, rect.Height / s)
	else
		local inset = GuiService:GetGuiInset()
		headerX = side
		headerW = W - side * 2
		headerTop = inset.Y / s + 6
		headerH = 52
	end
	self.header.Position = UDim2.fromOffset(headerX, headerTop)
	self.header.Size = UDim2.fromOffset(headerW, headerH)
	self.logo.TextSize = math.clamp(headerH * 0.78, 26, 40)
	self.logo.Size = UDim2.new(0, self.logo.TextSize * 5.4, 1, 0)
	self.tagline.Position = UDim2.new(0, self.logo.TextSize * 5.4 + 6, 0.5, 0)
	self.tagline.Visible = headerW > 720

	local contentW = math.min(W - side * 2, 1400)
	local contentX = (W - contentW) / 2
	local top = headerTop + headerH + 6
	self.headerBottom = headerTop + headerH
	local navH = if self.screenName and self.screenName ~= "home" then 52 else 0
	self.nav.Position = UDim2.fromOffset(contentX, top)
	self.nav.Size = UDim2.fromOffset(contentW, 52)
	self.content.Position = UDim2.fromOffset(contentX, top + navH)
	self.content.Size = UDim2.fromOffset(contentW, math.max(200, H - top - navH - 6))
	ctx.contentSize = Vector2.new(contentW, math.max(200, H - top - navH - 6))

	-- Wide (landscape) or narrow (portrait) layouts: screens are drawn again when it flips.
	local wide = W >= 760 and W >= H * 1.1
	if wide ~= ctx.wide then
		ctx.wide = wide
		if self.visible and self.screenName then
			local name = self.screenName
			task.defer(function()
				if self.visible and self.screenName == name then
					self:open(name)
				end
			end)
		end
	end
end

function Menu:_makeContext()
	local App = self.App
	local ctx = {
		App = App,
		S = S,
		Kit = Kit,
		L = L,
		Locale = Locale,
		C = C,
		Preview = Preview,
		CHARACTER_UI = Menu.CHARACTER_UI,
		ROLE_LABEL = Menu.ROLE_LABEL,
		FACTION_LABEL = Menu.FACTION_LABEL,
		MODE_CARD = Menu.MODE_CARD,
		QUICK_CARD = Menu.QUICK_CARD,
		MODE_FORMAT = Menu.MODE_FORMAT,
		LEVEL_LABEL = Menu.LEVEL_LABEL,
		wide = true,
		scale = 1,
		size = Vector2.new(960, 540),
		contentSize = Vector2.new(900, 420),
		generation = 0,
		-- helpers
		now = nowMs,
		escape = escape,
		colorHex = colorHex,
		decimal = decimal,
		timeLeft = timeLeft,
		clockText = clockText,
		safe = safe,
		-- widgets
		label = label,
		button = button,
		setDisabled = setDisabled,
		recolor = recolor,
		panel = panel,
		scroll = scroll,
		stack = stack,
		bar = bar,
		pill = pill,
		switch = switch,
		entry = entry,
		clear = clear,
	}

	function ctx.profile()
		return App.profile
	end

	function ctx.characterUI(id)
		return Menu.CHARACTER_UI[id] or FALLBACK_UI
	end

	-- Card data for any mode choice, quick match included: { icon, color, name, goal? }.
	-- name and goal are Portuguese keys: show them with L().
	function ctx.modeCard(mode)
		if mode == S.QUICK_MATCH or not S.MODES[mode] then
			return Menu.QUICK_CARD
		end
		local card = Menu.MODE_CARD[mode] or { icon = "🎮", color = C.leaf }
		return { icon = card.icon, color = card.color, name = S.MODES[mode].name, goal = card.goal }
	end

	-- A function that says whether the screen that called it is still the one on display.
	function ctx.guard()
		local gen = ctx.generation
		return function()
			return ctx.generation == gen and self.visible and not self.destroyed
		end
	end

	function ctx.open(name)
		self:open(name)
	end

	function ctx.goHome()
		self:open("home")
	end

	function ctx.refreshHeader()
		self:_refreshHeader()
	end

	function ctx.save()
		App.saveSelection()
	end

	-- Switches the interface language ("pt" | "en" | "es"), saves it and redraws the whole menu
	-- (header, current screen) with the settings panel open again.
	function ctx.setLanguage(lang)
		self:setLanguage(lang)
	end

	-- Starts a match (App.play hides the menu); repeated taps within 2 s are ignored.
	local lastPlay = 0
	function ctx.play(opts)
		if os.clock() - lastPlay < 2 then
			return
		end
		lastPlay = os.clock()
		task.spawn(function()
			local ok, err = pcall(App.play, opts or {})
			if not ok then
				warn("[Menu] play failed: " .. tostring(err))
				ctx.toast(L("Não deu para começar a partida. Tente de novo."), "error")
			end
		end)
	end

	-- How many characters can level up now (the badge on Personagens).
	function ctx.readyCount(profile)
		if not profile then
			return 0
		end
		local n = 0
		for _, id in S.CHARACTER_IDS do
			if safe(S.canUpgrade, profile, id) then
				n += 1
			end
		end
		return n
	end

	-- Whether the skin of the day is still for sale (same rule as the server; no request).
	function ctx.dailyOnSale(profile)
		if not profile then
			return false
		end
		local offers = safe(S.shopOffers, profile, S.shopDay(nowMs()))
		for _, offer in offers or {} do
			if offer.daily and offer.left ~= 0 then
				return true
			end
		end
		return false
	end

	-- Short notice at the top of the screen. kind: "error" | "ok" | nil.
	local current
	function ctx.toast(text, kind)
		if current then
			current:Destroy()
			current = nil
		end
		local color = if kind == "error" then C.tomato elseif kind == "ok" then C.leaf else C.soil
		local f, l = pill({
			Name = "Toast",
			color = color,
			TextColor3 = C.white,
			TextSize = 20,
			Position = UDim2.new(0.5, 0, 0, (self.headerBottom or 60) + 10),
			AnchorPoint = Vector2.new(0.5, 0),
			Parent = self.toastLayer,
		})
		l.TextWrapped = true
		Kit.new("UISizeConstraint", { MaxSize = Vector2.new(640, math.huge), Parent = l })
		local padding = f:FindFirstChildOfClass("UIPadding")
		if padding then
			padding.PaddingLeft = UDim.new(0, 16)
			padding.PaddingRight = UDim.new(0, 16)
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
		end
		l.Text = escape(text)
		current = f
		task.delay(3.5, function()
			if current ~= f or not f.Parent then
				return
			end
			local info = TweenInfo.new(0.4)
			TweenService:Create(f, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(l, info, { TextTransparency = 1 }):Play()
			local stroke = f:FindFirstChildOfClass("UIStroke")
			if stroke then
				TweenService:Create(stroke, info, { Transparency = 1 }):Play()
			end
			task.wait(0.45)
			if current == f then
				f:Destroy()
				current = nil
			end
		end)
	end

	-- Modal panel over everything: a dim backdrop (tap closes unless props.dismiss == false) and a
	-- centered cream sheet of props.Size. Returns { sheet = body, holder, close = fn }.
	-- props.onClose runs once when it closes.
	function ctx.modal(props)
		props = props or {}
		local layer = Kit.new("Frame", { Name = props.Name or "Modal", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = self.overlay })
		local dim = Kit.new("TextButton", {
			Name = "Dim",
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = C.shadow,
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 1,
			Parent = layer,
		})
		local holder, body = panel({
			Name = "Sheet",
			fixed = true,
			Size = props.Size or UDim2.fromOffset(520, 420),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			padding = props.padding or 16,
			gap = props.gap or 10,
			list = props.list,
			Active = true,
			radius = 20,
		})
		holder.ZIndex = 2
		holder.Parent = layer
		local modal = { layer = layer, holder = holder, sheet = body, closed = false }
		function modal.close()
			if modal.closed then
				return
			end
			modal.closed = true
			local i = table.find(self.modals, modal)
			if i then
				table.remove(self.modals, i)
			end
			if props.onClose then
				safe(props.onClose)
			end
			layer:Destroy()
		end
		dim.Activated:Connect(function()
			if props.dismiss ~= false then
				modal.close()
			end
		end)
		table.insert(self.modals, modal)
		return modal
	end

	return ctx
end

function Menu:_closeModals()
	for _, modal in table.clone(self.modals) do
		modal.close()
	end
end

-- Shows a screen (closing any open panel).
function Menu:open(name)
	if self.destroyed then
		return
	end
	if not SCREENS[name] then
		name = "home"
	end
	self:_closeModals()
	if self.screen then
		local ok, err = pcall(self.screen.destroy)
		if not ok then
			warn("[Menu] destroy: " .. tostring(err))
		end
		self.screen = nil
	end
	self.ctx.generation += 1
	clear(self.content)
	self.screenName = name
	self:_buildNav(name)
	self:_layout()
	local ok, screen = xpcall(SCREENS[name].new, debug.traceback, self.ctx, self.content)
	if ok and screen then
		self.screen = screen
	else
		warn("[Menu] screen " .. name .. " failed: " .. tostring(screen))
		label({
			Text = L("Não deu para abrir esta tela. Volte ao Início e tente de novo."),

			TextColor3 = C.cream,
			TextSize = 22,
			stroke = 2,
			Parent = self.content,
		})
	end
end

function Menu:setLanguage(lang)
	if self.destroyed or not Locale.isLang(lang) then
		return
	end
	Locale.set(lang)
	self.App.selection.lang = lang
	self.App.saveSelection()
	self:relocalize()
end

-- Rebuilds every text after Locale.lang changed (header, current screen; an open settings panel
-- comes back open).
function Menu:relocalize()
	if self.destroyed then
		return
	end
	self:_buildHeader()
	clear(self.toastLayer)
	if self.visible then
		local reopenSettings = #self.modals > 0
		self:open(self.screenName or "home")
		if reopenSettings then
			MenuSettings.open(self.ctx)
		end
	end
end

function Menu:_refresh()
	validateSelection(self.App)
	self:_refreshHeader()
	self:_refreshNav()
	if self.screen and self.screen.refresh then
		local ok, err = pcall(self.screen.refresh)
		if not ok then
			warn("[Menu] refresh: " .. tostring(err))
		end
	end
end

function Menu:show(name)
	if self.destroyed then
		return
	end
	validateSelection(self.App)
	self.visible = true
	self.root.Visible = true
	self:_layout()
	self:_refreshHeader()
	self:open(name or "home")
	-- Started before the profile arrived: ask for it (the refresh comes with profileChanged).
	if not self.App.profile then
		task.spawn(function()
			local before = Locale.lang
			pcall(self.App.loadProfile)
			if Locale.lang ~= before then
				self:relocalize()
			end
		end)
	end
end

function Menu:hide()
	if self.destroyed then
		return
	end
	self.visible = false
	self:_closeModals()
	if self.screen then
		pcall(self.screen.destroy)
		self.screen = nil
	end
	self.ctx.generation += 1
	clear(self.content)
	self.screenName = nil
	self.root.Visible = false
end

function Menu:destroy()
	if self.destroyed then
		return
	end
	self:hide()
	self.destroyed = true
	for _, c in self.connections do
		if typeof(c) == "RBXScriptConnection" then
			c:Disconnect()
		elseif type(c) == "function" then
			c()
		end
	end
	self.connections = {}
	self.root:Destroy()
end

return Menu
