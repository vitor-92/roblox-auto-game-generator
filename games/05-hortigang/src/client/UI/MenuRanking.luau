--!nocheck
-- Ranking (port of packages/client/src/ranking-ui.ts): the player's tier and points this season,
-- "Jogar ranqueada" (the mode of the hour, with its countdown; locked before RANKED_MIN_MATCHES
-- online matches), the top 100 of the season and how it works.
local Locale = require(script.Parent.Parent.Locale)
local L = Locale.t

local MenuRanking = {}

local MEDALS = { "🥇", "🥈", "🥉" }

-- Loaded once per visit to the menu; kept so going back to the screen shows it right away.
local lastView = nil

function MenuRanking.new(ctx, parent)
	local App, S, Kit, C = ctx.App, ctx.S, ctx.Kit, ctx.C
	local screen = {}
	local alive = ctx.guard()

	local view = lastView
	local loadedAt = ctx.now()
	local state = if view then "ready" else "loading"
	local rulesOpen = false
	local hintLabel = nil

	local list = ctx.scroll({ Name = "Ranking", gap = 14, Parent = parent })

	local function tierColor(tier)
		local ok, color = pcall(Color3.fromHex, tier.color)
		return if ok then color else C.gold
	end

	local function modeHint()
		local profile = ctx.profile()
		local open = S.canPlayRanked(profile)
		if not open then
			local matches = (view and view.me and view.me.matches) or (profile and profile.matches) or 0
			return L("Abre depois de {total} partidas online (faltam {left}).", { total = S.RANKED_MIN_MATCHES, left = math.max(0, S.RANKED_MIN_MATCHES - matches) })
		end
		local now = ctx.now()
		local mode = S.MODES[S.rankedMode(now)]
		local seconds = S.msToNextRankedMode(now) / 1000
		return L("Modo da hora: <b>{mode}</b> · muda em {time}", { mode = if mode then L(mode.name) else "?", time = ctx.Kit.clock(seconds) })
	end

	local function draw()
		ctx.clear(list)
		hintLabel = nil
		local profile = ctx.profile()
		local me = view and view.me
		local points = (me and me.points) or (profile and profile.ranked and profile.ranked.points) or 0
		local rank = S.rankOf(points)
		local open = S.canPlayRanked(profile)
		local color = tierColor(rank.tier)

		---------------------------------------------------------------- mine
		local _, mine = ctx.panel({ Name = "Mine", list = false, LayoutOrder = 1, Parent = list })
		local wide = ctx.contentSize.X >= 700
		local row = Kit.new("Frame", { Name = "Row", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, if wide then 130 else 330), Parent = mine })
		local badge = Kit.new("Frame", {
			Name = "Badge",
			BackgroundColor3 = color,
			Size = UDim2.fromOffset(130, 126),
			Position = if wide then UDim2.new() else UDim2.new(0.5, 0, 0, 0),
			AnchorPoint = if wide then Vector2.zero else Vector2.new(0.5, 0),
			Parent = row,
		}, { Kit.corner(16), Kit.stroke(3) })
		ctx.label({ Text = rank.tier.icon, TextSize = 52, Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromOffset(0, 6), Parent = badge })
		ctx.label({ Text = Locale.rankName(rank), TextSize = 20, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 82), Parent = badge })

		local numbers = ctx.stack({
			Name = "Numbers",
			gap = 6,
			Size = if wide then UDim2.new(1, -460, 1, 0) else UDim2.new(1, 0, 0, 90),
			Position = if wide then UDim2.fromOffset(146, 0) else UDim2.fromOffset(0, 134),
			Parent = row,
		})
		local position = if me and me.position then "  ·  " .. L("<b>#{position}</b> no ranking", { position = me.position }) else ""
		ctx.label({ Text = L("<b>{points}</b> pontos", { points = Kit.number(points) }) .. position, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = numbers })
		if rank.division ~= nil then
			local into = (points - rank.tier.from) % 100
			ctx.bar({ Size = UDim2.new(1, 0, 0, 14), color = color, share = into / 100, LayoutOrder = 2, Parent = numbers })
			ctx.label({ Text = Locale.plural(100 - into, "{n} ponto para a próxima divisão", "{n} pontos para a próxima divisão"), TextSize = 13, Font = Kit.FONT_BODY, TextColor3 = C.leafDark, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 3, Parent = numbers })
		end
		if me then
			ctx.label({ Text = `{Locale.plural(me.wins or 0, "{n} vitória", "{n} vitórias")} · {Locale.plural(me.losses or 0, "{n} derrota", "{n} derrotas")} · {L("recorde {best}", { best = me.best or 0 })}`, TextSize = 14, Font = Kit.FONT_BODY, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 4, Parent = numbers })
		end

		local play = ctx.stack({
			Name = "Play",
			gap = 6,
			align = Enum.HorizontalAlignment.Center,
			Size = if wide then UDim2.new(0, 290, 1, 0) else UDim2.new(1, 0, 0, 100),
			Position = if wide then UDim2.fromScale(1, 0) else UDim2.new(0, 0, 1, 0),
			AnchorPoint = if wide then Vector2.new(1, 0) else Vector2.new(0, 1),
			Parent = row,
		})
		ctx.button({
			Name = "PlayRanked",
			Text = "🏆 " .. L("JOGAR RANQUEADA"),
			TextSize = 21,
			color = C.carrot,
			Size = UDim2.new(1, 0, 0, 58),
			disabled = not open,
			LayoutOrder = 1,
			Parent = play,
			onClick = function()
				ctx.play({ ranked = true })
			end,
		})
		hintLabel = ctx.label({ Text = modeHint(), TextSize = 14, Font = Kit.FONT_BODY, LayoutOrder = 2, Parent = play })

		---------------------------------------------------------------- top of the season
		local seasonText = ""
		if view then
			local endsIn = (view.seasonEndsInMs or 0) - (ctx.now() - loadedAt)
			seasonText = `  <font size="15">{ctx.escape(Locale.seasonName(view.season))} · {L("acaba em {time}", { time = ctx.timeLeft(endsIn) })}</font>`
		end
		ctx.label({ Text = L("Ranking geral") .. seasonText, TextSize = 26, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, stroke = 2, LayoutOrder = 2, Parent = list })

		local _, tableBody = ctx.panel({ Name = "Top", gap = 4, LayoutOrder = 3, Parent = list })
		if state == "loading" then
			ctx.label({ Text = L("Carregando o ranking…"), TextSize = 18, Parent = tableBody })
		elseif not view then
			ctx.label({ Text = L("Não deu para carregar o ranking. Confira a conexão."), TextSize = 18, Parent = tableBody })
		elseif #(view.top or {}) == 0 then
			ctx.label({ Text = L("Ninguém jogou ranqueada nesta temporada ainda. A vaga de #1 é sua!"), TextSize = 18, Parent = tableBody })
		else
			local myId = App.player and App.player.UserId
			for i, entry in view.top do
				local isMe = entry.userId == myId
				local entryRank = S.rankOf(entry.points or 0)
				local line = Kit.new("Frame", {
					Name = "Entry",
					BackgroundColor3 = if isMe then Color3.fromHex("ffe08a") elseif entry.position <= 3 then Color3.fromHex("fff8e6") else C.cream,
					BackgroundTransparency = if isMe or entry.position <= 3 then 0 else 1,
					Size = UDim2.new(1, 0, 0, 44),
					LayoutOrder = i,
					Parent = tableBody,
				}, { Kit.corner(10) })
				ctx.label({ Text = MEDALS[entry.position] or `#{entry.position}`, TextSize = if entry.position <= 3 then 26 else 18, Size = UDim2.new(0, 60, 1, 0), Parent = line })
				local who = ctx.stack({ gap = 0, Size = UDim2.new(1, -170, 1, 0), Position = UDim2.fromOffset(66, 0), Parent = line })
				ctx.label({ Text = ctx.escape(entry.name or "?"), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 1, Parent = who })
				ctx.label({ Text = `{entryRank.tier.icon} {Locale.rankName(entryRank)}`, TextSize = 13, Font = Kit.FONT_BODY, TextColor3 = C.leafDark, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = who })
				ctx.label({ Text = L("<b>{points}</b> pts", { points = Kit.number(entry.points or 0) }), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(0, 100, 1, 0), Position = UDim2.new(1, -8, 0, 0), AnchorPoint = Vector2.new(1, 0), Parent = line })
			end
		end

		---------------------------------------------------------------- rules
		local _, rules = ctx.panel({ Name = "Rules", gap = 8, LayoutOrder = 4, Parent = list })
		ctx.button({
			Text = L("Como funciona") .. (if rulesOpen then " ▾" else " ▸"),
			TextSize = 18,
			light = true,
			color = C.cream,
			Size = UDim2.new(0, 220, 0, 40),
			Parent = rules,
			onClick = function()
				rulesOpen = not rulesOpen
				draw()
			end,
		})
		if rulesOpen then
			local items = {
				L("Vitória dá pontos, derrota tira. Ganhar de quem tem mais pontos vale mais."),
				L("Sair no meio da partida conta como derrota."),
				L(
					"Se não fechar 6 pessoas em {seconds} s, bots completam os times, mais fortes quanto maior o seu rank (fáceis até Prata, médios em Ouro e Platina, difíceis de Diamante em diante). Sem ninguém no time adversário, vale metade.",
					{ seconds = S.RANKED_WAIT_SECONDS or 20 }
				),
				L("Cada temporada dura um mês. Na virada, quem passou de Ouro perde metade do que tinha acima de Ouro."),
			}
			for i, text in items do
				ctx.label({ Text = "• " .. text, TextSize = 15, Font = Kit.FONT_BODY, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = i, Parent = rules })
			end
			local tiers = ctx.stack({ horizontal = true, gap = 6, LayoutOrder = 10, Parent = rules })
			tiers.AutomaticSize = Enum.AutomaticSize.Y
			local layout = tiers:FindFirstChildOfClass("UIListLayout")
			pcall(function()
				layout.Wraps = true
			end)
			for i, tier in S.TIERS do
				ctx.pill({ Text = `{tier.icon} {L(tier.name)} {tier.from}+`, color = tierColor(tier), TextColor3 = C.outline, TextSize = 14, LayoutOrder = i, Parent = tiers })
			end
		end
	end

	function screen.load()
		task.spawn(function()
			local fresh = App.api("ranking")
			if not alive() then
				return
			end
			if type(fresh) == "table" and not fresh.error and fresh.season then
				view = fresh
				lastView = fresh
				loadedAt = ctx.now()
				state = "ready"
			else
				state = "offline"
				if not view then
					view = nil
				end
			end
			draw()
		end)
	end

	screen.refresh = draw
	function screen.tick()
		if hintLabel then
			hintLabel.Text = modeHint()
		end
	end
	function screen.destroy() end

	draw()
	screen.load()
	return screen
end

return MenuRanking
