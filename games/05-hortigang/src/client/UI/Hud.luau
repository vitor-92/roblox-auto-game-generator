--!nocheck
-- Match HUD: port of packages/client/src/hud.ts (look from style.css + juice.css).
-- Health bars and names over heads, score and clock, the objective line, the player's super,
-- respawn timer, knockout feed, emotes, private room panel, pause menu, mode intro
-- and the end screen (the ranked waiting banner is shown by Match).
--
--   local hud = Hud.new(App, opts)
--   opts = { playerId, viewerTeam, onPlayAgain?, onMenu?, roomCode?, roomBotLevel?, roomEqualLevels?,
--            onSwitchTeam?(team), onEmote?(emoteId), modeIntro?, onSuper?(),
--            pauseMenu? = { paused, onOpenChange(open) } }
--   hud.botSeats = { heroId, ... }                      -- seats bots hold (private rooms: team switch)
--   hud:update(world, heroPositions, hidden, names, camera)   -- every frame
--   hud:knockout(killer|nil, victim, mine)               -- FeedName = { name, icon, team }
--   hud:emote(heroId, emoteId) / hud:setHighlights(lines, world, names) / hud:flash(text, "good"|"bad")
--   hud:menuOpen() / hud:setMenuOpen(open) / hud:holdEndActions() / hud:releaseEndActions()
--   hud:superButton() -> GuiButton / hud:isMatchOver() / hud:destroy()
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local S = require(ReplicatedStorage.Shared.Sim)
local Kit = require(script.Parent.Kit)
local Coords = require(script.Parent.Parent.Render.Coords)
local Locale = require(script.Parent.Parent.Locale)
local L = Locale.t

local C = Kit.COLORS
local hex = Color3.fromHex

local Hud = {}
Hud.__index = Hud

-- Height of the bar above the hero's feet (model units; Coords.SCALE studs each), per kind.
local BAR_HEIGHT = 2.6
local BAR_HEIGHTS = {
	sprout = 1.6,
	scarecrow = 3.9,
	["mother-plant"] = 4.2,
	worm = 1.5,
	crow = 2,
	["slug-queen"] = 3.4,
	["toast-turret"] = 2.1,
}

local BOTS_LABEL = { easy = "bots fáceis", medium = "bots médios", hard = "bots difíceis" } -- shown through L()

-- Icons per character (characters-ui.ts).
local CHARACTER_ICON = {
	["carrot-sniper"] = "🥕",
	["broccoli-tank"] = "🥦",
	["tomato-kamikaze"] = "🍅",
	["corn-popper"] = "🌽",
	["et-abductor"] = "👽",
	["blender-bot"] = "🤖",
	["vacuum-bot"] = "🌀",
	["toaster-bot"] = "🍞",
	["et-scientist"] = "🧪",
	["et-cloner"] = "👯",
	["onion-ninja"] = "🧅",
	["garlic-healer"] = "🧄",
	["pepper-flamer"] = "🌶️",
	["baler-bot"] = "🌾",
	["sprinkler-bot"] = "💦",
	["harvester-bot"] = "🚜",
	["seeder-bot"] = "🌱",
}
Hud.CHARACTER_ICON = CHARACTER_ICON

local MODE_INTRO_SECONDS = 7
local EMOTE_SHOWN_SECONDS = 2.5
local FEED_ROWS = 4
local FEED_SECONDS = 5
local FLASH_SECONDS = 1.6
local TEAM_SWITCH_SECONDS = 20 -- protocol.ts TEAM_SWITCH_SECONDS

-- Modes the player was already introduced to in this session (the web keeps them in localStorage).
local SEEN_MODES = {}

local EMOTE_KEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
}

local TEAM_COLOR = { blue = hex("3d8bff"), red = hex("ff4d4d"), neutral = hex("e0b43c") }
local FEED_COLOR = { blue = hex("7db8ff"), red = hex("ff9086"), neutral = hex("d7ccc8") }
local TRACK = hex("3b3b3b")
local AMMO = hex("ff9d2e")
local HEAT = hex("ffb74d")
local HOT = hex("ff5722")
local GREEN_DARK = Color3.fromRGB(29, 43, 26)

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function seconds(ticks)
	return math.max(0, math.ceil(ticks / S.TICK_RATE))
end

local function thousands(n)
	if n >= 1000 then
		return string.format("%.1fk", math.floor(n / 100 + 0.5) / 10)
	end
	return tostring(math.floor(n + 0.5))
end

local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" }
local function esc(text)
	return (string.gsub(tostring(text), "[&<>\"']", ESCAPES))
end

local function font(color, text)
	return `<font color="#{color}">{text}</font>`
end

local function trim(text)
	return (string.match(text, "^%s*(.-)%s*$"))
end

-- string.upper that also handles the accented letters of pt/es ("Caça" -> "CAÇA", "Más" -> "MÁS").
local ACCENT_UPPER = {
	["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["é"] = "É", ["ê"] = "Ê", ["í"] = "Í",
	["ó"] = "Ó", ["ô"] = "Ô", ["õ"] = "Õ", ["ú"] = "Ú", ["ü"] = "Ü", ["ç"] = "Ç", ["ñ"] = "Ñ",
}
local function upper(text)
	return (string.gsub(string.upper(text), "\195[\128-\191]", function(ch)
		return ACCENT_UPPER[ch]
	end))
end

local function teamSwitchOpen(world)
	return world.tick <= TEAM_SWITCH_SECONDS * S.TICK_RATE or (world.match ~= nil and world.match.phase == "ended")
end

local function tween(inst, time, props, style, direction, repeatCount, reverses, delay)
	local t = TweenService:Create(
		inst,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out, repeatCount or 0, reverses or false, delay or 0),
		props
	)
	t:Play()
	return t
end

-- Fades a whole tree: collect once, then fadeTo(list, 0 = as built, 1 = invisible, time).
local FADE_PROPS = {
	Frame = { "BackgroundTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency" },
	UIStroke = { "Transparency" },
}
local function collectFade(root)
	local list = {}
	local function add(inst)
		local props = FADE_PROPS[inst.ClassName]
		if props then
			for _, prop in props do
				table.insert(list, { inst, prop, inst[prop] })
			end
		end
	end
	add(root)
	for _, d in root:GetDescendants() do
		add(d)
	end
	return list
end
local function fadeTo(list, alpha, time)
	for _, entry in list do
		local target = entry[3] + (1 - entry[3]) * alpha
		if time <= 0 then
			entry[1][entry[2]] = target
		else
			tween(entry[1], time, { [entry[2]] = target })
		end
	end
end

local function text(props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Kit.FONT
	l.TextColor3 = C.cream
	l.TextSize = 14
	l.TextWrapped = false
	l.Size = UDim2.new(0, 0, 0, 20)
	l.ZIndex = 3
	for k, v in props do
		if k ~= "Parent" and k ~= "stroke" then
			l[k] = v
		end
	end
	if props.stroke then
		Kit.textStroke(props.stroke).Parent = l
	end
	l.Parent = props.Parent
	return l
end

local function hlist(gap, halign)
	return Kit.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, gap or 8),
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

local function vlist(gap, halign, valign)
	return Kit.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 8),
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Center,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

local function pad(top, right, bottom, left)
	return Kit.new("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right or top),
		PaddingBottom = UDim.new(0, bottom or top),
		PaddingLeft = UDim.new(0, left or right or top),
	})
end

