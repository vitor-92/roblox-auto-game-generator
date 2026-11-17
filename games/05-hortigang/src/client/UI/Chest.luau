--!nocheck
-- The chest screen at the end of a match: port of packages/client/src/chest.ts (look from
-- style.css "Chest screen"). The Caixote da Feira (or a rarer one) in the middle, one tap to open
-- it (it shakes, the lid flies, light bursts), then what was inside pops out one by one, and
-- "Continuar" goes on. It lives outside the Hud, so a new online match does not close it.
--
--   local chest = Chest.new(App)
--   chest:show(reward, profile, onDone)   -- reward: sim MatchReward { chest, character, won, ... }
--   chest:isOpen() -> bool
--   chest:close()                         -- removes it without running onDone
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local S = require(ReplicatedStorage.Shared.Sim)
local Kit = require(script.Parent.Kit)
local Locale = require(script.Parent.Parent.Locale)
local L = Locale.t

local C = Kit.COLORS
local hex = Color3.fromHex

local Chest = {}
Chest.__index = Chest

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

-- Per rarity: metal trim of the crate, light of the rays, color of the title.
local TRIM = { common = hex("6d4320"), rare = hex("2f6fd6"), golden = hex("e0a000") }
local GLOW = { common = Color3.fromRGB(255, 214, 120), rare = Color3.fromRGB(110, 170, 255), golden = Color3.fromRGB(255, 200, 40) }
local GLOW_TRANSPARENCY = { common = 0.45, rare = 0.4, golden = 0.25 }
local TITLE = { common = C.cream, rare = hex("9cc4ff"), golden = hex("ffd54a") }
local PLANK = hex("c98d4b")
local PLANK_LINE = hex("a8713a")
local GREEN_DARK = Color3.fromRGB(29, 43, 26)

-- Spark directions (style.css .crate-sparks).
local SPARKS = { { -90, -110 }, { 90, -120 }, { -40, -160 }, { 50, -170 }, { -130, -50 }, { 130, -60 } }

local REVEAL_DELAY = 0.65

local function tween(inst, time, props, style, direction, repeatCount, reverses, delay)
	local t = TweenService:Create(
		inst,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out, repeatCount or 0, reverses or false, delay or 0),
		props
	)
	t:Play()
	return t
end

-- Fades a whole tree: collect once, then fadeTo(list, 0 = as built, 1 = invisible, time, delay).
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
local function fadeTo(list, alpha, time, delay)
	for _, entry in list do
		local target = entry[3] + (1 - entry[3]) * alpha
		if time <= 0 then
			entry[1][entry[2]] = target
		else
			tween(entry[1], time, { [entry[2]] = target }, nil, nil, 0, false, delay or 0)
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
	l.Size = UDim2.new(1, 0, 0, 20)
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

local function vlist(gap, valign)
	return Kit.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

local function frame(props, children)
	props.BackgroundTransparency = props.BackgroundTransparency or 0
	props.BorderSizePixel = 0
	return Kit.new("Frame", props, children)
end

local function rarityTitle(rarity)
	if rarity == "golden" then
		return `✨ {L("{name}!", { name = L(S.CHESTS.golden.name) })} ✨`
	elseif rarity == "rare" then
		return L("{name}!", { name = L(S.CHESTS.rare.name) })
	end
	return L(S.CHESTS.common.name)
end

function Chest.new(App)
	return setmetatable({ app = App, root = nil, onDone = nil, connections = {} }, Chest)
end

-- Whether the chest screen is up (the player is not playing meanwhile).
function Chest:isOpen()
	return self.root ~= nil
end

