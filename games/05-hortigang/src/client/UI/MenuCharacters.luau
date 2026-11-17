--!nocheck
-- Personagens (characterScreen in menu.ts): the hero in 3D with a carousel of its skins, its stats
-- sheet at its level, level and tokens with the level-up button, the 13 cards, and
-- "✔ Jogar com …" back to Início.
local MenuCharacters = {}

-- Portuguese keys, shown with Locale.t.
local REFUSAL_TEXT = {
	["not-enough-magic-seeds"] = "Sementes Mágicas insuficientes.",
	["sold-out"] = "A skin do dia já foi comprada hoje.",
	["unknown-offer"] = "Essa oferta mudou. Tente de novo.",
	offline = "Sem conexão. Tente de novo.",
}

-- The best of the roster in each stat (at level 1): a full bar on the sheet.
local rosterMax
local function getRosterMax(S)
	if rosterMax then
		return rosterMax
	end
	local max = { hp = 1, damage = 1, speed = 1, range = 1 }
	for _, id in S.CHARACTER_IDS do
		local stats = S.CHARACTERS[id]
		max.hp = math.max(max.hp, stats.maxHp)
		max.speed = math.max(max.speed, stats.speed)
		max.range = math.max(max.range, stats.range)
		local ok, damage = pcall(S.abilityDamage, S.KITS[id].attack)
		if ok and damage then
			max.damage = math.max(max.damage, damage.total)
		end
	end
	rosterMax = max
	return max
end

