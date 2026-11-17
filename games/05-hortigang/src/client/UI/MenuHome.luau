--!nocheck
-- Início (homeScreen in menu.ts): your hero in 3D with its level and how close the next one is,
-- Personagens, Loja, Ranking, the chosen mode, JOGAR ONLINE / TREINAR COM BOTS, Com amigos, the
-- one-minute tutorial (until it is done) and the wallet.
local MenuHome = {}

function MenuHome.new(ctx, parent)
	local App, S, Kit, C, L = ctx.App, ctx.S, ctx.Kit, ctx.C, ctx.L
	local screen = {}
	local wide = ctx.wide

	-- Wide: hero on the left, buttons on the right. Narrow: everything in one scrolling column.
	local heroArea, side
	if wide then
		heroArea = Kit.new("Frame", { Name = "Hero", BackgroundTransparency = 1, Size = UDim2.new(0.46, -8, 1, -8), Position = UDim2.fromOffset(0, 4), Parent = parent })
		side = ctx.scroll({ Name = "Side", Size = UDim2.new(0.54, -8, 1, 0), Position = UDim2.new(0.46, 8, 0, 0), gap = 10, Parent = parent })
	else
		side = ctx.scroll({ Name = "Side", gap = 10, Parent = parent })
		heroArea = Kit.new("Frame", { Name = "Hero", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 340), LayoutOrder = 0, Parent = side })
	end

	---------------------------------------------------------------- hero
	local burst = Kit.new("Frame", {
		Name = "Burst",
		Size = UDim2.fromScale(0.78, 0.78),
		Position = UDim2.new(0.5, 0, 0.42, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.cream,
		BackgroundTransparency = 0.55,
		Parent = heroArea,
	}, { Kit.corner(9999), Kit.new("UIAspectRatioConstraint", { AspectRatio = 1 }) })
	local stage = Kit.new("Frame", { Name = "Stage", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -96), ZIndex = 2, Parent = heroArea })
	local preview = ctx.Preview.new(stage, {})

	local _, heroCardBody = ctx.panel({
		Name = "HeroCard",
		fixed = true,
		Size = UDim2.new(1, -24, 0, 92),
		Position = UDim2.new(0.5, 0, 1, 0),
		AnchorPoint = Vector2.new(0.5, 1),
		list = false,
		padding = 10,
		Parent = heroArea,
	})
	local levelBox = Kit.new("Frame", {
		Name = "Level",
		Size = UDim2.fromOffset(62, 62),
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = C.gold,
		Parent = heroCardBody,
	}, { Kit.corner(14), Kit.stroke(3) })
	ctx.label({ Text = L("NV"), TextSize = 13, Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 5), Parent = levelBox })
	local levelText = ctx.label({ Text = "1", TextSize = 30, Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 20), Parent = levelBox })
	local heroTexts = ctx.stack({ Name = "Texts", gap = 2, Size = UDim2.new(1, -76, 1, 0), Position = UDim2.fromOffset(74, 0), Parent = heroCardBody })
	local heroKicker = ctx.label({ TextSize = 13, Font = Kit.FONT_BODY, TextColor3 = C.leafDark, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = heroTexts })
	local heroName = ctx.label({ TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = heroTexts })
	local heroBar, setHeroBar = ctx.bar({ Size = UDim2.new(1, 0, 0, 12), LayoutOrder = 3, Parent = heroTexts })
	local heroProgress = ctx.label({ TextSize = 14, Font = Kit.FONT_BODY, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 4, Parent = heroTexts })

	-- The whole hero opens Personagens.
	local heroButton = Kit.new("TextButton", {
		Name = "Open",
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		Parent = heroArea,
	})
	heroButton.Activated:Connect(function()
		ctx.open("character")
	end)

	---------------------------------------------------------------- side
	local characters = ctx.entry({
		Name = "Characters",
		title = L("Personagens"),
		sub = L("Trocar, subir de nível e skins"),
		iconWidth = 92,
		iconSize = 26,
		LayoutOrder = 1,
		Parent = side,
		onClick = function()
			ctx.open("character")
		end,
	})
	local icons = {}
	for i = 1, 3 do
		icons[i] = ctx.characterUI(S.CHARACTER_IDS[i]).icon
	end
	characters.set({ icon = table.concat(icons) })

	local row = Kit.new("Frame", { Name = "Row", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 66), LayoutOrder = 2, Parent = side })
	local shop = ctx.entry({
		Name = "Shop",
		icon = "🛒",
		title = L("Loja"),
		Size = UDim2.new(0.5, -6, 1, 0),
		Parent = row,
		onClick = function()
			ctx.open("shop")
		end,
	})
	local ranking = ctx.entry({
		Name = "Ranking",
		icon = "🏆",
		title = L("Ranking"),
		Size = UDim2.new(0.5, -6, 1, 0),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = row,
		onClick = function()
			ctx.open("ranking")
		end,
	})

	local mode = ctx.entry({
		Name = "Mode",
		LayoutOrder = 3,
		Parent = side,
		onClick = function()
			ctx.open("mode")
		end,
	})
	local modeStrip = Kit.new("Frame", {
		Name = "Strip",
		Size = UDim2.new(0, 60, 1, 0),
		BackgroundColor3 = C.gold,
		BorderSizePixel = 0,
		Parent = mode.face,
	}, { Kit.corner(14) })
	mode.icon.Parent = modeStrip
	mode.icon.Position = UDim2.new()
	mode.icon.Size = UDim2.fromScale(1, 1)

	ctx.button({
		Name = "PlayOnline",
		Text = L("JOGAR ONLINE"),
		TextSize = 28,
		color = C.carrot,
		Size = UDim2.new(1, 0, 0, 62),
		LayoutOrder = 4,
		Parent = side,
		onClick = function()
			ctx.play({})
		end,
	})

	local playRow = Kit.new("Frame", { Name = "PlayRow", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 56), LayoutOrder = 5, Parent = side })
	ctx.button({
		Name = "Train",
		Text = L("TREINAR COM BOTS"),
		TextSize = 19,
		light = true,
		color = C.cream,
		Size = UDim2.new(0.5, -6, 1, 0),
		Parent = playRow,
		onClick = function()
			ctx.play({ training = true })
		end,
	})
	ctx.entry({
		Name = "Friends",
		icon = "👫",
		title = L("Com amigos"),
		sub = L("Sala privada"),
		iconWidth = 44,
		iconSize = 26,
		titleSize = 18,
		Size = UDim2.new(0.5, -6, 1, 0),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = playRow,
		onClick = function()
			ctx.open("friends")
		end,
	})

	local _, tutorialHolder = ctx.button({
		Name = "Tutorial",
		Text = "🎓 " .. L("<b>Primeira vez?</b> Aprenda a jogar em 1 minuto"),
		TextSize = 17,
		color = C.leaf,
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = 6,
		Parent = side,
		onClick = function()
			ctx.play({ tutorial = true })
		end,
	})

	local wallet = ctx.label({
		Name = "Wallet",
		TextSize = 17,
		TextColor3 = C.cream,
		LayoutOrder = 7,
		stroke = 2,
		Parent = side,
	})

	---------------------------------------------------------------- data
	local function refresh()
		local profile = ctx.profile()
		local character = App.selection.character
		local ui = ctx.characterUI(character)
		local stats = S.CHARACTERS[character]

		burst.BackgroundColor3 = ui.color
		local skin = profile and ctx.safe(S.wornSkin, profile, character) or nil
		preview:set(character, skin, ui.icon)

		-- Hero card: level, faction and role, name, and how close the next level is.
		local level = profile and ctx.safe(S.characterLevel, profile, character) or 1
		levelText.Text = tostring(level)
		heroKicker.Text = `{L(ctx.FACTION_LABEL[stats.faction] or "")} · {L(ctx.ROLE_LABEL[stats.role] or "")}`
		heroName.Text = L(stats.displayName)
		heroBar.Visible = false
		if not profile then
			heroProgress.Text = L("Jogue para ganhar caixotes e subir de nível")
		else
			local cost = S.upgradeCost(level)
			local tokens = ctx.safe(S.characterTokens, profile, character) or 0
			if ctx.safe(S.canUpgrade, profile, character) then
				heroProgress.Text = `<font color="{ctx.colorHex(C.leafDark)}">⬆ {L("Pode subir de nível! Toque aqui")}</font>`
			elseif not cost then
				heroProgress.Text = L("Nível máximo!")
			else
				heroBar.Visible = true
				setHeroBar(tokens / cost.tokens)
				heroProgress.Text = "🎟️ " .. L("{have}/{need} tokens", { have = tokens, need = cost.tokens })
			end
		end

		-- Personagens: how many can level up.
		local ready = ctx.readyCount(profile)
		characters.set({ badge = if ready > 0 then `⬆ {ready}` else false })

		-- Loja: Sementes Mágicas and the skin of the day.
		shop.set({
			sub = if profile then "✨ " .. L("<b>{n}</b> Sementes Mágicas", { n = Kit.number(profile.magicSeeds or 0) }) else L("Skins para os seus personagens"),
			badge = if ctx.dailyOnSale(profile) then L("Skin do dia") else false,
			badgeColor = C.mint,
			badgeTextColor = C.outline,
		})

		-- Ranking: tier and points of the season, or when it opens.
		local points = profile and profile.ranked and profile.ranked.points or 0
		local rank = S.rankOf(points)
		local open = S.canPlayRanked(profile)
		ranking.set({
			icon = if open then rank.tier.icon else "🏆",
			sub = if open then L("{rank} · {points} pts", { rank = ctx.Locale.rankName(rank), points = points }) else L("Abre com {n} partidas", { n = S.RANKED_MIN_MATCHES }),
		})

		-- Mode.
		local card = ctx.modeCard(App.selection.mode)
		modeStrip.BackgroundColor3 = card.color
		mode.set({ icon = card.icon, title = L(card.name), sub = L("MODO · toque para trocar") })

		tutorialHolder.Visible = not (App.meta and App.meta.tutorialDone)

		if profile then
			wallet.Visible = true
			wallet.Text = `✨ {L("<b>{n}</b> Sementes Mágicas", { n = Kit.number(profile.magicSeeds or 0) })}    🏆 {L("<b>{n}</b> vitórias", { n = Kit.number(profile.wins or 0) })}    🎮 {L("<b>{n}</b> partidas", { n = Kit.number(profile.matches or 0) })}`

		else
			wallet.Visible = false
		end
	end

	screen.refresh = refresh
	function screen.destroy()
		preview:destroy()
	end
	refresh()
	return screen
end

return MenuHome