-- Panel with a hard shadow: returns holder (positioned) and body (content goes here).
local function box(props)
	local holder = Kit.new("Frame", {
		Name = props.Name or "Box",
		Size = props.Size or UDim2.fromOffset(300, 100),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		AutomaticSize = props.AutomaticSize or Enum.AutomaticSize.None,
		BackgroundTransparency = 1,
		ZIndex = props.ZIndex or 3,
		Visible = props.Visible ~= false,
		Parent = props.Parent,
	})
	local shadow = props.shadow or Vector2.new(5, 5)
	Kit.new("Frame", {
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(shadow.X, shadow.Y),
		BackgroundColor3 = C.outline,
		BackgroundTransparency = props.shadowTransparency or 0.3,
		ZIndex = 1,
		Parent = holder,
	}, { Kit.corner(props.radius or 14) })
	local autoY = props.AutomaticSize == Enum.AutomaticSize.Y
	local body = Kit.new("Frame", {
		Name = "Body",
		-- Auto height: the body sizes to its content and the holder (and shadow) follow it.
		Size = if autoY then UDim2.new(1, 0, 0, 0) else UDim2.fromScale(1, 1),
		AutomaticSize = props.AutomaticSize or Enum.AutomaticSize.None,
		BackgroundColor3 = props.color or C.cream,
		BackgroundTransparency = props.transparency or 0,
		Active = props.Active or false,
		ZIndex = 2,
		Parent = holder,
	}, { Kit.corner(props.radius or 14), Kit.stroke(props.strokeThickness or 3, props.strokeColor) })
	return holder, body
end

-- Badge in a hero's name line (level, bags carried, potato fuse, shield).
local function badge(parent, color, textColor, order)
	local l = text({
		Name = "Badge",
		Text = "",
		Size = UDim2.fromOffset(0, 13),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		TextColor3 = textColor or C.outline,
		TextSize = 10,
		LayoutOrder = order,
		Visible = false,
		Parent = parent,
	})
	Kit.corner(6).Parent = l
	Kit.new("UIStroke", { Thickness = 1.5, Color = C.outline, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = l })
	pad(0, 4).Parent = l
	return l
end

-- Circular progress (the web's conic-gradient) inside a square `parent`: two clipped halves
-- whose half-transparent gradients rotate. Returns set(progress 0..1).
local HALF = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.501, 1),
	NumberSequenceKeypoint.new(1, 1),
})
local function ring(parent, color, zIndex)
	local gradients = {}
	for i, right in { true, false } do
		local clip = Kit.new("Frame", {
			Name = if right then "RightHalf" else "LeftHalf",
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Size = UDim2.fromScale(0.5, 1),
			Position = UDim2.fromScale(if right then 0.5 else 0, 0),
			ZIndex = zIndex,
			Parent = parent,
		})
		local disc = Kit.new("Frame", {
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(2, 1),
			Position = UDim2.fromScale(if right then -1 else 0, 0),
			ZIndex = zIndex,
			Parent = clip,
		}, { Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		gradients[i] = Kit.new("UIGradient", { Transparency = HALF, Parent = disc })
	end
	local last = -1
	return function(progress)
		local deg = math.clamp(progress, 0, 1) * 360
		if deg == last then
			return
		end
		last = deg
		gradients[1].Rotation = math.clamp(deg, 0, 180)
		gradients[2].Rotation = math.clamp(deg, 180, 360)
	end
end

local function track(parent, width, height, color, order, fromRight)
	local t = Kit.new("Frame", {
		Name = "Track",
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = TRACK,
		ClipsDescendants = true,
		LayoutOrder = order or 0,
		ZIndex = 3,
		Parent = parent,
	}, { Kit.corner(math.floor(height / 2)), Kit.stroke(2) })
	local fill = Kit.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(if fromRight then 1 else 0, 0),
		Position = UDim2.fromScale(if fromRight then 1 else 0, 0),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = t,
	})
	return t, fill
end

-- Chunky end-screen style button (orange or cream, dark text). Returns the TextButton, holder.
local function actionButton(parent, label, primary, width, order, onClick)
	return Kit.button({
		Text = label,
		Size = UDim2.fromOffset(width or 210, 52),
		color = if primary then C.carrot else C.cream,
		TextColor3 = C.outline,
		textStroke = false,
		TextSize = 20,
		radius = 12,
		LayoutOrder = order or 0,
		ZIndex = 4,
		Parent = parent,
		onClick = onClick,
	})
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
function Hud.new(App, opts)
	opts = opts or {}
	local self = setmetatable({}, Hud)
	self.app = App
	self.options = opts
	self.playerId = opts.playerId
	self.viewerTeam = opts.viewerTeam or "blue"
	self.botSeats = {}
	self.bars = {}
	self.byId = {}
	self.emotes = {}
	self.names = {}
	self.highlightRows = {}
	self.feedRows = {}
	self.feedCount = 0
	self.connections = {}
	self.frame = 0
	self.flashUntil = 0
	self.endShown = false
	self.actionsHeld = false
	self.introChecked = false
	self.destroyed = false
	self.scale = 1
	self.touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	self.lastEmoteAt = -math.huge

	local root = Kit.new("Frame", {
		Name = "Hud",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = App.screenGui,
	})
	self.root = root
	-- Bars over heads: real pixels (each bar has its own UIScale).
	self.overhead = Kit.new("Frame", { Name = "Overhead", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = root })
	-- The SUPER button: real pixels too, so it lines up with the touch attack button.
	self.superLayer = Kit.new("Frame", { Name = "SuperLayer", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2, Parent = root })
	-- Everything else: "CSS pixels" scaled to the screen.
	local layer = Kit.new("Frame", { Name = "Layer", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = root })
	self.layer = layer
	self.uiScale = Kit.new("UIScale", { Parent = layer })

	self:buildScore()
	self:buildObjective()
	self:buildBanner()
	self:buildSuper()
	self:buildRespawn()
	self:buildFeed()
	self:buildFlash()
	self:buildEndScreen()
	if opts.pauseMenu then
		self:buildPauseMenu(opts.pauseMenu.paused)
	end
	if opts.onEmote then
		self:buildEmotes()
	end
	if opts.roomCode then
		self:buildRoomPanel(opts.roomCode)
	end

	table.insert(self.connections, App.screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:layout()
	end))
	table.insert(self.connections, UserInputService.InputBegan:Connect(function(input, processed)
		self:onKey(input, processed)
	end))
	self:layout()
	return self
end

function Hud:buildScore()
	local score = Kit.new("Frame", {
		Name = "Score",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.shadow,
		BackgroundTransparency = 0.5,
		ZIndex = 2,
		Parent = self.layer,
	}, { Kit.corner(8), pad(0, 14), hlist(12) })
	self.scoreBlue = text({ Name = "Blue", Text = "0", TextSize = 22, TextColor3 = hex("6ea8ff"), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1, Parent = score })
	self.scoreClock = text({ Name = "Clock", Text = "", TextSize = 20, TextColor3 = C.cream, Size = UDim2.new(0, 56, 1, 0), LayoutOrder = 2, Parent = score })
	self.scoreRed = text({ Name = "Red", Text = "0", TextSize = 22, TextColor3 = hex("ff7b7b"), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 3, Parent = score })
	self.score = score
end

function Hud:buildObjective()
	local frame = Kit.new("Frame", {
		Name = "Objective",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 54),
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.shadow,
		BackgroundTransparency = 0.55,
		Visible = false,
		ZIndex = 2,
		Parent = self.layer,
	}, { Kit.corner(8), pad(0, 12), hlist(10) })
	self.objIconL = text({ Name = "IconL", Text = "", TextSize = 14, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1, Parent = frame })
	self.objTrackL, self.objFillL = track(frame, 90, 10, TEAM_COLOR.blue, 2, false)
	self.objText = text({ Name = "Text", Text = "", RichText = true, TextSize = 14, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 3, Parent = frame })
	self.objTrackR, self.objFillR = track(frame, 90, 10, TEAM_COLOR.red, 4, true)
	self.objIconR = text({ Name = "IconR", Text = "", TextSize = 14, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 5, Parent = frame })
	self.objective = frame
	self.objState = {}
end

function Hud:buildBanner()
	local banner = text({
		Name = "Banner",
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 90),
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		BackgroundColor3 = C.gold,
		TextColor3 = C.outline,
		TextSize = 18,
		Visible = false,
		ZIndex = 2,
		Parent = self.layer,
	})
	Kit.corner(10).Parent = banner
	Kit.stroke(3).Parent = banner
	pad(0, 16).Parent = banner
	self.banner = banner
