--!nocheck
-- The card of the one-minute tutorial: port of packages/client/src/tutorial-card.ts (look from
-- juice.css .tutorial-card). What to do now, how far along the lessons are, and the way out at
-- the end. The lessons themselves are in the sim (tutorial); this only shows them.
--
--   local card = TutorialCard.new(App, onDone)   -- onDone: "Bora jogar!" was pressed
--   card:show(step)                              -- "move" | "attack" | "super" | "hide" | "knockout" | "done"
--   card:destroy()
-- (Match marks the tutorial as done on the server when the step is "done".)
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local S = require(ReplicatedStorage.Shared.Sim)
local Kit = require(script.Parent.Kit)
local Locale = require(script.Parent.Parent.Locale)
local L = Locale.t

local C = Kit.COLORS
local hex = Color3.fromHex

local TutorialCard = {}
TutorialCard.__index = TutorialCard

local STEPS = { "move", "attack", "super", "hide", "knockout", "done" }

local LESSONS = {
	move = { title = "Ande pela horta", touch = "Arraste o lado esquerdo da tela.", keys = "Use W A S D." },
	attack = { title = "Acerte o boneco de treino", touch = "Toque no botão vermelho, ou arraste-o para mirar.", keys = "Mire com o mouse e clique." },
	super = { title = "Seu SUPER carregou!", touch = "Toque em SUPER (ou arraste para mirar).", keys = "" },
	hide = {
		title = "Esconda-se numa alface",
		touch = "Entre numa alface gigante: de longe ninguém te vê.",
		keys = "Entre numa alface gigante: de longe ninguém te vê.",
	},
	knockout = { title = "Agora derrube o boneco!", touch = "Ele está quase caindo. Capriche.", keys = "Ele está quase caindo. Capriche." },
	done = {
		title = "Pronto, você já sabe jogar!",
		touch = "Vença partidas para ganhar caixotes e subir seus personagens.",
		keys = "Vença partidas para ganhar caixotes e subir seus personagens.",
	},
}

-- Roblox KeyCode names -> how the key reads (settings.ts keyLabel); translated when shown.
local KEY_NAMES = {
	LeftShift = "Shift",
	RightShift = "Shift direito",
	LeftControl = "Ctrl",
	RightControl = "Ctrl direito",
	LeftAlt = "Alt",
	RightAlt = "Alt Gr",
	CapsLock = "Caps Lock",
}

local function keyLabel(name)
	return if KEY_NAMES[name] then L(KEY_NAMES[name]) else name
end

local DOT_DONE = hex("4caf50")
local DOT_NOW = hex("ffb300")
local DOT_IDLE = hex("d9cfae")
local TITLE_COLOR = hex("c75a00")

function TutorialCard.new(App, onDone)
	local self = setmetatable({}, TutorialCard)
	self.app = App
	self.onDone = onDone
	self.shown = nil
	self.connections = {}
	self.touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	self.root = Kit.new("Frame", {
		Name = "TutorialCard",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = App.screenGui,
	})
	table.insert(self.connections, App.screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:layout()
	end))
	return self
end

-- Scale like the HUD ("CSS pixels" fitted to the screen); short screens get a smaller card.
function TutorialCard:metrics()
	local abs = self.app.screenGui.AbsoluteSize
	local w, h = math.max(abs.X, 1), math.max(abs.Y, 1)
	local s = math.clamp(h / 640, 0.85, 1.4)
	if w / s < 600 then
		s = math.max(0.6, w / 600)
	end
	return s, w / s, h / s
end

function TutorialCard:layout()
	local holder = self.holder
	if not holder then
		return
	end
	local s, vw, vh = self:metrics()
	local short = vh < 520
	self.scale.Scale = s
	local done = self.shown == "done"
	if done then
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.Size = UDim2.fromOffset(math.min(440, vw * 0.8), 0)
	else
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.Position = UDim2.new(0.5, 0, 0, (if short then 46 else 58) * s)
		holder.Size = UDim2.fromOffset(if short then math.min(420, vw * 0.62) else math.min(440, vw * 0.8), 0)
	end
end

