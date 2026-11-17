--!nocheck
-- Loja (port of packages/client/src/shop-ui.ts): the skin of the day with its countdown, packs of
-- Sementes Mágicas for Robux (Developer Products, hidden when there are none), and every skin the
-- player lacks grouped by character. Nothing is bought with one tap: a card opens a confirmation
-- panel with the skin in 3D; after buying, "Vestir agora" wears it.
local MenuShop = {}

local SEED = "✨"
local ROBUX = utf8.char(0xE002) -- Roblox draws this private-use glyph as the Robux icon

-- Why a purchase did not go through, in the player's words (Portuguese keys, shown with Locale.t).
local REFUSAL_TEXT = {
	["not-enough-magic-seeds"] = "Faltam Sementes Mágicas para essa compra. Algumas vêm nos caixotes das partidas.",
	["sold-out"] = "Essa você já comprou hoje. Amanhã tem outra skin do dia.",
	["unknown-offer"] = "Essa oferta mudou. A loja foi atualizada: dê uma olhada de novo.",
	offline = "Sem conexão: não deu para confirmar a compra. Confira seu saldo de Sementes Mágicas antes de tentar de novo.",
}

-- Kept between visits so the offers show right away while the server answers.
local lastView, lastLoadedAt = nil, 0

function MenuShop.new(ctx, parent)
	local App, S, Kit, C, L = ctx.App, ctx.S, ctx.Kit, ctx.C, ctx.L
	local screen = {}
	local alive = ctx.guard()

	local view = lastView
	local loadedAt = lastLoadedAt
	local state = if view then "open" else "loading"
	local panel = nil
	local loads = 0
	local buyingPack = false
	local clockLabel = nil

	local list = ctx.scroll({ Name = "Shop", gap = 14, Parent = parent })

	local function seeds()
		local profile = ctx.profile()
		return profile and profile.magicSeeds or 0
	end

	local function msToNextDay()
		return if view then view.nextDayInMs - (ctx.now() - loadedAt) else 0
	end

	local function characterOf(offer)
		return S.SKINS[offer.skin].character
	end

	local function cardState(offer)
		if offer.left == 0 then
			return "bought"
		elseif seeds() < offer.price then
			return "short"
		end
		return "ok"
	end

	local function ctaText(offer)
		local s = cardState(offer)
		if s == "bought" then
			return L("Comprado") .. " ✓"
		elseif s == "short" then
			return L("Faltam {n}", { n = offer.price - seeds() }) .. " " .. SEED
		end
		return L("Comprar")
	end

	local function priceText(offer)
		local old = if (offer.listPrice or 0) > offer.price then `<s>{offer.listPrice}</s> ` else ""
		return `{old}{SEED} {offer.price}`
	end

	local openPanel -- forward
	local draw -- forward

	-- One skin on sale: a row (wide, the skin of the day) or a small tile.
	local function offerCard(offer, wideCard, parentFrame, order)
		local character = characterOf(offer)
		local ui = ctx.characterUI(character)
		local def = S.SKINS[offer.skin]
		local s = cardState(offer)
		local face = ctx.button({
			Name = offer.skin,
			light = true,
			color = ui.color:Lerp(C.cream, 0.55),
			Size = if wideCard then UDim2.new(1, 0, 0, 96) else UDim2.fromScale(1, 1),
			LayoutOrder = order or 0,
			disabled = s == "bought",
			Parent = parentFrame,
			onClick = function()
				if offer.left ~= 0 then
					openPanel(offer)
				end
			end,
		})
		local tagText = L(S.SKIN_RARITY_NAME[def.rarity] or "")
		if offer.daily then
			local off = if (offer.listPrice or 0) > 0 then S.round((1 - offer.price / offer.listPrice) * 100) else 0
			tagText = (if off > 0 then `−{off}% · ` else "") .. L("só hoje")
		end
		ctx.pill({ Name = "Tag", Text = tagText, color = if offer.daily then C.tomato else C.outline, TextColor3 = C.white, TextSize = 12, Position = UDim2.fromOffset(8, -10), Parent = face })
		if wideCard then
			ctx.label({ Text = ui.icon, TextSize = 46, TextWrapped = false, Size = UDim2.new(0, 80, 1, 0), Position = UDim2.fromOffset(8, 0), Parent = face })
			local texts = ctx.stack({ gap = 2, Size = UDim2.new(1, -260, 1, 0), Position = UDim2.fromOffset(92, 0), Parent = face })
			ctx.label({ Text = ctx.escape(L(def.name)), TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = texts })
			ctx.label({
				Text = `<i>{L(S.SKIN_RARITY_NAME[def.rarity] or "")}</i> · {L(ui.short)}`,
				TextSize = 14,
				Font = Kit.FONT_BODY,
				TextColor3 = C.leafDark,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 2,
				Parent = texts,
			})
			local right = ctx.stack({ gap = 4, align = Enum.HorizontalAlignment.Right, Size = UDim2.new(0, 156, 1, 0), Position = UDim2.new(1, -12, 0, 0), AnchorPoint = Vector2.new(1, 0), Parent = face })
			ctx.label({ Text = priceText(offer), TextSize = 22, TextXAlignment = Enum.TextXAlignment.Right, LayoutOrder = 1, Parent = right })
			ctx.pill({ Text = ctaText(offer), color = if s == "ok" then C.carrot else C.gray, TextSize = 15, LayoutOrder = 2, Parent = right })
		else
			ctx.label({ Text = ui.icon, TextSize = 34, TextWrapped = false, Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 10), Parent = face })
			ctx.label({ Text = ctx.escape(L(def.name)), TextSize = 15, Size = UDim2.new(1, -10, 0, 36), Position = UDim2.fromOffset(5, 54), AutomaticSize = Enum.AutomaticSize.None, Parent = face })
			ctx.label({ Text = priceText(offer), TextSize = 16, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -50), AutomaticSize = Enum.AutomaticSize.None, Parent = face })
			ctx.label({
				Text = ctaText(offer),
				TextSize = 13,
				Font = Kit.FONT_BODY,
				TextColor3 = if s == "ok" then C.leafDark elseif s == "short" then C.tomato else C.gray,
				Size = UDim2.new(1, 0, 0, 18),
				Position = UDim2.new(0, 0, 1, -26),
				AutomaticSize = Enum.AutomaticSize.None,
				Parent = face,
			})
		end
		return face
	end

	local function section(order, title, small)
		local _, body = ctx.panel({ Name = title, gap = 10, LayoutOrder = order, Parent = list })
		local head = Kit.new("Frame", { Name = "Title", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 0, Parent = body })
		ctx.label({ Text = title, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0.6, 0, 1, 0), Parent = head })
		local smallLabel = ctx.label({ Text = small or "", TextSize = 14, Font = Kit.FONT_BODY, TextColor3 = C.leafDark, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(0.4, 0, 1, 0), Position = UDim2.fromScale(1, 0), AnchorPoint = Vector2.new(1, 0), Parent = head })
		return body, smallLabel
	end

	local function tileGrid(parentFrame, order, cellHeight, minWidth)
		local width = ctx.contentSize.X - 60
		local columns = math.clamp(math.floor(width / minWidth), 2, 10)
		return Kit.new("Frame", { Name = "Tiles", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = parentFrame }, {
			Kit.new("UIGridLayout", {
				CellSize = UDim2.new(1 / columns, -10, 0, cellHeight),
				CellPadding = UDim2.fromOffset(10, 16),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Kit.new("UIPadding", { PaddingTop = UDim.new(0, 10) }),
		})
	end

	local function buyPack(packId)
		if buyingPack then
			return
		end
		buyingPack = true
		task.spawn(function()
			local result = App.api("buyPack", { pack = packId })
			task.wait(1.5)
			buyingPack = false
			if alive() and not result.ok then
				ctx.toast(L("Não deu para abrir a compra agora. Tente de novo."), "error")
			end
		end)
	end

	function draw()
		ctx.clear(list)
		clockLabel = nil
		if state == "loading" then
			ctx.label({ Text = L("Abrindo a loja…"), TextSize = 22, TextColor3 = C.cream, stroke = 2, Parent = list })
			return
		end
		if state == "closed" then
			local _, body = ctx.panel({ Name = "Closed", gap = 10, align = Enum.HorizontalAlignment.Center, Parent = list })
			ctx.label({ Text = "🔌", TextSize = 48, LayoutOrder = 1, Parent = body })
			ctx.label({ Text = L("A loja não abriu"), TextSize = 26, LayoutOrder = 2, Parent = body })
			ctx.label({ Text = L("Não deu para falar com o servidor agora. Confira a conexão e tente de novo."), TextSize = 16, Font = Kit.FONT_BODY, LayoutOrder = 3, Parent = body })
			ctx.button({ Text = L("Tentar de novo"), Size = UDim2.fromOffset(240, 50), LayoutOrder = 4, Parent = body, onClick = function()
				state = "loading"
				draw()
				screen.load(false)
			end })
			return
		end

		local offers = view.offers or {}
		local daily, skins = {}, {}
		for _, offer in offers do
			if S.SKINS[offer.skin] then
				table.insert(if offer.daily then daily else skins, offer)
			end
		end

		-- Skin of the day.
		if #daily > 0 then
			local body, small = section(1, L("Skin do dia"), "")
			clockLabel = small
			small.Text = L("Muda em {time}", { time = ctx.clockText(msToNextDay()) })
			for i, offer in daily do
				offerCard(offer, true, body, i)
			end
		end

		-- Packs of Sementes Mágicas for Robux.
		local packs = view.packs or {}
		if #packs > 0 then
			local body = section(2, SEED .. " " .. L("Sementes Mágicas"), L("Pagamento em Robux"))
			local grid = tileGrid(body, 1, 150, 170)
			for i, pack in packs do
				local face = ctx.button({
					Name = tostring(pack.id),
					light = true,
					color = Color3.fromHex("fff8e6"),
					Size = UDim2.fromScale(1, 1),
					LayoutOrder = i,
					Parent = grid,
					onClick = function()
						buyPack(pack.id)
					end,
				})
				if (pack.bonus or 0) > 0 then
					ctx.pill({ Text = L("+{n} bônus", { n = pack.bonus }), color = C.leaf, TextSize = 12, Position = UDim2.new(0.5, 0, 0, -10), AnchorPoint = Vector2.new(0.5, 0), Parent = face })
				end
				ctx.label({ Text = SEED, TextSize = 34, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 10), AutomaticSize = Enum.AutomaticSize.None, Parent = face })
				ctx.label({ Text = Kit.number((pack.magicSeeds or 0) + (pack.bonus or 0)), TextSize = 26, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 50), AutomaticSize = Enum.AutomaticSize.None, Parent = face })
				ctx.label({ Text = L("Sementes Mágicas"), TextSize = 13, Font = Kit.FONT_BODY, Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 80), AutomaticSize = Enum.AutomaticSize.None, Parent = face })
				local price = ctx.pill({ Text = `{ROBUX} {Kit.number(pack.robux or 0)}`, color = C.leafDark, TextSize = 17, Position = UDim2.new(0.5, 0, 1, -10), AnchorPoint = Vector2.new(0.5, 1), Parent = face })
				local _ = price
			end
		end

		-- Skins per character.
		local body = section(3, L("Skins"), "")
		if #skins == 0 then
			ctx.label({ Text = L("Você já tem todas as skins. Respeito."), TextSize = 18, LayoutOrder = 1, Parent = body })
		else
			ctx.label({ Text = L("Só mudam o visual. Toque numa skin para ver em 3D."), TextSize = 14, Font = Kit.FONT_BODY, TextColor3 = C.leafDark, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = body })
			local order = 2
			for _, id in S.CHARACTER_IDS do
				local mine = {}
				for _, offer in skins do
					if characterOf(offer) == id then
						table.insert(mine, offer)
					end
				end
				if #mine > 0 then
					ctx.label({ Text = `{ctx.characterUI(id).icon} {L(S.CHARACTERS[id].displayName)}`, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, Parent = body })
					local grid = tileGrid(body, order + 1, 140, 150)
					for i, offer in mine do
						offerCard(offer, false, grid, i)
					end
					order += 2
				end
			end
		end

		ctx.label({
			Text = SEED .. " " .. L("Sementes Mágicas: algumas vêm nos caixotes das partidas. Só servem para o visual; o nível só sobe jogando."),
			TextSize = 14,
			Font = Kit.FONT_BODY,
			TextColor3 = C.cream,
			stroke = 1,
			LayoutOrder = 9,
			Parent = list,
		})
	end

	-- Asks the server for today's offers. keep: on failure, leave what is on screen.
	function screen.load(keep)
		loads += 1
		local load = loads
		task.spawn(function()
			local fresh = App.api("shop")
			if not alive() or load ~= loads then
				return
			end
			if type(fresh) == "table" and not fresh.error and type(fresh.offers) == "table" then
				view = fresh
				loadedAt = ctx.now()
				lastView, lastLoadedAt = view, loadedAt
				state = "open"
			elseif not keep or not view then
				view = nil
				state = "closed"
			end
			draw()
			if panel then
				panel.draw()
			end
		end)
	end

	---------------------------------------------------------------- confirmation panel
	function openPanel(offer)
		if panel then
			return
		end
		local def = S.SKINS[offer.skin]
		local wideSheet = ctx.contentSize.X >= 640
		local size = if wideSheet then UDim2.fromOffset(math.min(720, ctx.contentSize.X - 20), 380) else UDim2.fromOffset(ctx.contentSize.X - 10, math.min(560, ctx.size.Y - 40))
		local current = { offer = offer, phase = "confirm", wear = "idle", error = nil }
		local preview
		local modal = ctx.modal({
			Name = "ShopPanel",
			Size = size,
			list = false,
			onClose = function()
				if preview then
					preview:destroy()
				end
				panel = nil
			end,
		})
		current.modal = modal
		panel = current
		local sheet = modal.sheet
		local stage = Kit.new("Frame", {
			Name = "Stage",
			BackgroundColor3 = ctx.characterUI(def.character).color:Lerp(C.cream, 0.4),
			Size = if wideSheet then UDim2.new(0.45, -6, 1, 0) else UDim2.new(1, 0, 0.42, 0),
			Parent = sheet,
		}, { Kit.corner(14), Kit.stroke(2) })
		preview = ctx.Preview.new(stage, {})
		preview:set(def.character, def.id, ctx.characterUI(def.character).icon)
		local info = ctx.stack({
			Name = "Info",
			gap = 8,
			align = Enum.HorizontalAlignment.Center,
			valign = Enum.VerticalAlignment.Center,
			Size = if wideSheet then UDim2.new(0.55, -10, 1, 0) else UDim2.new(1, 0, 0.58, -8),
			Position = if wideSheet then UDim2.new(1, 0, 0, 0) else UDim2.new(0, 0, 1, 0),
			AnchorPoint = if wideSheet then Vector2.new(1, 0) else Vector2.new(0, 1),
			Parent = sheet,
		})

		function current.draw()
			if modal.closed then
				return
			end
			ctx.clear(info)
			local owner = L(S.CHARACTERS[def.character].displayName)
			local skinName = ctx.escape(L(def.name))
			local order = 0
			local function add(props)
				order += 1
				props.LayoutOrder = order
				props.Parent = info
				return ctx.label(props)
			end
			local function addButton(props)
				order += 1
				props.LayoutOrder = order
				props.Parent = info
				props.Size = props.Size or UDim2.new(1, 0, 0, 50)
				return ctx.button(props)
			end
			if current.phase == "done" then
				add({ Text = "🎉 " .. L("Skin nova!"), TextSize = 32, TextColor3 = C.carrot, stroke = 2 })
				add({ Text = L("<b>{skin}</b> agora é de {owner}.", { skin = skinName, owner = owner }), TextSize = 17, Font = Kit.FONT_BODY })
				add({ Text = L("Sobraram {seed} <b>{n}</b>", { seed = SEED, n = seeds() }), TextSize = 16, Font = Kit.FONT_BODY })
				if current.wear == "done" then
					addButton({ Text = L("Vestida") .. " ✓", color = C.leaf, disabled = true })
				else
					addButton({
						Text = if current.wear == "busy" then L("Vestindo…") else L("Vestir agora"),
						color = C.leaf,
						disabled = current.wear == "busy",
						onClick = function()
							screen.wear()
						end,
					})
				end
				if current.wear == "failed" then
					add({ Text = L("Não deu para vestir agora. Ela está guardada: vista depois em Personagens."), TextSize = 14, Font = Kit.FONT_BODY, TextColor3 = C.tomato })
				end
				addButton({ Text = if current.wear ~= "done" then L("Depois") else L("Continuar"), light = true, color = C.cream, Size = UDim2.new(1, 0, 0, 42), onClick = modal.close })
				return
			end
			local kind = if def.rarity == "epic" then L("Skin épica") elseif def.rarity == "rare" then L("Skin rara") else L("Skin comum")
			add({ Text = (if offer.daily then L("Skin do dia") .. " · " else "") .. kind, TextSize = 14, Font = Kit.FONT_BODY, TextColor3 = C.leafDark })
			add({ Text = skinName, TextSize = 30 })
			add({ Text = L("Skin de {owner}. Só muda o visual.", { owner = owner }), TextSize = 15, Font = Kit.FONT_BODY })
			local missing = offer.price - seeds()
			add({
				Text = `<font size="24">{priceText(offer)}</font>   <font size="14" color="{ctx.colorHex(if missing > 0 then C.tomato else C.leafDark)}">{L("Você tem {seed} {n}", { seed = SEED, n = seeds() })}</font>`,
				TextSize = 20,
			})
			if current.phase == "error" then
				add({ Text = L(REFUSAL_TEXT[current.error or "offline"] or REFUSAL_TEXT.offline), TextSize = 14, Font = Kit.FONT_BODY, TextColor3 = C.tomato })
			elseif offer.left ~= 0 and missing > 0 then
				add({ Text = L("Sementes Mágicas vêm, aos pouquinhos, nos caixotes das partidas."), TextSize = 14, Font = Kit.FONT_BODY })
			end
			if current.phase == "buying" then
				addButton({ Text = L("Comprando…"), color = C.carrot, disabled = true })
			elseif current.phase ~= "error" then
				if offer.left == 0 then
					addButton({ Text = L("Comprado") .. " ✓", color = C.carrot, disabled = true })
				elseif missing > 0 then
					addButton({ Text = L("Faltam {n}", { n = missing }) .. " " .. SEED, color = C.carrot, disabled = true })
				else
					addButton({ Text = L("Comprar por {seed} {n}", { seed = SEED, n = offer.price }), color = C.carrot, onClick = function()
						screen.buy()
					end })
				end
			end
			addButton({ Text = if current.phase == "error" then L("Fechar") else L("Agora não"), light = true, color = C.cream, Size = UDim2.new(1, 0, 0, 42), onClick = modal.close })
		end
		current.draw()
	end

	-- The button in the panel: one purchase at a time, and only the server says whether it went through.
	function screen.buy()
		local current = panel
		if not current or current.phase ~= "confirm" then
			return
		end
		current.phase = "buying"
		current.draw()
		task.spawn(function()
			local result = App.api("buy", { offer = current.offer.id })
			if not alive() then
				return
			end
			if result.error then
				current.phase = "error"
				current.error = if REFUSAL_TEXT[result.error] then result.error else "offline"
				current.draw()
				pcall(App.loadProfile)
				if alive() then
					screen.load(true)
				end
				return
			end
			if type(result.offers) == "table" then
				view = result
				loadedAt = ctx.now()
				lastView, lastLoadedAt = view, loadedAt
			end
			current.phase = "done"
			draw()
			current.draw()
		end)
	end

	function screen.wear()
		local current = panel
		if not current or current.phase ~= "done" or current.wear == "busy" or current.wear == "done" then
			return
		end
		current.wear = "busy"
		current.draw()
		local def = S.SKINS[current.offer.skin]
		task.spawn(function()
			local result = App.api("skin", { character = def.character, skin = def.id })
			current.wear = if result.error then "failed" else "done"
			if alive() then
				current.draw()
			end
		end)
	end

	---------------------------------------------------------------- screen API
	function screen.refresh()
		if state == "open" then
			draw()
		end
		if panel and panel.phase == "confirm" then
			panel.draw()
		end
	end

	function screen.tick()
		if state ~= "open" or not view then
			return
		end
		local left = msToNextDay()
		if left <= 0 then
			-- A new shop day: a new skin of the day.
			view.nextDayInMs = 24 * 3600 * 1000
			loadedAt = ctx.now()
			screen.load(true)
		elseif clockLabel then
			clockLabel.Text = L("Muda em {time}", { time = ctx.clockText(left) })

		end
	end

	function screen.destroy()
		if panel then
			panel.modal.close()
		end
	end

	draw()
	screen.load(false)
	return screen
end

return MenuShop