end

function Hud:buildSuper()
	local button = Kit.new("TextButton", {
		Name = "SuperButton",
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 1),
		BackgroundColor3 = C.shadow,
		BackgroundTransparency = 0.55,
		ZIndex = 5,
		Parent = self.superLayer,
	}, { Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	self.setSuperRing = ring(button, C.gold, 5)
	local inner = Kit.new("Frame", {
		Name = "Inner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(66 / 84, 66 / 84),
		BackgroundColor3 = hex("2b2b2b"),
		ZIndex = 6,
		Parent = button,
	}, { Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	self.superPulse = Kit.new("UIScale", { Parent = inner })
	self.superLabel = text({
		Name = "Label",
		Text = L("SUPER"),
		TextScaled = false,
		TextSize = 13,
		TextColor3 = hex("888888"),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 7,
		Parent = inner,
	})
	self.superInner = inner
	self.superReady = false
	self.superBtn = button
	button.Activated:Connect(function(input)
		if input and input.UserInputType == Enum.UserInputType.Touch then
			return -- touch: the touch controls read this button's InputBegan
		end
		if self.options.onSuper and not self.endShown then
			self.options.onSuper()
		end
	end)
end

function Hud:buildRespawn()
	local label = text({
		Name = "Respawn",
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromOffset(0, 42),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0.4,
		BackgroundColor3 = C.shadow,
		TextColor3 = C.white,
		TextSize = 22,
		Visible = false,
		ZIndex = 3,
		Parent = self.layer,
	})
	Kit.corner(10).Parent = label
	pad(0, 18).Parent = label
	self.respawn = label
end

function Hud:buildFeed()
	self.feed = Kit.new("Frame", {
		Name = "KillFeed",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 46),
		Size = UDim2.fromOffset(340, 120),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = self.layer,
	}, { vlist(4, Enum.HorizontalAlignment.Right) })
end

function Hud:buildFlash()
	local holder = Kit.new("Frame", {
		Name = "Flash",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.new(0.92, 0, 0, 70),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 7,
		Parent = self.layer,
	})
	self.flashScale = Kit.new("UIScale", { Parent = holder })
	local function make(name, color, offset, z)
		local l = text({
			Name = name,
			Text = "",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, offset),
			TextWrapped = true,
			TextColor3 = color,
			TextSize = 56,
			ZIndex = z,
			Parent = holder,
		})
		Kit.new("UIStroke", { Thickness = 3, Color = C.outline, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = l })
		return l
	end
	self.flashShadow = make("Shadow", C.outline, 5, 1)
	self.flashText = make("Text", C.gold, 0, 2)
	self.flashHolder = holder
end

function Hud:buildEndScreen()
	local screen = Kit.new("Frame", {
		Name = "EndScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = GREEN_DARK,
		BackgroundTransparency = 0.3,
		Active = true,
		Visible = false,
		ZIndex = 9,
		Parent = self.layer,
	})
	local column = Kit.new("Frame", {
		Name = "Column",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = screen,
	}, { vlist(8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center), pad(12) })
	self.endTitle = text({ Name = "Title", Text = "", TextSize = 84, TextColor3 = C.cream, Size = UDim2.new(1, 0, 0, 92), LayoutOrder = 1, ZIndex = 3, Parent = column })
	Kit.new("UIStroke", { Thickness = 3, Color = C.outline, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = self.endTitle })
	self.endSummary = text({ Name = "Summary", Text = "", RichText = true, TextSize = 20, TextColor3 = C.cream, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 2, ZIndex = 3, Parent = column })
	self.endHighlights = Kit.new("Frame", {
		Name = "Highlights",
		Size = UDim2.fromOffset(360, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Visible = false,
		ZIndex = 3,
		Parent = column,
	})
	self.endHighlightsLayout = vlist(5)
	self.endHighlightsLayout.Parent = self.endHighlights
	local actions = Kit.new("Frame", {
		Name = "Actions",
		Size = UDim2.new(1, 0, 0, 70),
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Visible = false,
		ZIndex = 3,
		Parent = column,
	}, { hlist(12), pad(12, 0, 0, 0) })
	actionButton(actions, L("Jogar de novo"), true, 210, 1, function()
		if self.options.onPlayAgain then
			self.options.onPlayAgain()
		end
	end)
	actionButton(actions, L("Menu"), false, 150, 2, function()
		if self.options.onMenu then
			self.options.onMenu()
		end
	end)
	self.endActions = actions
	self.endNext = text({ Name = "Next", Text = L("Próxima partida em instantes…"), TextSize = 20, TextColor3 = C.cream, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 5, Visible = false, ZIndex = 3, Parent = column })
	self.endScreen = screen
end

function Hud:buildPauseMenu(paused)
	local button = Kit.new("TextButton", {
		Name = "PauseButton",
		Text = "⏸",
		TextSize = 18,
		Font = Kit.FONT,
		TextColor3 = C.outline,
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = C.cream,
		BackgroundTransparency = 0.08,
		AutoButtonColor = true,
		ZIndex = 4,
		Parent = self.layer,
	}, { Kit.corner(10), Kit.stroke(2) })
	button.Activated:Connect(function()
		self:setMenuOpen(true)
	end)
	self.pauseButton = button

	local menu = Kit.new("Frame", {
		Name = "PauseMenu",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = GREEN_DARK,
		BackgroundTransparency = 0.3,
		Active = true,
		Visible = false,
		ZIndex = 10,
		Parent = self.layer,
	})
	-- A tap outside the card closes the menu.
	local backdrop = Kit.new("TextButton", {
		Name = "Backdrop",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 1,
		Parent = menu,
	})
	backdrop.Activated:Connect(function()
		self:setMenuOpen(false)
	end)
	local holder, body = box({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		color = GREEN_DARK,
		transparency = 0.06,
		radius = 16,
		shadow = Vector2.new(7, 7),
		shadowTransparency = 0.25,
		Active = true,
		ZIndex = 2,
		Parent = menu,
	})
	pad(22, 20, 18, 20).Parent = body
	vlist(6).Parent = body
	local title = text({ Text = if paused then L("Pausado") else L("Menu"), TextSize = 34, TextColor3 = C.gold, Size = UDim2.new(1, 0, 0, 42), LayoutOrder = 1, ZIndex = 3, Parent = body })
	Kit.new("UIStroke", { Thickness = 2, Color = C.outline, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = title })
	if not paused then
		text({
			Text = L("Online a partida não pausa: seu boneco fica parado enquanto o menu está aberto. Se sair, um bot assume a sua vaga."),
			TextSize = 15,
			TextWrapped = true,
			Font = Kit.FONT_BODY,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 2,
			ZIndex = 3,
			Parent = body,
		})
	end
	local actions = Kit.new("Frame", {
		Name = "Actions",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		ZIndex = 3,
		Parent = body,
	}, { pad(12, 0, 6, 0) })
	local layout = hlist(12)
	layout.Wraps = true
	layout.Parent = actions
	actionButton(actions, L("Continuar"), true, 170, 1, function()
		self:setMenuOpen(false)
	end)
	actionButton(actions, L("Sair para o menu"), false, 200, 2, function()
		if self.options.onMenu then
			self.options.onMenu()
		end
	end)
	self.pauseCard = holder
	self.pauseMenu = menu
end

function Hud:buildEmotes()
	local button = Kit.new("TextButton", {
		Name = "EmoteButton",
		Text = "😀",
		TextSize = 20,
		Font = Kit.FONT,
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = C.cream,
		BackgroundTransparency = 0.08,
		ZIndex = 4,
		Parent = self.layer,
	}, { Kit.corner(10), Kit.stroke(2) })
	local panel, body = box({
		Name = "EmotePanel",
		Size = UDim2.fromOffset(160, 110),
		color = GREEN_DARK,
		transparency = 0.08,
		radius = 12,
		shadow = Vector2.new(4, 4),
		Visible = false,
		Active = true,
		ZIndex = 5,
		Parent = self.layer,
	})
	pad(8).Parent = body
	self.emoteGrid = Kit.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(44, 44),
		CellPadding = UDim2.fromOffset(6, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = body,
	})
	for i, id in S.EMOTE_IDS do
		local emote = S.EMOTES[id]
		local face = Kit.new("TextButton", {
			Name = id,
			Text = emote.icon,
			TextSize = 24,
			Font = Kit.FONT,
			BackgroundColor3 = C.cream,
			LayoutOrder = i,
			ZIndex = 3,
			Parent = body,
		}, { Kit.corner(10), Kit.stroke(2) })
		face.Activated:Connect(function()
			self:sendEmote(id)
			panel.Visible = false
		end)
	end
	button.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	self.emoteButton = button
	self.emotePanel = panel
end

function Hud:buildRoomPanel(code)
	local opts = self.options
	local panel = Kit.new("Frame", {
		Name = "RoomPanel",
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.shadow,
		BackgroundTransparency = 0.45,
		ZIndex = 3,
		Parent = self.layer,
	}, { Kit.corner(10), pad(0, 8, 0, 12), hlist(8) })
	local bots = if opts.roomBotLevel and BOTS_LABEL[opts.roomBotLevel] then " · " .. L(BOTS_LABEL[opts.roomBotLevel]) else ""
	local equal = if opts.roomEqualLevels then " · " .. L("níveis iguais") else ""
	text({
		Name = "Code",
		Text = L("Sala {code}", { code = font("ffb300", "<b>" .. esc(code) .. "</b>") }) .. esc(bots .. equal),
		RichText = true,
		TextSize = 14,
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 1,
		ZIndex = 4,
		Parent = panel,
	})
	if opts.onSwitchTeam then
		local other = if self.viewerTeam == "blue" then "red" else "blue"
		local switcher = Kit.new("TextButton", {
			Name = "TeamSwitch",
			Text = if other == "blue" then L("Ir pro azul") else L("Ir pro vermelho"),
			TextSize = 13,
			Font = Kit.FONT,
			TextColor3 = C.white,
			BackgroundColor3 = TEAM_COLOR[other],
			Size = UDim2.fromOffset(0, 30),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = 2,
			Visible = false,
			ZIndex = 4,
			Parent = panel,
		}, { Kit.corner(8), Kit.stroke(2), pad(0, 10) })
		Kit.textStroke(1.5).Parent = switcher
		switcher.Activated:Connect(function()
			if not switcher.Active then
				return
			end
			switcher.Active = false
			switcher.AutoButtonColor = false
			switcher.BackgroundTransparency = 0.4
			opts.onSwitchTeam(other)
		end)
		self.teamSwitch = switcher
	end
	self.roomPanel = panel
end

---------------------------------------------------------------------------
-- Layout (screen size, phones, Roblox top bar)
---------------------------------------------------------------------------
function Hud:layout()
	local abs = self.app.screenGui.AbsoluteSize
	local w, h = math.max(abs.X, 1), math.max(abs.Y, 1)
	local s = math.clamp(h / 640, 0.85, 1.4)
	if w / s < 600 then
		s = math.max(0.6, w / 600)
	end
	self.scale = s
	self.uiScale.Scale = s
	self.layer.Size = UDim2.fromOffset(w / s, h / s)
	local vw, vh = w / s, h / s
	local narrow, short = vw < 760, vh < 520

	-- Roblox's own buttons sit in the top bar on the left: the ⏸ goes right of them.
	local inset = GuiService:GetGuiInset()
	local topbarLeft = 0
	pcall(function()
		topbarLeft = GuiService.TopbarInset.Min.X
	end)
	local topH = inset.Y / s
	local left = math.max(10, topbarLeft / s + 6)
	local top = math.max(8, (topH - 40) / 2)

	if self.pauseButton then
		self.pauseButton.Position = UDim2.fromOffset(left, top)
	end
	local column2 = if self.pauseButton then left + 48 else left
	if self.emoteButton then
		local ey = if self.pauseButton then top + 48 else top
		self.emoteButton.Position = UDim2.fromOffset(left, ey)
		self.emotePanel.Position = UDim2.fromOffset(left + 48, ey - 4)
		if short then
			self.emoteGrid.CellSize = UDim2.fromOffset(40, 40)
			self.emotePanel.Size = UDim2.fromOffset(6 * 40 + 5 * 6 + 16, 40 + 16)
		else
			self.emoteGrid.CellSize = UDim2.fromOffset(44, 44)
			self.emotePanel.Size = UDim2.fromOffset(3 * 44 + 2 * 6 + 16, 2 * 44 + 6 + 16)
		end
	end
	if self.roomPanel then
		-- Phones: no room next to the score, so it goes on its own row.
		if narrow or short then
			self.roomPanel.Position = UDim2.fromOffset(column2, top + 48)
		else
			self.roomPanel.Position = UDim2.fromOffset(column2, top)
		end
	end

	self.score.Position = UDim2.new(0.5, 0, 0, math.max(6, (topH - 34) / 2))
	local trackW = if narrow then 54 else 90
	self.objTrackL.Size = UDim2.fromOffset(trackW, 10)
	self.objTrackR.Size = UDim2.fromOffset(trackW, 10)
	self.objText.TextSize = if narrow then 12 else 14
	if short then
		self.banner.TextSize = 14
		self.banner.Size = UDim2.fromOffset(0, 24)
	else
		self.banner.TextSize = 18
		self.banner.Size = UDim2.fromOffset(0, 32)
	end
	self.feed.Position = UDim2.new(1, -10, 0, math.max(42, topH + 6))
	self.flashText.TextSize = if narrow then 44 else 56
	self.flashShadow.TextSize = self.flashText.TextSize
	self.introTop = if short then 84 else 104
	if self.introCard then
		self.introCard.Position = UDim2.new(0.5, 0, 0, self.introTop)
	end

	-- End screen: smaller title on phones; highlights side by side when the screen is short.
	self.endTitle.TextSize = if short then 56 else 84
	self.endTitle.Size = UDim2.new(1, 0, 0, if short then 62 else 92)
	if short then
		self.endHighlights.Size = UDim2.fromOffset(math.min(760, vw * 0.94), 0)
		self.endHighlightsLayout.FillDirection = Enum.FillDirection.Horizontal
	else
		self.endHighlights.Size = UDim2.fromOffset(math.min(360, vw * 0.86), 0)
		self.endHighlightsLayout.FillDirection = Enum.FillDirection.Vertical
	end
	self.short = short
	self.narrow = narrow
	if self.endShown then
		self:renderHighlights()
	end
	if self.pauseCard then
		self.pauseCard.Size = UDim2.fromOffset(math.min(420, vw - 32), 0)
	end

	-- SUPER: same place as the touch controls on phones (real pixels).
	if self.touch then
		self.superBtn.Size = UDim2.fromOffset(84, 84)
		self.superBtn.Position = UDim2.new(1, -170, 1, -30)
		self.superLabel.TextSize = 13
	else
		self.superBtn.Size = UDim2.fromOffset(84 * s, 84 * s)
		self.superBtn.Position = UDim2.new(1, -20 * s, 1, -20 * s)
		self.superLabel.TextSize = math.floor(13 * s)
	end
	for _, bar in self.bars do
		bar.scale.Scale = s
	end
end

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
function Hud:onKey(input, processed)
	if self.destroyed or processed then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.Escape or key == Enum.KeyCode.ButtonStart then
		if self.pauseMenu then
			self:setMenuOpen(not self:menuOpen())
		end
		return
	end
	local index = EMOTE_KEYS[key]
	-- Not with a menu open, or once the match is over.
	if index and self.options.onEmote and not self:menuOpen() and not self.endShown then
		self:sendEmote(S.EMOTE_IDS[index])
	end
end

-- The same pace the server enforces, so a held key or a fast finger sends one, not thirty.
function Hud:sendEmote(id)
	local now = os.clock()
	if now - self.lastEmoteAt < S.EMOTE_COOLDOWN_SECONDS then
		return
	end
	self.lastEmoteAt = now
	if self.options.onEmote then
		self.options.onEmote(id)
	end
end

---------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------

-- Keeps "Jogar de novo" / "Menu" hidden on the end screen while the chest is being opened.
function Hud:holdEndActions()
	self.actionsHeld = true
	if self.endShown then
		self.endActions.Visible = false
	end
end

function Hud:releaseEndActions()
	self.actionsHeld = false
	if self.endShown and self.options.onPlayAgain then
		self.endActions.Visible = true
	end
end

function Hud:menuOpen()
	return self.pauseMenu ~= nil and self.pauseMenu.Visible
end

-- Opens or closes the exit menu (the ⏸ button, or Esc).
function Hud:setMenuOpen(open)
	open = open == true
	if not self.pauseMenu or open == self:menuOpen() then
		return
	end
	-- Nothing to pause once the match is over: the end screen has its own buttons.
	if open and self.endShown then
		return
	end
	self.pauseMenu.Visible = open
	if self.emotePanel then
		self.emotePanel.Visible = false
	end
	local pm = self.options.pauseMenu
	if pm and pm.onOpenChange then
		pm.onOpenChange(open)
	end
end

function Hud:superButton()
	return self.superBtn
end

-- The match is over: the integration hides the touch attack button too.
function Hud:isMatchOver()
	return self.endShown
end

-- Adds a line to the knockout feed: who (nil: nobody, as with a pumpkin from the sky) took
-- whom down. `mine` marks the lines the player is in.
function Hud:knockout(killer, victim, mine)
	if self.destroyed then
		return
	end
	self.feedCount += 1
	local row = Kit.new("Frame", {
		Name = "Row",
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = if mine then Color3.fromRGB(60, 44, 8) else Color3.fromRGB(26, 26, 26),
		BackgroundTransparency = if mine then 0.15 else 0.28,
		LayoutOrder = -self.feedCount,
		ZIndex = 5,
		Parent = self.feed,
	}, { Kit.corner(8), Kit.stroke(2, if mine then C.gold else C.outline), pad(0, 8), hlist(6) })
	local size = if self.narrow or self.short then 11 else 12
	local maxWidth = if self.narrow or self.short then 84 else 110
	local function part(who, order)
		local label = trim(`{who.icon or ""} {who.name or ""}`)
		local width = TextService:GetTextSize(label, size, Kit.FONT, Vector2.new(1000, 40)).X + 2
		text({
			Text = label,
			TextSize = size,
			TextColor3 = FEED_COLOR[who.team] or FEED_COLOR.neutral,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(0, math.min(width, maxWidth), 1, 0),
			LayoutOrder = order,
			ZIndex = 6,
			Parent = row,
		})
	end
	if killer then
		part(killer, 1)
	end
	text({ Text = "💥", TextSize = size, Size = UDim2.new(0, size + 6, 1, 0), LayoutOrder = 2, ZIndex = 6, Parent = row })
	part(victim, 3)
	table.insert(self.feedRows, row)
	while #self.feedRows > FEED_ROWS do
		table.remove(self.feedRows, 1):Destroy()
	end
	-- Slide in from the right, fade out at the end.
	local fade = collectFade(row)
	fadeTo(fade, 1, 0)
	fadeTo(fade, 0, 0.25)
	task.delay(FEED_SECONDS - 0.6, function()
		if row.Parent then
			fadeTo(fade, 1, 0.4)
		end
	end)
	task.delay(FEED_SECONDS, function()
		local i = table.find(self.feedRows, row)
		if i then
			table.remove(self.feedRows, i)
		end
		row:Destroy()
	end)
end

-- Shows an emote over a hero for a moment.
function Hud:emote(heroId, emoteId)
	local emote = S.EMOTES[emoteId]
	if not emote then
		return
	end
	self.emoteStamp = (self.emoteStamp or 0) + 1
	self.emotes[heroId] = { icon = emote.icon, untilT = os.clock() + EMOTE_SHOWN_SECONDS, stamp = self.emoteStamp }
end

-- Who stood out in the match, for the end screen (which may already be up).
-- lines: { { kind = "mvp"|"healing"|"damage"|"you", heroId, tally = { knockouts, damage, healing } } }
local HIGHLIGHT_LABEL = { mvp = { "🏆", "Destaque" }, healing = { "💚", "Mais cura" }, damage = { "💥", "Mais dano" }, you = { "🙂", "Você" } }
function Hud:setHighlights(lines, world, names)
	names = names or {}
	local rows = {}
	for _, line in lines or {} do
		local hero = nil
		for _, h in world.heroes do
			if h.id == line.heroId then
				hero = h
				break
			end
		end
		if hero then
			local mine = hero.id == self.playerId
			local icon = CHARACTER_ICON[hero.character] or ""
			local name = if mine then L("Você") else (names[hero.id] or L(S.CHARACTERS[hero.character].displayName))
			local tally = line.tally or {}
			local deeds = {
				Locale.plural(tally.knockouts or 0, "{n} nocaute", "{n} nocautes"),
				L("{n} de dano", { n = thousands(tally.damage or 0) }),
			}
			if (tally.healing or 0) > 0 then
				table.insert(deeds, L("{n} de cura", { n = thousands(tally.healing) }))
			end
			local highlight = HIGHLIGHT_LABEL[line.kind]
			table.insert(rows, {
				kind = line.kind,
				mine = mine,
				label = if highlight then highlight[1] .. " " .. L(highlight[2]) else "",
				name = trim(icon .. " " .. name),
				deeds = table.concat(deeds, " · "),
			})
		end
	end
	self.highlightRows = rows
	if self.endShown then
		self:renderHighlights()
	end
end

function Hud:renderHighlights()
	for _, child in self.endHighlights:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local rows = self.highlightRows
	self.endHighlights.Visible = #rows > 0
	local short = self.short
	local width = self.endHighlights.Size.X.Offset
	local rowWidth = if short then (width - 10) / 3 else width
	for i, data in rows do
		local mvp = data.kind == "mvp"
		local row = Kit.new("Frame", {
			Name = "Highlight",
			Size = UDim2.fromOffset(rowWidth, if short then 50 else 46),
			BackgroundColor3 = if mvp then Color3.fromRGB(92, 66, 8) else Color3.fromRGB(26, 26, 26),
			BackgroundTransparency = if mvp then 0.18 else 0.4,
			LayoutOrder = i,
			ZIndex = 3,
			Parent = self.endHighlights,
		}, { Kit.corner(10), Kit.stroke(3, if mvp then C.gold else C.outline), pad(if short then 4 else 6, if short then 8 else 12) })
		local nameColor = if data.mine then hex("ffd766") else C.cream
		if short then
			text({ Text = upper(data.label), TextSize = 10, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 12), ZIndex = 4, Parent = row })
			text({ Text = data.name, TextSize = 13, TextColor3 = nameColor, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 12), ZIndex = 4, Parent = row })
			text({ Text = data.deeds, TextSize = 10, Font = Kit.FONT_BODY, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, 13), Position = UDim2.fromOffset(0, 29), ZIndex = 4, Parent = row })
		else
			local labelWidth = TextService:GetTextSize(upper(data.label), 12, Kit.FONT, Vector2.new(1000, 40)).X + 4
			text({ Text = upper(data.label), TextSize = 12, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(labelWidth, 18), ZIndex = 4, Parent = row })
			text({ Text = data.name, TextSize = 15, TextColor3 = nameColor, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -(labelWidth + 10), 0, 18), Position = UDim2.fromOffset(labelWidth + 10, 0), ZIndex = 4, Parent = row })
			text({ Text = data.deeds, TextSize = 12, Font = Kit.FONT_BODY, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 19), ZIndex = 4, Parent = row })
		end
	end