-- The crate, all frames: planks, metal trim, a lock and a lid. Returns parts to animate.
local function buildCrate(parent, trim)
	local crate = Kit.new("TextButton", {
		Name = "Crate",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.fromOffset(200, 170),
		ZIndex = 3,
		Parent = parent,
	})
	-- bob moves up and down; shaker rotates and grows (both centered on the crate).
	local bob = Kit.new("Frame", { Name = "Bob", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = crate })
	local shaker = Kit.new("Frame", { Name = "Shaker", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = bob })
	local scale = Kit.new("UIScale", { Parent = shaker })

	frame({
		Name = "Drop",
		Position = UDim2.new(0, 0, 1, -110),
		Size = UDim2.new(1, 0, 0, 120),
		BackgroundColor3 = C.shadow,
		BackgroundTransparency = 0.65,
		ZIndex = 1,
		Parent = shaker,
	}, { Kit.corner(10) })
	local body = frame({
		Name = "Body",
		Position = UDim2.new(0, 0, 1, -120),
		Size = UDim2.new(1, 0, 0, 120),
		BackgroundColor3 = PLANK,
		ZIndex = 2,
		Parent = shaker,
	}, { Kit.corner(10), Kit.stroke(4) })
	for _, y in { 34, 71, 108 } do
		frame({ Name = "Plank", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = PLANK_LINE, ZIndex = 3, Parent = body })
	end
	frame({ Name = "TrimL", Size = UDim2.new(0, 14, 1, 0), BackgroundColor3 = trim, ZIndex = 4, Parent = body }, { Kit.corner(8) })
	frame({ Name = "TrimR", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 14, 1, 0), BackgroundColor3 = trim, ZIndex = 4, Parent = body }, { Kit.corner(8) })
	frame({ Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = C.shadow, BackgroundTransparency = 0.82, ZIndex = 5, Parent = body }, { Kit.corner(8) })
	frame({
		Name = "Lock",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 38),
		Size = UDim2.fromOffset(30, 34),
		BackgroundColor3 = trim,
		ZIndex = 6,
		Parent = body,
	}, { Kit.corner(6), Kit.stroke(3) })

	local lid = frame({
		Name = "Lid",
		Position = UDim2.new(0, -8, 1, -158),
		Size = UDim2.new(1, 16, 0, 46),
		BackgroundColor3 = C.white,
		ZIndex = 7,
		Parent = shaker,
	}, {
		Kit.corner(12),
		Kit.stroke(4),
		Kit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(hex("d9a05c"), hex("b57b3e")) }),
	})
	frame({ Name = "TrimL", Size = UDim2.new(0, 18, 1, 0), BackgroundColor3 = trim, ZIndex = 8, Parent = lid }, { Kit.corner(10) })
	frame({ Name = "TrimR", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 18, 1, 0), BackgroundColor3 = trim, ZIndex = 8, Parent = lid }, { Kit.corner(10) })

	local sparks = {}
	for i = 1, #SPARKS do
		sparks[i] = frame({
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, -120),
			Size = UDim2.fromOffset(12, 12),
			BackgroundColor3 = hex("ffe28a"),
			BackgroundTransparency = 1,
			ZIndex = 9,
			Parent = shaker,
		}, { Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end
	return { button = crate, bob = bob, shaker = shaker, scale = scale, lid = lid, sparks = sparks }
end

-- Light rays behind the crate (the web's repeating-conic-gradient, fading out from the middle).
local RAY_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.175, 1),
	NumberSequenceKeypoint.new(0.4, 0),
	NumberSequenceKeypoint.new(0.6, 0),
	NumberSequenceKeypoint.new(0.825, 1),
	NumberSequenceKeypoint.new(1, 1),
})
local function buildRays(parent, color, transparency, size)
	local rays = Kit.new("Frame", {
		Name = "Rays",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 1,
		Parent = parent,
	})
	local scale = Kit.new("UIScale", { Scale = 0.3, Parent = rays })
	local bars = {}
	for i = 0, 5 do
		local bar = frame({
			Name = "Ray",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0, size * 0.09, 1, 0),
			Rotation = i * 30,
			BackgroundColor3 = color,
			BackgroundTransparency = 1,
			ZIndex = 1,
			Parent = rays,
		}, { Kit.new("UIGradient", { Rotation = 90, Transparency = RAY_FADE }) })
		bars[i + 1] = bar
	end
	return rays, scale, bars, transparency
end