function MenuCharacters.new(ctx, parent)
	local App, S, Kit, C, L = ctx.App, ctx.S, ctx.Kit, ctx.C, ctx.L
	local screen = {}
	local alive = ctx.guard()
	local wide = ctx.wide
	local max = getRosterMax(S)

	-- The look being browsed in the carousel ({ character, skin = id | false }), until the character changes.
	local viewing = nil
	-- A skin being bought here: { skin, offerId, price, daily, state = "confirm" | "busy" | "loading" }.
	local skinBuy = nil
	-- A word under the carousel after buying or failing to: { skin = id | false, text }.
	local skinNote = nil
	local upgradeError = false
	local upgrading = false

	local function character()
		return App.selection.character
	end

	local function shownSkin(id)
		if viewing and viewing.character == id then
			return viewing.skin or nil
		end
		local profile = ctx.profile()
		return profile and ctx.safe(S.wornSkin, profile, id) or nil
	end

	---------------------------------------------------------------- layout
	local stageArea, carouselArea, detailsArea, rosterArea, actionArea
	if wide then
		local columns = Kit.new("Frame", { Name = "Columns", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -70), Parent = parent })
		detailsArea = ctx.scroll({ Name = "Details", Size = UDim2.new(0.34, -8, 1, 0), Parent = columns })
		local center = Kit.new("Frame", { Name = "Center", BackgroundTransparency = 1, Size = UDim2.new(0.3, -8, 1, 0), Position = UDim2.new(0.34, 4, 0, 0), Parent = columns })
		stageArea = Kit.new("Frame", { Name = "Stage", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -196), Parent = center })
		carouselArea = Kit.new("Frame", { Name = "Carousel", BackgroundTransparency = 1, Size = UDim2.new(0.98, 0, 0, 190), Position = UDim2.new(0.01, 0, 1, -190), Parent = center })
		rosterArea = ctx.scroll({ Name = "Roster", Size = UDim2.new(0.36, -8, 1, 0), Position = UDim2.new(1, 0, 0, 0), Parent = columns })
		rosterArea.AnchorPoint = Vector2.new(1, 0)
		actionArea = Kit.new("Frame", { Name = "Actions", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 64), Position = UDim2.new(0, 0, 1, -64), Parent = parent })
	else
		local list = ctx.scroll({ Name = "Column", gap = 12, Parent = parent })
		stageArea = Kit.new("Frame", { Name = "Stage", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 300), LayoutOrder = 1, Parent = list })
		carouselArea = Kit.new("Frame", { Name = "Carousel", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 190), LayoutOrder = 2, Parent = list })
		detailsArea = ctx.stack({ Name = "Details", gap = 0, LayoutOrder = 3, Parent = list })
		rosterArea = ctx.stack({ Name = "Roster", gap = 8, align = Enum.HorizontalAlignment.Center, LayoutOrder = 4, Parent = list })
		actionArea = Kit.new("Frame", { Name = "Actions", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 64), LayoutOrder = 5, Parent = list })
	end

	---------------------------------------------------------------- stage
	local burst = Kit.new("Frame", {
		Name = "Burst",
		Size = UDim2.fromScale(0.86, 0.86),
		Position = UDim2.fromScale(0.5, 0.48),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.cream,
		BackgroundTransparency = 0.55,
		Parent = stageArea,
	}, { Kit.corner(9999), Kit.new("UIAspectRatioConstraint", { AspectRatio = 1 }) })
	local preview = ctx.Preview.new(stageArea, {})

	---------------------------------------------------------------- action
	local playButton = ctx.button({
		Name = "Play",
		TextSize = 22,
		color = C.carrot,
		Size = UDim2.new(0, math.min(460, ctx.contentSize.X - 20), 0, 56),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = actionArea,
		onClick = function()
			ctx.goHome()
		end,
	})

	---------------------------------------------------------------- roster
	local rosterTitle = ctx.label({ Text = L("PERSONAGENS"), TextSize = 18, TextColor3 = C.cream, stroke = 2, LayoutOrder = 1, Parent = rosterArea })
	local _ = rosterTitle
	local rosterWidth = if wide then ctx.contentSize.X * 0.36 - 24 else ctx.contentSize.X - 20
	local perRow = math.clamp(math.floor(rosterWidth / 96), 3, 8)
	local grid = Kit.new("Frame", { Name = "Cards", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = rosterArea }, {
		Kit.new("UIGridLayout", {
			CellSize = UDim2.new(1 / perRow, -8, 0, 96),
			CellPadding = UDim2.fromOffset(8, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		Kit.new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingRight = UDim.new(0, 6) }),
	})
	local cards = {}

	local selectCharacter -- forward

	for i, id in S.CHARACTER_IDS do
		local ui = ctx.characterUI(id)
		local face = ctx.button({
			Name = id,
			light = true,
			color = ui.color,
			Size = UDim2.fromScale(1, 1),
			LayoutOrder = i,
			Parent = grid,
			onClick = function()
				selectCharacter(id)
			end,
		})
		ctx.label({ Text = ui.icon, TextSize = 36, TextWrapped = false, Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 6), Parent = face })
		local name = ctx.label({
			Text = L(ui.short),
			TextColor3 = C.white,
			TextScaled = true,
			TextWrapped = false,
			Size = UDim2.new(1, -8, 0, 20),
			Position = UDim2.new(0, 4, 0, 56),
			stroke = 2,
			Parent = face,
		})
		Kit.new("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 9, Parent = name })
		local level, levelLabel = ctx.pill({
			Name = "Level",
			color = C.cream,
			TextColor3 = C.outline,
			TextSize = 12,
			Position = UDim2.new(1, 6, 0, -10),
			AnchorPoint = Vector2.new(1, 0),
			Parent = face,
		})
		cards[id] = { face = face, level = level, levelLabel = levelLabel }
	end

	local function drawRoster()
		local profile = ctx.profile()
		local current = character()
		for id, card in cards do
			local stroke = card.face:FindFirstChildOfClass("UIStroke")
			if id == current then
				stroke.Thickness = 5
				stroke.Color = C.gold
			else
				stroke.Thickness = 3
				stroke.Color = C.outline
			end
			if profile then
				local ready = ctx.safe(S.canUpgrade, profile, id)
				card.level.Visible = true
				card.levelLabel.Text = L("Nv {n}", { n = ctx.safe(S.characterLevel, profile, id) or 1 }) .. (if ready then " ⬆" else "")
				card.level.BackgroundColor3 = if ready then C.green else C.cream
			else
				card.level.Visible = false
			end
		end
	end

	---------------------------------------------------------------- details
	local drawDetails, drawCarousel -- forward

	local function statRow(parentFrame, order, title, value, maxValue, text)
		local row = Kit.new("Frame", { Name = title, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = order, Parent = parentFrame })
		ctx.label({ Text = title, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0, 96, 1, 0), Parent = row })
		ctx.bar({
			Size = UDim2.new(1, -196, 0, 14),
			Position = UDim2.new(0, 100, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			color = C.carrot,
			share = value / maxValue,
			Parent = row,
		})
		ctx.label({ Text = text, TextSize = 15, Font = Kit.FONT_BODY, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(0, 88, 1, 0), Position = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(1, 0), Parent = row })
	end

	local detailsHolder
	function drawDetails()
		if detailsHolder then
			detailsHolder:Destroy()
		end
		local id = character()
		local profile = ctx.profile()
		local stats = S.CHARACTERS[id]
		local ui = ctx.characterUI(id)
		local holder, body = ctx.panel({ Name = "Sheet", gap = 8, LayoutOrder = 1 })
		detailsHolder = holder

		ctx.label({ Text = `{L(ctx.FACTION_LABEL[stats.faction] or "")} · {L(ctx.ROLE_LABEL[stats.role] or "")}`, TextSize = 14, Font = Kit.FONT_BODY, TextColor3 = C.leafDark, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = body })
		ctx.label({ Text = L(stats.displayName), TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = body })
		ctx.label({ Text = L(ui.tagline), TextSize = 15, Font = Kit.FONT_BODY, TextColor3 = C.soil, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 3, Parent = body })

		-- Stats at the character's level: life and damage grow 1% per level.
		local level = profile and ctx.safe(S.characterLevel, profile, id) or 1
		local power = S.levelPower(level)
		local hp = S.round(stats.maxHp * power)
		local damage = ctx.safe(S.abilityDamage, S.KITS[id].attack) or { perHit = 0, hits = 1, total = 0 }
		local perHit = S.round(damage.perHit * power)
		local statsFrame = ctx.stack({ Name = "Stats", gap = 6, LayoutOrder = 4, Parent = body })
		statRow(statsFrame, 1, L("Vida"), hp, max.hp, Kit.number(hp))
		statRow(statsFrame, 2, L("Dano"), perHit * damage.hits, max.damage, if damage.hits > 1 then `{damage.hits} × {Kit.number(perHit)}` else Kit.number(perHit))
		statRow(statsFrame, 3, L("Velocidade"), stats.speed, max.speed, ctx.decimal(stats.speed))
		statRow(statsFrame, 4, L("Alcance"), stats.range, max.range, ctx.decimal(stats.range))

		-- Super.
		local super = Kit.new("Frame", { Name = "Super", BackgroundColor3 = C.outline, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 5, Parent = body }, { Kit.corner(12) })
		local superTag = ctx.pill({ Text = L("SUPER"), color = C.gold, TextColor3 = C.outline, TextSize = 13, Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = super })
		local _ = superTag
		ctx.label({ Text = L(ui.superName), TextSize = 18, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -90, 1, 0), Position = UDim2.fromOffset(84, 0), Parent = super })

		-- Level, what the next one costs and the level-up button.
		local progress = ctx.stack({ Name = "Progress", gap = 6, LayoutOrder = 6, Parent = body })
		if not profile then
			ctx.label({ Text = L("Jogue online para ganhar caixotes com tokens e subir seus personagens até o nível {n}.", { n = S.MAX_LEVEL or 30 }), TextSize = 14, Font = Kit.FONT_BODY, TextXAlignment = Enum.TextXAlignment.Left, Parent = progress })
		else
			local tokens = ctx.safe(S.characterTokens, profile, id) or 0
			local cost = S.upgradeCost(level)
			ctx.label({
				Text = `<b>{L("Nível {n}", { n = level })}</b>{if level > 1 then `  <font color="{ctx.colorHex(C.leafDark)}" size="14">{L("+{n}% vida e dano", { n = level - 1 })}</font>` else ""}`,
				TextSize = 22,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 1,
				Parent = progress,
			})
			if not cost then
				ctx.label({ Text = L("Nível máximo!"), TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = progress })
			else
				ctx.bar({ Size = UDim2.new(1, 0, 0, 14), color = C.green, share = tokens / cost.tokens, LayoutOrder = 2, Parent = progress })
				ctx.label({
					Text = "🎟️ " .. L("<b>{have}/{need}</b> tokens", { have = tokens, need = cost.tokens }),
					TextSize = 15,
					Font = Kit.FONT_BODY,
					TextColor3 = if tokens < cost.tokens then C.tomato else C.outline,
					TextXAlignment = Enum.TextXAlignment.Left,
					LayoutOrder = 3,
					Parent = progress,
				})
				local ready = ctx.safe(S.canUpgrade, profile, id)
				if upgradeError then
					ctx.label({ Text = L("Não deu para subir agora. Confira os tokens e tente de novo."), TextSize = 14, Font = Kit.FONT_BODY, TextColor3 = C.tomato, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 4, Parent = progress })
				end
				ctx.button({
					Name = "Upgrade",
					Text = if upgrading then L("Subindo…") elseif ready then "⬆ " .. L("Subir para o nível {n}", { n = level + 1 }) else L("Ganhe mais nos caixotes das partidas online"),
					TextSize = if ready then 20 else 15,
					color = C.leaf,
					Size = UDim2.new(1, 0, 0, 50),
					LayoutOrder = 5,
					disabled = upgrading or not ready,
					Parent = progress,
					onClick = function()
						screen.upgrade()
					end,
				})
			end
		end
		holder.Parent = detailsArea
	end

	function screen.upgrade()
		if upgrading then
			return
		end
		local id = character()
		upgrading = true
		drawDetails()
		task.spawn(function()
			local result = App.api("upgrade", { character = id })
			upgrading = false
			if not alive() then
				return
			end
			if result.error then
				-- Refused (this copy of the profile was behind the server's) or offline: show the
				-- server's numbers and say it did not work.
				upgradeError = true
				pcall(App.loadProfile)
				if not alive() then
					return
				end
			else
				upgradeError = false
				local level = result.profile and ctx.safe(S.characterLevel, result.profile, id)
				if level then
					ctx.toast("⬆ " .. L("{name} subiu para o nível {n}!", { name = L(S.CHARACTERS[id].displayName), n = level }), "ok")
				end
			end
			drawDetails()
			drawRoster()
		end)
	end

	---------------------------------------------------------------- skins carousel
	local carouselHolder
	function drawCarousel()
		if carouselHolder then
			carouselHolder:Destroy()
		end
		local id = character()
		local profile = ctx.profile()
		local list = { false }
		for _, def in S.skinsOf(id) do
			table.insert(list, def.id)
		end
		local shown = shownSkin(id) or false
		local at = table.find(list, shown) or 1
		local skinId = list[at]
		local def = skinId and S.SKINS[skinId] or nil
		local owned = not skinId or (profile ~= nil and ctx.safe(S.ownsSkin, profile, skinId) == true)
		local worn = ((profile and ctx.safe(S.wornSkin, profile, id)) or false) == skinId
		local rarity = if def then L(S.SKIN_RARITY_NAME[def.rarity] or "") else L("Original")

		local holder = ctx.stack({ Name = "Skins", gap = 6, Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None, valign = Enum.VerticalAlignment.Top })
		carouselHolder = holder

		-- ‹ name ›
		local row = Kit.new("Frame", { Name = "Row", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 62), LayoutOrder = 1, Parent = holder })
		local function step(delta)
			local nextAt = (at - 1 + delta) % #list + 1
			viewing = { character = id, skin = list[nextAt] }
			skinBuy = nil
			skinNote = nil
			drawCarousel()
			preview:set(id, shownSkin(id), ctx.characterUI(id).icon)
		end
		ctx.button({ Name = "Prev", Text = "‹", TextSize = 34, light = true, color = C.cream, Size = UDim2.new(0, 48, 1, -6), Parent = row, onClick = function()
			step(-1)
		end })
		ctx.button({ Name = "Next", Text = "›", TextSize = 34, light = true, color = C.cream, Size = UDim2.new(0, 48, 1, -6), Position = UDim2.fromScale(1, 0), AnchorPoint = Vector2.new(1, 0), Parent = row, onClick = function()
			step(1)
		end })
		local _, info = ctx.panel({ Name = "Info", fixed = true, Size = UDim2.new(1, -112, 1, 0), Position = UDim2.fromOffset(56, 0), padding = 4, gap = 0, align = Enum.HorizontalAlignment.Center, color = if owned then C.cream else Color3.fromHex("e6dcc4"), Parent = row })
		local rarityColor = if def and def.rarity == "epic" then Color3.fromHex("8e44ad") elseif def and def.rarity == "rare" then C.blue else C.leafDark
		ctx.label({ Text = `{if owned then "" else "🔒 "}{rarity}`, TextSize = 13, Font = Kit.FONT_BODY, TextColor3 = rarityColor, LayoutOrder = 1, Parent = info })
		ctx.label({ Text = if def then ctx.escape(L(def.name)) else L("Visual original"), TextSize = 17, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 2, Parent = info })
		local dots = ctx.stack({ horizontal = true, gap = 5, align = Enum.HorizontalAlignment.Center, Size = UDim2.new(1, 0, 0, 10), LayoutOrder = 3, Parent = info })
		for i = 1, #list do
			Kit.new("Frame", { Size = UDim2.fromOffset(8, 8), BackgroundColor3 = if i == at then C.carrot else C.gray, LayoutOrder = i, Parent = dots }, { Kit.corner(99) })
		end

		-- What can be done with this look.
		local actions = Kit.new("Frame", { Name = "Actions", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = holder })
		local buttonSize = UDim2.new(1, 0, 0, 44)
		local seeds = profile and profile.magicSeeds or 0
		if skinBuy and skinId and skinBuy.skin == skinId then
			if skinBuy.state == "busy" or skinBuy.state == "loading" then
				ctx.button({ Text = if skinBuy.state == "busy" then L("Comprando…") else L("Abrindo a compra…"), TextSize = 17, color = C.leaf, Size = buttonSize, disabled = true, Parent = actions })
			else
				local price, daily = skinBuy.price, skinBuy.daily
				local box = ctx.stack({ gap = 4, Parent = actions })
				local short = seeds < price
				ctx.label({
					Text = if short
						then L("Faltam <b>✨ {missing}</b> (você tem ✨ {have}).", { missing = price - seeds, have = seeds })
						else L("Comprar <b>{name}</b> por <b>✨ {price}</b>?", { name = ctx.escape(L(def.name)), price = price }) .. (if daily then " <i>" .. L("Skin do dia!") .. "</i>" else ""),
					TextSize = 14,
					Font = Kit.FONT_BODY,
					TextColor3 = C.cream,
					stroke = 1,
					LayoutOrder = 1,
					Parent = box,
				})
				local pair = Kit.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 42), LayoutOrder = 2, Parent = box })
				ctx.button({
					Text = if short then L("Ver pacotes") else L("Comprar"),
					TextSize = 17,
					color = C.leaf,
					Size = UDim2.new(0.5, -4, 1, -4),
					Parent = pair,
					onClick = function()
						if short then
							skinBuy = nil
							ctx.open("shop")
						else
							screen.confirmBuy()
						end
					end,
				})
				ctx.button({
					Text = if short then L("Voltar") else L("Cancelar"),
					TextSize = 17,
					light = true,
					color = C.cream,
					Size = UDim2.new(0.5, -4, 1, -4),
					Position = UDim2.fromScale(1, 0),
					AnchorPoint = Vector2.new(1, 0),
					Parent = pair,
					onClick = function()
						skinBuy = nil
						drawCarousel()
					end,
				})
			end
		elseif owned and worn then
			ctx.button({ Text = "✔ " .. L("Equipada"), TextSize = 18, color = C.leaf, Size = buttonSize, disabled = true, Parent = actions })
		elseif owned then
			ctx.button({ Text = L("Equipar"), TextSize = 20, color = C.leaf, Size = buttonSize, Parent = actions, onClick = function()
				screen.equip(id, skinId)
			end })
		elseif not profile then
			ctx.button({ Text = L("Carregando seu perfil…"), TextSize = 16, color = C.leaf, Size = buttonSize, disabled = true, Parent = actions })
		else
			local price = S.SKIN_PRICES and S.SKIN_PRICES[def.rarity] or 0
			ctx.button({ Text = `🛒 {L("Comprar")} · ✨ {price}`, TextSize = 18, color = C.carrot, Size = buttonSize, Parent = actions, onClick = function()
				screen.startBuy(skinId)
			end })
		end

		if skinNote and skinNote.skin == skinId then
			ctx.label({ Text = skinNote.text, TextSize = 14, Font = Kit.FONT_BODY, TextColor3 = C.cream, stroke = 1, LayoutOrder = 3, Parent = holder })
		elseif not owned and def and not skinBuy then
			local how = if def.rarity == "common"
				then L("Ou desbloqueie no nível {n} deste personagem.", { n = S.COMMON_SKIN_LEVEL })
				elseif def.rarity == "epic" then L("Skin épica: só na Loja.")
				else L("Skin rara: só na Loja.")

			ctx.label({ Text = how, TextSize = 14, Font = Kit.FONT_BODY, TextColor3 = C.cream, stroke = 1, LayoutOrder = 3, Parent = holder })
		end
		holder.Parent = carouselArea
	end

	function screen.equip(id, skinId)
		task.spawn(function()
			local result = App.api("skin", { character = id, skin = skinId or false })
			if not alive() then
				return
			end
			if result.error then
				skinNote = { skin = skinId or false, text = L("Não deu para equipar agora. Tente de novo.") }
			else
				viewing = nil
			end
			drawCarousel()
			preview:set(id, shownSkin(id), ctx.characterUI(id).icon)
		end)
	end

	-- Comprar: the offer for this skin (the skin of the day when it is that one), then the confirmation here.
	function screen.startBuy(skinId)
		skinNote = nil
		skinBuy = { skin = skinId, state = "loading", price = 0, daily = false }
		drawCarousel()
		task.spawn(function()
			local view = App.api("shop")
			if not alive() or not skinBuy or skinBuy.skin ~= skinId then
				return
			end
			local found
			for _, offer in (view and view.offers) or {} do
				if offer.skin == skinId and offer.left ~= 0 then
					if offer.daily or not found then
						found = offer
					end
				end
			end
			if not found then
				skinBuy = nil
				skinNote = { skin = skinId, text = L("Não deu para abrir a compra agora. Tente de novo.") }
			else
				skinBuy = { skin = skinId, offerId = found.id, price = found.price, daily = found.daily == true, state = "confirm" }
			end
			drawCarousel()
		end)
	end

	function screen.confirmBuy()
		if not skinBuy or skinBuy.state ~= "confirm" then
			return
		end
		local buying = skinBuy
		local id = character()
		skinBuy = { skin = buying.skin, offerId = buying.offerId, price = buying.price, daily = buying.daily, state = "busy" }
		drawCarousel()
		task.spawn(function()
			local result = App.api("buy", { offer = buying.offerId })
			skinBuy = nil
			if result.error then
				if not alive() then
					return
				end
				skinNote = { skin = buying.skin, text = L(REFUSAL_TEXT[result.error] or "Não deu para comprar agora.") }
				pcall(App.loadProfile)
				if alive() then
					drawCarousel()
				end
				return
			end
			-- A new skin: worn right away.
			App.api("skin", { character = id, skin = buying.skin })
			if not alive() then
				return
			end
			viewing = nil
			skinNote = { skin = buying.skin, text = "🎉 " .. L("Skin nova! Já está equipada.") }
			screen.refresh()
		end)
	end

	---------------------------------------------------------------- all together
	local function drawAll()
		local id = character()
		local ui = ctx.characterUI(id)
		burst.BackgroundColor3 = ui.color
		preview:set(id, shownSkin(id), ui.icon)
		playButton.Text = "✔ " .. L("Jogar com {name}", { name = L(S.CHARACTERS[id].displayName) })

		drawDetails()
		drawCarousel()
		drawRoster()
	end

	function selectCharacter(id)
		if id == character() then
			return
		end
		App.selection.character = id
		ctx.save()
		ctx.refreshHeader()
		viewing = nil
		skinBuy = nil
		skinNote = nil
		upgradeError = false
		drawAll()
	end

	screen.refresh = drawAll
	function screen.destroy()
		preview:destroy()
	end
	drawAll()
	return screen
end

return MenuCharacters