end

-- Big centered message for a moment (goals, chaos, blessing).
function Hud:flash(message, tone)
	self.flashText.Text = message
	self.flashShadow.Text = message
	self.flashText.TextColor3 = if tone == "bad" then hex("ff8a80") else C.gold
	self.flashHolder.Visible = true
	self.flashUntil = os.clock() + FLASH_SECONDS
	self.flashScale.Scale = 0.3
	tween(self.flashScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
end

function Hud:destroy()
	if self.destroyed then
		return
	end
	self.destroyed = true
	for _, c in self.connections do
		c:Disconnect()
	end
	self.connections = {}
	self.root:Destroy()
	self.bars = {}
end

---------------------------------------------------------------------------
-- Per-frame update
---------------------------------------------------------------------------

-- The first time the player meets a mode: a card under the score with what to do.
function Hud:introduceMode(world)
	local match = world.match
	local mode = match and S.MODES[match.mode]
	if not mode or match.phase == "ended" or SEEN_MODES[mode.id] then
		return
	end
	SEEN_MODES[mode.id] = true
	local vw = self.layer.Size.X.Offset
	local holder, body = box({
		Name = "ModeIntro",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, self.introTop or 104),
		Size = UDim2.fromOffset(math.min(420, vw * 0.82), 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 6,
		Parent = self.layer,
	})
	pad(10, 16).Parent = body
	vlist(2).Parent = body
	text({ Text = upper(L(mode.name)), TextSize = if self.short then 14 else 18, TextColor3 = hex("c75a00"), Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 1, ZIndex = 3, Parent = body })
	text({
		Text = L(mode.description),
		TextSize = if self.short then 12 else 14,
		Font = Kit.FONT_BODY,
		TextColor3 = C.outline,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		ZIndex = 3,
		Parent = body,
	})
	local tap = Kit.new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = holder })
	self.introCard = holder
	local fade = collectFade(holder)
	fadeTo(fade, 1, 0)
	fadeTo(fade, 0, 0.35)
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		if self.introCard == holder then
			self.introCard = nil
		end
		holder:Destroy()
	end
	tap.Activated:Connect(close)
	task.delay(MODE_INTRO_SECONDS - 0.6, function()
		if not closed and holder.Parent then
			fadeTo(fade, 1, 0.5)
		end
	end)
	task.delay(MODE_INTRO_SECONDS, close)