-- Shows the lesson of `step` (does nothing while it is the one already up).
function TutorialCard:show(step)
	if step == self.shown or not LESSONS[step] or not self.root then
		return
	end
	self.shown = step
	if self.holder then
		self.holder:Destroy()
		self.holder = nil
	end
	local lesson = LESSONS[step]
	local steps = S.TUTORIAL_STEPS or STEPS
	local lessons = {}
	for _, s in steps do
		if s ~= "done" then
			table.insert(lessons, s)
		end
	end
	local at = if step == "done" then #lessons + 1 else (table.find(lessons, step) or 1)
	local done = step == "done"
	local _, _, vh = self:metrics()
	local short = vh < 520

	local holder = Kit.new("Frame", {
		Name = "Card",
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 1,
		Parent = self.root,
	})
	self.scale = Kit.new("UIScale", { Parent = holder })
	Kit.new("Frame", {
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(5, 5),
		BackgroundColor3 = C.outline,
		BackgroundTransparency = 0.3,
		ZIndex = 1,
		Parent = holder,
	}, { Kit.corner(14) })
	local body = Kit.new("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = C.cream,
		-- Only the last card takes taps (the lessons let the player play through them).
		Active = done,
		ZIndex = 2,
		Parent = holder,
	}, {
		Kit.corner(14),
		Kit.stroke(3),
		Kit.new("UIPadding", {
			PaddingTop = UDim.new(0, if done then 18 elseif short then 6 else 10),
			PaddingBottom = UDim.new(0, if done then 18 elseif short then 8 else 12),
			PaddingLeft = UDim.new(0, if done then 22 elseif short then 12 else 16),
			PaddingRight = UDim.new(0, if done then 22 elseif short then 12 else 16),
		}),
		Kit.new("UIListLayout", {
			Padding = UDim.new(0, 3),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	-- Dots: lessons done (green), the current one (gold), the rest.
	local dots = Kit.new("Frame", {
		Name = "Dots",
		Size = UDim2.fromOffset(#lessons * 28, 10),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		ZIndex = 3,
		Parent = body,
	}, {
		Kit.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for i = 1, #lessons do
		Kit.new("Frame", {
			Name = "Dot",
			Size = UDim2.fromOffset(22, 6),
			BackgroundColor3 = if i < at then DOT_DONE elseif i == at then DOT_NOW else DOT_IDLE,
			LayoutOrder = i,
			ZIndex = 3,
			Parent = dots,
		}, { Kit.corner(4), Kit.stroke(2) })
	end

	local titleSize = if done then 24 elseif short then 15 else 19
	Kit.label({
		Name = "Title",
		Text = L(lesson.title),
		TextSize = titleSize,
		TextColor3 = TITLE_COLOR,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 2,
		ZIndex = 3,
		Parent = body,
	}).AutomaticSize = Enum.AutomaticSize.Y

	local hint
	if self.touch then
		hint = L(lesson.touch)
	elseif step == "super" then
		local key = self.app.selection and self.app.selection.superKey or "Q"
		hint = L("Segure {key} e clique (ou use o botão direito).", { key = keyLabel(key) })
	else
		hint = L(lesson.keys)
	end
	if hint ~= "" then
		local label = Kit.label({
			Name = "Hint",
			Text = hint,
			TextSize = if short then 12 else 14,
			Font = Kit.FONT_BODY,
			TextColor3 = C.outline,
			Size = UDim2.new(1, 0, 0, 0),
			LayoutOrder = 3,
			ZIndex = 3,
			Parent = body,
		})
		label.AutomaticSize = Enum.AutomaticSize.Y
	end

	if done then
		local spacer = Kit.new("Frame", { Name = "Spacer", Size = UDim2.fromOffset(1, 8), BackgroundTransparency = 1, LayoutOrder = 4, Parent = body })
		spacer.ZIndex = 3
		local _, buttonHolder = Kit.button({
			Name = "Finish",
			Text = L("Bora jogar!"),
			Size = UDim2.fromOffset(200, 50),
			color = C.carrot,
			TextColor3 = C.outline,
			textStroke = false,
			TextSize = 20,
			radius = 12,
			ZIndex = 3,
			Parent = body,
			onClick = function()
				if self.onDone then
					self.onDone()
				end
			end,
		})
		buttonHolder.LayoutOrder = 5
		-- Room under the button for its shadow.
		Kit.new("Frame", { Name = "Bottom", Size = UDim2.fromOffset(1, 4), BackgroundTransparency = 1, LayoutOrder = 6, Parent = body })
	end

	self.holder = holder
	self:layout()
	-- Pops in.
	self.scale.Scale = self.scale.Scale * 0.85
	local target = self:metrics()
	TweenService:Create(self.scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
end

function TutorialCard:destroy()
	for _, c in self.connections do
		c:Disconnect()
	end
	self.connections = {}
	if self.root then
		self.root:Destroy()
	end
	self.root = nil
	self.holder = nil
end

return TutorialCard