-- Shows the closed chest; `onDone` runs when the player leaves it.
function Chest:show(reward, profile, onDone)
	self:close()
	self.onDone = onDone or function() end
	reward = reward or {}
	local chest = S.sanitizeChest(reward.chest)
	local played = if S.isCharacterId(reward.character) then reward.character else nil
	local rarity = chest.rarity
	local trim = TRIM[rarity] or TRIM.common

	local gui = self.app.screenGui
	local root = Kit.new("Frame", {
		Name = "ChestScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(14, 22, 12),
		BackgroundTransparency = 0.04,
		Active = true,
		ZIndex = 60,
		Parent = gui,
	})
	self.root = root
	-- A soft lighter middle (the web's radial gradient).
	for i, s in { 1.5, 1.05, 0.65 } do
		frame({
			Name = "Glow" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromScale(s, s),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			BackgroundColor3 = Color3.fromRGB(54, 80, 40),
			BackgroundTransparency = 0.55 + i * 0.1,
			ZIndex = 1,
			Parent = root,
		}, { Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end

	-- Content in "CSS pixels", scaled to the screen.
	local content = Kit.new("Frame", { Name = "Content", BackgroundTransparency = 1, ZIndex = 2, Parent = root })
	local uiScale = Kit.new("UIScale", { Parent = content })
	local function layout()
		local abs = gui.AbsoluteSize
		local w, h = math.max(abs.X, 1), math.max(abs.Y, 1)
		local s = math.clamp(h / 640, 0.8, 1.4)
		if w / s < 480 then
			s = math.max(0.55, w / 480)
		end
		uiScale.Scale = s
		content.Size = UDim2.fromOffset(w / s, h / s)
		return w / s, h / s
	end
	local vw, vh = layout()
	local short = vh < 560
	table.insert(self.connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		vw, vh = layout()
	end))

	local rays, raysScale, rayBars, rayTransparency = buildRays(content, GLOW[rarity] or GLOW.common, GLOW_TRANSPARENCY[rarity] or 0.45, math.min(vw * 1.4, 900))

	local column = Kit.new("Frame", {
		Name = "Column",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = content,
	}, { vlist(10, Enum.VerticalAlignment.Center), Kit.padding(16) })

	local heading = text({
		Name = "Heading",
		Text = if reward.won then L("Vitória! Seu caixote chegou") else L("Seu caixote chegou"),
		TextSize = 26,
		Size = UDim2.new(1, 0, 0, 32),
		LayoutOrder = 1,
		stroke = 2,
		Parent = column,
	})

	local crateHolder = Kit.new("Frame", {
		Name = "CrateHolder",
		Size = UDim2.fromOffset(216, 170),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		ZIndex = 3,
		Parent = column,
	})
	local crate = buildCrate(crateHolder, trim)
	-- Idle: bobs gently.
	local bobTween = tween(crate.bob, 0.8, { Position = UDim2.fromOffset(0, -6) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

	local hint = text({
		Name = "Hint",
		Text = L("Toque para abrir"),
		TextSize = 18,
		TextColor3 = C.gold,
		Size = UDim2.new(1, 0, 0, 26),
		LayoutOrder = 3,
		stroke = 1.5,
		Parent = column,
	})
	local hintScale = Kit.new("UIScale", { Parent = hint })
	local hintTween = tween(hintScale, 0.5, { Scale = 1.08 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

	-- What was inside (hidden until the crate opens).
	local reveal = Kit.new("Frame", {
		Name = "Reveal",
		Size = UDim2.fromOffset(math.min(420, vw - 32), 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Visible = false,
		ZIndex = 3,
		Parent = column,
	}, { vlist(if short then 6 else 10) })
	local title = text({
		Name = "Title",
		Text = rarityTitle(rarity),
		TextSize = 30,
		TextColor3 = TITLE[rarity] or C.cream,
		Size = UDim2.new(1, 0, 0, 36),
		LayoutOrder = 1,
		stroke = 2,
		Parent = reveal,
	})
	local titleScale = Kit.new("UIScale", { Parent = title })

	-- Prizes: the character played first, then the others the chest brought tokens for.
	local prizes = {}
	local order = {}
	if played and chest.tokens[played] then
		table.insert(order, played)
	end
	for _, id in S.CHARACTER_IDS do
		if id ~= played and chest.tokens[id] then
			table.insert(order, id)
		end
	end
	for _, id in order do
		table.insert(prizes, { icon = "🎟️", small = CHARACTER_ICON[id] or "", amount = chest.tokens[id], label = L("Tokens de {name}", { name = L(S.CHARACTERS[id].displayName) }) })
	end
	if chest.magicSeeds > 0 then
		table.insert(prizes, { icon = "✨", small = "", amount = chest.magicSeeds, label = L("Sementes Mágicas") })
	end
	local rowHeight = if short then 36 else 44
	local list = Kit.new("Frame", {
		Name = "Prizes",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		ZIndex = 3,
		Parent = reveal,
	}, { vlist(6) })
	local rows = {}
	for i, prize in prizes do
		local slot = Kit.new("Frame", { Name = "Prize", Size = UDim2.new(1, 0, 0, rowHeight), BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 3, Parent = list })
		local row = frame({
			Name = "Row",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = GREEN_DARK,
			BackgroundTransparency = 0.1,
			ZIndex = 3,
			Parent = slot,
		}, { Kit.corner(10), Kit.stroke(2) })
		local iconBox = Kit.new("Frame", { Name = "Icon", Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0, 44, 1, 0), BackgroundTransparency = 1, ZIndex = 4, Parent = row })
		text({ Text = prize.icon, TextSize = if short then 24 else 28, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = iconBox })
		if prize.small ~= "" then
			text({ Text = prize.small, TextSize = 16, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 4, 1, 2), Size = UDim2.fromOffset(20, 20), ZIndex = 5, Parent = iconBox })
		end
		local amount = `+{prize.amount}`
		text({ Text = amount, TextSize = 20, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(66, 0), Size = UDim2.new(0, 50, 1, 0), ZIndex = 4, Parent = row })
		text({
			Text = prize.label,
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(118, 0),
			Size = UDim2.new(1, -128, 1, 0),
			ZIndex = 4,
			Parent = row,
		})
		local fade = collectFade(row)
		fadeTo(fade, 1, 0)
		row.Position = UDim2.fromOffset(0, 14)
		rows[i] = { row = row, fade = fade }
	end

	-- How the character played stands now: ready to level up, or how far from it.
	if played then
		local name = L(S.CHARACTERS[played].displayName)
		local level = S.characterLevel(profile, played)
		local cost = S.upgradeCost(level)
		if S.canUpgrade(profile, played) then
			text({
				Name = "Ready",
				Text = "⬆ " .. L("{name} já pode subir para o <b>nível {level}</b>! Suba no menu.", { name = name, level = level + 1 }),
				RichText = true,
				TextWrapped = true,
				TextSize = 15,
				TextColor3 = C.mint,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = 3,
				Parent = reveal,
			})
		elseif not cost then
			text({ Name = "Status", Text = L("{name} · nível máximo", { name = name }), TextSize = 15, LayoutOrder = 3, Parent = reveal })
		else
			local tokens = S.characterTokens(profile, played)
			local share = math.min(1, tokens / cost.tokens)
			local status = Kit.new("Frame", { Name = "Status", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 3, ZIndex = 3, Parent = reveal }, { vlist(4) })
			text({ Text = L("{name} · nível {level}", { name = name, level = level }), TextSize = 15, LayoutOrder = 1, Parent = status })
			local barRow = Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 3, Parent = status })
			Kit.new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 8),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Parent = barRow,
			})
			local xp = frame({
				Name = "Xp",
				Size = UDim2.fromOffset(160, 10),
				BackgroundColor3 = C.shadow,
				BackgroundTransparency = 0.6,
				ClipsDescendants = true,
				LayoutOrder = 1,
				ZIndex = 3,
				Parent = barRow,
			}, { Kit.corner(6), Kit.stroke(2) })
			frame({ Name = "Fill", Size = UDim2.fromScale(share, 1), BackgroundColor3 = C.gold, ZIndex = 4, Parent = xp })
			text({ Text = "🎟️ " .. L("{have}/{need} tokens", { have = tokens, need = cost.tokens }), TextSize = 12, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, Parent = barRow })
		end
	end

	local continueButton = Kit.button({
		Name = "Continue",
		Text = L("Continuar"),
		Size = UDim2.fromOffset(200, 48),
		color = C.carrot,
		TextColor3 = C.outline,
		textStroke = false,
		TextSize = 20,
		radius = 12,
		LayoutOrder = 4,
		Parent = reveal,
		onClick = function()
			if self.root == root then
				self:finish()
			end
		end,
	})
	continueButton.Parent.LayoutOrder = 4

	local fadeIn = collectFade(root)
	-- Rows and rays keep their own fades; the screen itself fades in.
	for i = #fadeIn, 1, -1 do
		local inst = fadeIn[i][1]
		if inst:IsDescendantOf(reveal) or inst:IsDescendantOf(rays) then
			table.remove(fadeIn, i)
		end
	end
	fadeTo(fadeIn, 1, 0)
	fadeTo(fadeIn, 0, 0.25)

	local opened = false
	crate.button.Activated:Connect(function()
		if opened or self.root ~= root then
			return
		end
		opened = true
		bobTween:Cancel()
		hintTween:Cancel()
		hint.Text = ""
		-- Open: the crate shakes and pops, the lid flies, light bursts, the prizes come out.
		heading.TextTransparency = 1
		local headingStroke = heading:FindFirstChildOfClass("UIStroke")
		if headingStroke then
			headingStroke.Transparency = 1
		end
		local shaker = crate.shaker
		task.spawn(function()
			for _, step in { { -10, 1.18 }, { 10, 1.18 }, { -6, 1.16 }, { 0, 1.14 } } do
				tween(shaker, 0.1, { Rotation = step[1] }, Enum.EasingStyle.Sine)
				tween(crate.scale, 0.1, { Scale = step[2] }, Enum.EasingStyle.Sine)
				task.wait(0.1)
			end
			if self.root ~= root then
				return
			end
			tween(crate.scale, 0.16, { Scale = 1.35 })
			task.wait(0.16)
			if self.root == root then
				tween(crate.scale, 0.24, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			end
		end)
		local lidFade = collectFade(crate.lid)
		tween(crate.lid, 0.6, { Position = UDim2.new(0, -68, 1, -308), Rotation = -55 }, Enum.EasingStyle.Back)
		fadeTo(lidFade, 1, 0.6)
		for i, spark in crate.sparks do
			local d = SPARKS[i]
			spark.BackgroundTransparency = 0
			tween(spark, 0.8, {
				Position = UDim2.new(0.5, d[1], 1, -120 + d[2]),
				Size = UDim2.fromOffset(5, 5),
				BackgroundTransparency = 1,
			})
		end
		rays.Visible = true
		tween(raysScale, 0.7, { Scale = 1 })
		for _, bar in rayBars do
			tween(bar, 0.7, { BackgroundTransparency = rayTransparency })
		end
		tween(rays, 12, { Rotation = 360 }, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, false, 0.7)

		task.delay(REVEAL_DELAY, function()
			if self.root ~= root then
				return
			end
			-- Phones lying down: the prizes need the whole height, so the crate goes away.
			if short then
				crateHolder.Visible = false
			else
				tween(crateHolder, 0.3, { Size = UDim2.fromOffset(216, 110) })
				local holderScale = Kit.new("UIScale", { Parent = crate.button })
				tween(holderScale, 0.3, { Scale = 0.65 })
			end
			hint.Visible = false
			reveal.Visible = true
			titleScale.Scale = 0.2
			tween(titleScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
			for i, entry in rows do
				local delay = 0.15 + (i - 1) * 0.22
				fadeTo(entry.fade, 0, 0.35, delay)
				tween(entry.row, 0.35, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, delay)
			end
		end)
	end)
end

-- Leaves the chest screen and runs `onDone`.
function Chest:finish()
	local done = self.onDone
	self:close()
	if done then
		done()
	end
end

-- Removes the screen without running `onDone` (the session is going away).
function Chest:close()
	for _, c in self.connections do
		c:Disconnect()
	end
	self.connections = {}
	if self.root then
		self.root:Destroy()
	end
	self.root = nil
	self.onDone = nil
end

Chest.destroy = Chest.close

return Chest