end

function Hud:bar(world, hero, ffa)
	local bar = self.bars[hero.id]
	if bar then
		return bar
	end
	local isPlayer = hero.id == self.playerId
	-- Free-for-all: everyone but you is an enemy, whatever their color. Jungle creatures: no team.
	local team = if hero.side == S.NEUTRAL_SIDE then "neutral" elseif ffa then (if isPlayer then "blue" else "red") else hero.team
	local stats = S.CHARACTERS[hero.character]
	-- A decoy has the bar of a player: that is the trick.
	local unitKind = if stats.unit and stats.unit.summon ~= "decoy" then hero.character else nil
	local width, trackH = if isPlayer then 68 else 56, 7
	if unitKind == "sprout" then
		width, trackH = 34, 5
	elseif unitKind == "scarecrow" then
		width = 92
	elseif unitKind == "mother-plant" then
		width, trackH = 92, 10
	elseif unitKind == "toast-turret" then
		width = 54
	end
	local kit = S.KITS[hero.character]
	local ammoCount = if isPlayer and kit then kit.maxAmmo or 0 else 0
	local hasHeat = isPlayer and kit ~= nil and kit.heat ~= nil

	local trackY = 18
	local y = trackY + trackH + 2
	local ammoY, heatY
	if ammoCount > 0 then
		ammoY = y + 3.5
		y = ammoY + 5 + 1.5
	end
	if hasHeat then
		heatY = y + 3.5
		y = heatY + 4 + 1.5
	end
	local height = math.ceil(y)

	local root = Kit.new("Frame", {
		Name = "Bar" .. hero.id,
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 1,
		Parent = self.overhead,
	})
	local scale = Kit.new("UIScale", { Scale = self.scale, Parent = root })

	local nameRow = Kit.new("Frame", {
		Name = "NameRow",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(240, 15),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = root,
	}, { hlist(3) })
	local level = badge(nameRow, C.mint, C.outline, 1)
	local name = text({
		Name = "Name",
		Text = "",
		TextSize = 12,
		TextColor3 = C.white,
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		ZIndex = 3,
		Parent = nameRow,
	})
	Kit.new("UIStroke", { Thickness = 1.5, Color = C.outline, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = name })
	local carry = badge(nameRow, hex("9c7449"), C.cream, 3)
	local potato = badge(nameRow, C.gold, C.outline, 4)
	local shield = badge(nameRow, hex("cfd8dc"), C.outline, 5)

	local trackFrame = Kit.new("Frame", {
		Name = "Track",
		Position = UDim2.fromOffset(0, trackY),
		Size = UDim2.new(1, 0, 0, trackH),
		BackgroundColor3 = TRACK,
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = root,
	}, { Kit.corner(4), Kit.stroke(2) })
	local fill = Kit.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = if isPlayer then C.green else TEAM_COLOR[team],
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = trackFrame,
	})

	local ammo = {}
	if ammoCount > 0 then
		local gap = 3.5
		local cellW = (width - gap * (ammoCount - 1)) / ammoCount
		for i = 1, ammoCount do
			local cell = Kit.new("Frame", {
				Name = "Ammo" .. i,
				Position = UDim2.fromOffset((i - 1) * (cellW + gap), ammoY),
				Size = UDim2.fromOffset(cellW, 5),
				BackgroundColor3 = TRACK,
				ClipsDescendants = true,
				ZIndex = 2,
				Parent = root,
			}, { Kit.new("UIStroke", { Thickness = 1.5, Color = C.outline, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
			ammo[i] = Kit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = AMMO, BorderSizePixel = 0, ZIndex = 3, Parent = cell })
		end
	end

	local heat
	if hasHeat then
		local heatTrack = Kit.new("Frame", {
			Name = "Heat",
			Position = UDim2.fromOffset(0, heatY),
			Size = UDim2.new(1, 0, 0, 4),
			BackgroundColor3 = TRACK,
			ClipsDescendants = true,
			ZIndex = 2,
			Parent = root,
		}, { Kit.new("UIStroke", { Thickness = 1.5, Color = C.outline, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
		heat = Kit.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = HEAT, BorderSizePixel = 0, ZIndex = 3, Parent = heatTrack })
	end

	-- The player's own super charge: a small ring right of the health bar.
	local setSuper
	if isPlayer then
		local pip = Kit.new("Frame", {
			Name = "Super",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(width + 4, trackY + trackH / 2),
			Size = UDim2.fromOffset(14, 14),
			BackgroundColor3 = TRACK,
			ZIndex = 2,
			Parent = root,
		}, { Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Kit.stroke(1.5) })
		setSuper = ring(pip, C.gold, 3)
	end

	local emote = text({
		Name = "Emote",
		Text = "",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -2),
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		BackgroundColor3 = C.cream,
		TextSize = 22,
		Visible = false,
		ZIndex = 4,
		Parent = root,
	})
	Kit.corner(12).Parent = emote
	Kit.stroke(2).Parent = emote
	pad(0, 6).Parent = emote
	local emoteScale = Kit.new("UIScale", { Parent = emote })

	bar = {}
	bar.root = root
	bar.scale = scale
	bar.fill = fill
	bar.ammo = ammo
	bar.heat = heat
	bar.setSuper = setSuper
	bar.name = name
	bar.level = level
	bar.carry = carry
	bar.potato = potato
	bar.shield = shield
	bar.emote = emote
	bar.emoteScale = emoteScale
	bar.shown = false
	bar.values = {}
	self.bars[hero.id] = bar
	return bar
end

-- Sets a text/visibility only when it changed.
local function setBadge(label, value)
	local visible = value ~= nil
	if label.Visible ~= visible then
		label.Visible = visible
	end
	if visible and label.Text ~= value then
		label.Text = value
	end
end

function Hud:update(world, heroPositions, hidden, names, camera)
	if self.destroyed or not world then
		return
	end
	heroPositions = heroPositions or {}
	hidden = hidden or {}
	names = names or {}
	camera = camera or workspace.CurrentCamera
	self.names = names
	self.frame += 1
	local frame = self.frame
	local now = os.clock()

	if not self.introChecked then
		self.introChecked = true
		if self.options.modeIntro then
			self:introduceMode(world)
		end
	end

	local byId = self.byId
	table.clear(byId)
	for _, hero in world.heroes do
		byId[hero.id] = hero
	end
	local viewer = byId[self.playerId]
	local match = world.match
	local ffa = match ~= nil and S.MODES[match.mode].freeForAll == true

	if self.teamSwitch then
		local other = if self.viewerTeam == "blue" then "red" else "blue"
		-- A seat a bot plays and nobody holds (the server lists them): the player may switch to it.
		local freeSeat = false
		for _, h in world.heroes do
			if h.team == other and not S.CHARACTERS[h.character].unit and table.find(self.botSeats, h.id) then
				freeSeat = true
				break
			end
		end
		local show = freeSeat and teamSwitchOpen(world)
		if self.teamSwitch.Visible ~= show then
			self.teamSwitch.Visible = show
		end
	end

	local objective = world.objective
	local potato = if objective and objective.kind == "potato" then objective else nil
	for _, hero in world.heroes do
		local bar = self:bar(world, hero, ffa)
		bar.seen = frame
		local pos = heroPositions[hero.id]
		local show = hero.alive and hero.form == "normal" and pos ~= nil and not hidden[hero.id]
		local sx, sy = 0, 0
		if show then
			local h = (BAR_HEIGHTS[hero.character] or BAR_HEIGHT) * Coords.SCALE
			local v = camera:WorldToViewportPoint(Vector3.new(pos.X, pos.Y + h, pos.Z))
			if v.Z <= 0 then
				show = false
			else
				sx, sy = v.X, v.Y
			end
		end
		if bar.shown ~= show then
			bar.shown = show
			bar.root.Visible = show
		end
		if show then
			bar.root.Position = UDim2.fromOffset(sx, sy)
			local values = bar.values
			local hp = math.clamp(hero.hp / math.max(hero.maxHp, 1), 0, 1)
			if values.hp ~= hp then
				values.hp = hp
				bar.fill.Size = UDim2.fromScale(hp, 1)
			end

			-- Emote bubble.
			local face = self.emotes[hero.id]
			local showing = face ~= nil and now < face.untilT
			if bar.emote.Visible ~= showing then
				bar.emote.Visible = showing
			end
			if showing and values.emoteStamp ~= face.stamp then
				values.emoteStamp = face.stamp
				bar.emote.Text = face.icon
				bar.emoteScale.Scale = 0.3
				tween(bar.emoteScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
			end

			-- Name: structures and the Slug Queen show what they are; minions stay nameless.
			-- A decoy shows its owner's name and level to the enemy; its own team reads "Clone".
			local unit = S.CHARACTERS[hero.character].unit
			local named = unit and (unit.static or hero.character == "slug-queen")
			local copied = if unit and unit.summon == "decoy" then byId[hero.ownerId] else nil
			local label
			if copied then
				label = if viewer and viewer.side == hero.side then L(S.CHARACTERS[hero.character].displayName) else (names[copied.id] or "")
			elseif unit then
				label = if named then L(S.CHARACTERS[hero.character].displayName) else ""
			elseif hero.id == self.playerId then
				label = L("Você")
			else
				label = names[hero.id] or ""
			end
			if values.label ~= label then
				values.label = label
				bar.name.Text = label
			end
			local leveled = if copied and not (viewer and viewer.side == hero.side) then copied else hero
			local levelText = if (not unit or copied) and (leveled.level or 1) > 1 then tostring(math.floor(leveled.level)) else nil
			setBadge(bar.level, levelText)
			setBadge(bar.carry, if (hero.carrying or 0) > 0 then tostring(hero.carrying) else nil)
			setBadge(bar.potato, if potato and potato.holderId == hero.id then `🥔 {seconds(potato.fuseTicks)}` else nil)
			setBadge(bar.shield, if S.harvestShielded and S.harvestShielded(world, hero) then "🛡️" else nil)

			if bar.heat then
				local jammed = (hero.jamTicks or 0) > 0
				local heatValue = if jammed then 1 else math.clamp(hero.heat or 0, 0, 1)
				if values.heat ~= heatValue then
					values.heat = heatValue
					bar.heat.Size = UDim2.fromScale(heatValue, 1)
				end
				-- Jammed: blinks (the web draws stripes).
				local color = if jammed then (if math.floor(now * 8) % 2 == 0 then HOT else C.outline) elseif heatValue > 0.7 then HOT else HEAT
				if bar.heat.BackgroundColor3 ~= color then
					bar.heat.BackgroundColor3 = color
				end
			end
			for i, cell in bar.ammo do
				local f = math.clamp((hero.ammo or 0) - (i - 1), 0, 1)
				if values[i] ~= f then
					values[i] = f
					cell.Size = UDim2.fromScale(f, 1)
				end
			end
			if bar.setSuper then
				bar.setSuper(hero.superCharge or 0)
			end
		end
	end
	-- Bars of heroes that left the world (e.g. a bot replaced by a player online).
	for id, bar in self.bars do
		if bar.seen ~= frame then
			bar.root:Destroy()
			self.bars[id] = nil
		end
	end
	for id, face in self.emotes do
		if now >= face.untilT then
			self.emotes[id] = nil
		end
	end

	self:updateMatch(world)
	self:updateObjective(world, viewer)
	if self.flashUntil > 0 and now > self.flashUntil then
		self.flashUntil = 0
		self.flashHolder.Visible = false
	end

	-- The player's super and respawn timer.
	local superVisible = not self.endShown and viewer ~= nil
	if self.superBtn.Visible ~= superVisible then
		self.superBtn.Visible = superVisible
	end
	if not viewer then
		if self.respawn.Visible then
			self.respawn.Visible = false
		end
		return
	end
	local charge = viewer.superCharge or 0
	self.setSuperRing(charge)
	local ready = charge >= 1
	if ready ~= self.superReady then
		self.superReady = ready
		self.superInner.BackgroundColor3 = if ready then AMMO else hex("2b2b2b")
		self.superLabel.TextColor3 = if ready then C.white else hex("888888")
		if self.pulseTween then
			self.pulseTween:Cancel()
			self.pulseTween = nil
		end
		self.superPulse.Scale = 1
		if ready then
			self.pulseTween = tween(self.superPulse, 0.6, { Scale = 1.1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		end
	end
	local dead = not viewer.alive and not (match and match.phase == "ended")
	if self.respawn.Visible ~= dead then
		self.respawn.Visible = dead
	end
	if dead then
		local message = if viewer.respawnTicks > S.NEVER_RESPAWN_SECONDS * S.TICK_RATE * 0.5
			then L("Virou salada! Assistindo até o fim…")
			else L("Virou purê! Voltando em {n}…", { n = seconds(viewer.respawnTicks) })
		if self.respawn.Text ~= message then
			self.respawn.Text = message
		end
	end
end

-- Score per team as shown: explosions for Batata Quente (fewer is better), base damage in thousands for Colheita.
function Hud:scoreText(world)
	local match = world.match
	local objective = world.objective
	if objective and objective.kind == "potato" then
		return `💥{objective.explosions.blue}`, `💥{objective.explosions.red}`
	end
	if objective and objective.kind == "harvest" then
		return thousands(match.score.blue), thousands(match.score.red)
	end
	return tostring(match.score.blue), tostring(match.score.red)
end

local function setText(label, value)
	if label.Text ~= value then
		label.Text = value
	end
end

local function setVisible(inst, visible)
	if inst.Visible ~= visible then
		inst.Visible = visible
	end
end

function Hud:updateMatch(world)
	local match = world.match
	if not match then
		local kills = { blue = 0, red = 0 }
		for _, hero in world.heroes do
			if hero.side ~= S.NEUTRAL_SIDE and kills[hero.team] then
				kills[hero.team] += hero.kills or 0
			end
		end
		setText(self.scoreBlue, tostring(kills.blue))
		setText(self.scoreClock, "×")
		setText(self.scoreRed, tostring(kills.red))
		setVisible(self.scoreBlue, true)
		setVisible(self.scoreRed, true)
		return
	end
	local mode = S.MODES[match.mode]
	local left = seconds(match.ticksLeft)
	setText(self.scoreClock, if match.phase == "ended" then L("FIM") else string.format("%d:%02d", left // 60, left % 60))
	local clockColor = if match.phase == "overtime" then C.gold else C.cream
	if self.scoreClock.TextColor3 ~= clockColor then
		self.scoreClock.TextColor3 = clockColor
	end
	local blue, red = self:scoreText(world)
	setVisible(self.scoreBlue, not mode.freeForAll)
	setVisible(self.scoreRed, not mode.freeForAll)
	setText(self.scoreBlue, blue)
	setText(self.scoreRed, red)
	local overtimeText = L(mode.overtimeText or "")
	setVisible(self.banner, match.phase == "overtime" and overtimeText ~= "")
	setText(self.banner, overtimeText)

	if match.phase == "ended" and not self.endShown then
		self:showEnd(world, mode)
	end
end

function Hud:showEnd(world, mode)
	local match = world.match
	self.endShown = true
	local won = if mode.freeForAll then match.winnerHeroId == self.playerId else match.winner == self.viewerTeam
	local draw = match.winner == "draw"
	self.endTitle.Text = if draw then L("EMPATE!") elseif won then L("VITÓRIA!") else L("DERROTA…")
	self.endTitle.TextColor3 = if draw then C.cream elseif won then C.gold else hex("ff7b7b")
	local blue, red = self:scoreText(world)
	local winnerName = if match.winnerHeroId then (self.names[match.winnerHeroId] or "") else ""
	local summary
	if mode.freeForAll then
		summary = if won
			then L("Último vegetal de pé!")
			elseif winnerName ~= "" then L("Quem venceu: {name}", { name = `<b>{esc(winnerName)}</b>` })
			else L("Ninguém sobrou.")
	else
		summary = `{font("6ea8ff", "<b>" .. blue .. "</b>")} × {font("ff7b7b", "<b>" .. red .. "</b>")}`
	end
	self.endSummary.Text = `{esc(L(mode.name))} · {summary}`
	self:renderHighlights()
	local again = self.options.onPlayAgain ~= nil
	self.endActions.Visible = again and not self.actionsHeld
	self.endNext.Visible = not again
	self.endScreen.Visible = true
	-- No more shooting: the super goes away (the integration hides the touch buttons: isMatchOver()).
	self.superBtn.Visible = false
	self.feed.Visible = false
	if self.introCard then
		self.introCard:Destroy()
		self.introCard = nil
	end
	-- The end screen takes over: no exit menu on top of it.
	self:setMenuOpen(false)
	if self.pauseButton then
		self.pauseButton.Visible = false
	end
	if self.emoteButton then
		self.emoteButton.Visible = false
		self.emotePanel.Visible = false
	end
end

-- One line under the score explaining the objective and its state.
function Hud:updateObjective(world, player)
	local objective = world.objective
	local match = world.match
	if not objective or not match or match.phase == "ended" then
		setVisible(self.objective, false)
		return
	end
	local mode = S.MODES[match.mode]
	local mine = self.viewerTeam
	local good, bad = "9be89b", "ff8a80"
	local textValue, trackL, trackR, iconL, iconR = "", nil, nil, nil, nil
	local kind = objective.kind
	if kind == "hill" then
		local function pct(team)
			return math.min(1, objective.progress[team] / (mode.targetScore * S.TICK_RATE))
		end
		if objective.contested then
			textValue = font("ffb300", `<b>{L("Zona disputada!")}</b>`)
		elseif objective.holder == mine then
			textValue = font(good, `<b>{L("Zona é sua!")}</b>`)
		elseif objective.holder then
			textValue = font(bad, `<b>{L("Inimigos na zona!")}</b>`)
		else
			textValue = L("Zona livre: entre nela")
		end
		trackL, trackR = pct("blue"), pct("red")
	elseif kind == "compost" then
		local carrying = if player then player.carrying or 0 else 0
		textValue = if carrying > 0
			then font(good, `<b>{Locale.plural(carrying, "Você leva {n} saco: leve ao seu compostor!", "Você leva {n} sacos: leve ao seu compostor!")}</b>`)
			else L("Pegue o adubo no meio · {n} entregas vencem", { n = mode.targetScore })
	elseif kind == "melon" then
		textValue = if objective.kickoffTicks > 0
			then `<b>{L("Saída de bola…")}</b>`
			else L("Empurre a melancia pro gol de cima · {n} gols vencem", { n = mode.targetScore })
	elseif kind == "potato" then
		local holder = nil
		if objective.holderId then
			for _, h in world.heroes do
				if h.id == objective.holderId then
					holder = h
					break
				end
			end
		end
		local fuse = `<mark color="#ffb300">{font("1a1a1a", `<b> 🥔 {seconds(objective.fuseTicks)} s </b>`)}</mark>`
		if not holder then
			textValue = L("Nova batata chegando…")
		elseif holder.id == self.playerId then
			textValue = `{font(bad, `<b>{L("A batata está com você! Acerte um inimigo")}</b>`)} {fuse}`
		elseif player and holder.side == player.side then
			textValue = `{font(bad, `<b>{L("Batata com seu time")}</b>`)} {fuse}`
		else
			textValue = `{font(good, `<b>{L("Batata com o inimigo: fuja!")}</b>`)} {fuse}`
		end
	elseif kind == "salad" then
		local plow = objective.plow
		local plowing = plow and plow.radius < plow.startRadius - 0.1
		textValue = `<b>{L("{n} de pé", { n = objective.alive })}</b> · {if plowing then L("o trator está arando: fique no círculo!") else L("o trator já vem…")}`
	elseif kind == "harvest" then
		local function base(team)
			for _, h in world.heroes do
				if h.character == "mother-plant" and h.team == team then
					return h
				end
			end
			return nil
		end
		local function pct(team)
			local b = base(team)
			return if b then b.hp / math.max(b.maxHp, 1) else 0
		end
		local function shields(team)
			local b = base(team)
			return if b and S.harvestShielded(world, b) then "🛡️" else "⚔️"
		end
		local blessing = ""
		if objective.blessing then
			local color = if objective.blessing.team == "blue" then "6ea8ff" else "ff7b7b"
			blessing = ` · {font(color, `<b>👑 {seconds(objective.blessing.ticksLeft)}s</b>`)}`
		end
		textValue = L("Horta Mãe · onda {n}", { n = objective.wave }) .. blessing
		trackL, trackR = pct("blue"), pct("red")
		iconL, iconR = shields("blue"), shields("red")
	end
	setText(self.objText, textValue)
	setVisible(self.objTrackL, trackL ~= nil)
	setVisible(self.objTrackR, trackR ~= nil)
	local state = self.objState
	if trackL and state.l ~= trackL then
		state.l = trackL
		self.objFillL.Size = UDim2.fromScale(math.clamp(trackL, 0, 1), 1)
	end
	if trackR and state.r ~= trackR then
		state.r = trackR
		self.objFillR.Size = UDim2.fromScale(math.clamp(trackR, 0, 1), 1)
	end
	setVisible(self.objIconL, iconL ~= nil)
	setVisible(self.objIconR, iconR ~= nil)
	if iconL then
		setText(self.objIconL, iconL)
		setText(self.objIconR, iconR)
	end
	setVisible(self.objective, true)
end

return Hud
