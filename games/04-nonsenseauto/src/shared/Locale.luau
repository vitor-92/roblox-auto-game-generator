--!strict
-- Player-facing strings in Portuguese and English. Use {name} placeholders.
-- The client picks the language from the player's Roblox locale.

local strings: { [string]: { pt: string, en: string } } = {
	-- Rarities
	Rarity_Common = { pt = "Comum", en = "Common" },
	Rarity_Rare = { pt = "Raro", en = "Rare" },
	Rarity_Epic = { pt = "Épico", en = "Epic" },
	Rarity_Legendary = { pt = "Lendário", en = "Legendary" },
	Rarity_Mythic = { pt = "Mítico", en = "Mythic" },
	Rarity_Secret = { pt = "Secreto", en = "Secret" },

	-- Mutations / sizes
	Mutation_Gold = { pt = "Dourado", en = "Golden" },
	Mutation_Diamond = { pt = "Diamante", en = "Diamond" },
	Mutation_Rainbow = { pt = "Arco-íris", en = "Rainbow" },
	Mutation_Cosmic = { pt = "Cósmico", en = "Cosmic" },
	Size_Giant = { pt = "Gigante", en = "Giant" },
	Size_Colossal = { pt = "Colossal", en = "Colossal" },

	-- Prompts
	Prompt_Buy = { pt = "Comprar", en = "Buy" },
	Prompt_Sell = { pt = "Vender", en = "Sell" },
	Prompt_Fuse = { pt = "Fundir (2x)", en = "Fuse (2x)" },
	Prompt_Rebirth = { pt = "Rebirth", en = "Rebirth" },
	Prompt_BuyPedestal = { pt = "Comprar pedestal", en = "Buy pedestal" },

	-- HUD
	Hud_PerSecond = { pt = "/s", en = "/s" },
	Hud_Vault = { pt = "Cofre", en = "Vault" },
	Hud_VaultHint = { pt = "Pise para coletar!", en = "Step on it to collect!" },
	Hud_VaultAuto = { pt = "Coleta automática ligada", en = "Auto-collect is on" },
	Hud_Pedestals = { pt = "Pedestais {used}/{max}", en = "Pedestals {used}/{max}" },
	Hud_Multiplier = { pt = "Multiplicador x{mult}", en = "Multiplier x{mult}" },
	Hud_Boost = { pt = "2x Dinheiro {time}", en = "2x Cash {time}" },
	Hud_Gift = { pt = "Presente", en = "Gift" },
	Hud_GiftIn = { pt = "Presente em {time}", en = "Gift in {time}" },
	Hud_GiftReady = { pt = "Presente pronto!", en = "Gift ready!" },
	Button_Index = { pt = "Índice", en = "Index" },
	Button_Shop = { pt = "Loja", en = "Shop" },
	Button_Quests = { pt = "Missões", en = "Quests" },
	Button_Rebirth = { pt = "Rebirth", en = "Rebirth" },
	Button_Settings = { pt = "Ajustes", en = "Settings" },
	Button_Codes = { pt = "Códigos", en = "Codes" },
	Button_Close = { pt = "Fechar", en = "Close" },
	Button_Claim = { pt = "Pegar", en = "Claim" },
	Button_Claimed = { pt = "Pego", en = "Claimed" },
	Button_Redeem = { pt = "Resgatar", en = "Redeem" },
	Button_Buy = { pt = "Comprar", en = "Buy" },
	Button_Owned = { pt = "Comprado", en = "Owned" },
	Button_Double = { pt = "Dobrar (2x)", en = "Double (2x)" },
	Button_Confirm = { pt = "Confirmar", en = "Confirm" },
	Button_Home = { pt = "Minha base", en = "My base" },

	-- Notifications
	Notify_NotEnoughCoins = { pt = "Dinheiro insuficiente!", en = "Not enough cash!" },
	Notify_NoPedestal = {
		pt = "Sem pedestal livre! Compre mais ou venda um.",
		en = "No free pedestal! Buy more or sell one.",
	},
	Notify_Taken = { pt = "Alguém comprou primeiro!", en = "Someone bought it first!" },
	Notify_TooFar = { pt = "Chegue mais perto!", en = "Get closer!" },
	Notify_Bought = { pt = "Comprou {name}!", en = "Bought {name}!" },
	Notify_Sold = { pt = "Vendeu por {amount}", en = "Sold for {amount}" },
	Notify_Fused = { pt = "FUSÃO! {name} {size}!", en = "FUSION! {size} {name}!" },
	Notify_FuseNeed = { pt = "Precisa de 2 iguais para fundir", en = "You need 2 identical ones to fuse" },
	Notify_FuseMax = { pt = "Já está no tamanho máximo", en = "Already at max size" },
	Notify_Collected = { pt = "+{amount}", en = "+{amount}" },
	Notify_Reward = { pt = "Recompensa: {text}", en = "Reward: {text}" },
	Notify_CodeInvalid = { pt = "Código inválido", en = "Invalid code" },
	Notify_CodeUsed = { pt = "Código já usado", en = "Code already used" },
	Notify_CodeOk = { pt = "Código resgatado!", en = "Code redeemed!" },
	Notify_RebirthNeed = { pt = "Precisa de {amount} para o rebirth", en = "You need {amount} to rebirth" },
	Notify_Rebirth = { pt = "REBIRTH {n}! Renda x{mult}", en = "REBIRTH {n}! Income x{mult}" },
	Notify_PedestalBought = { pt = "Novo pedestal!", en = "New pedestal!" },
	Notify_PedestalMax = { pt = "Máximo de pedestais", en = "Max pedestals reached" },
	Notify_Purchase = { pt = "Obrigado pela compra!", en = "Thanks for your purchase!" },
	Notify_FriendBonus = { pt = "Bônus de amigos: +{pct}%", en = "Friends bonus: +{pct}%" },
	Notify_Busy = { pt = "Calma!", en = "Slow down!" },
	Notify_NotReady = { pt = "Ainda não", en = "Not yet" },
	Notify_StarterOwned = { pt = "Você já tem o pacote inicial", en = "You already own the starter pack" },

	-- Announcements
	Announce_Spawn = { pt = "{rarity} NA ESTEIRA: {name}!", en = "{rarity} ON THE BELT: {name}!" },
	Announce_Bought = { pt = "{player} pegou {name}!", en = "{player} got {name}!" },
	Announce_New = { pt = "NOVO! {name}", en = "NEW! {name}" },

	-- Events
	Event_GoldenRain = { pt = "CHUVA DOURADA", en = "GOLDEN RAIN" },
	Event_GoldenRain_Desc = { pt = "Muito mais Dourados na esteira!", en = "Way more Golden ones on the belt!" },
	Event_ChaosHour = { pt = "HORA DO CAOS", en = "CHAOS HOUR" },
	Event_ChaosHour_Desc = { pt = "A esteira está 2x mais rápida!", en = "The belt spawns 2x faster!" },
	Event_Blackout = { pt = "APAGÃO", en = "BLACKOUT" },
	Event_Blackout_Desc = { pt = "Raros aparecem mais!", en = "Rare ones show up more!" },
	Event_CosmicStorm = { pt = "TEMPESTADE CÓSMICA", en = "COSMIC STORM" },
	Event_CosmicStorm_Desc = { pt = "Chance de mutação Cósmica!", en = "Chance of Cosmic mutation!" },
	Event_Ends = { pt = "termina em {time}", en = "ends in {time}" },

	-- Panels
	Index_Title = { pt = "Índice", en = "Index" },
	Index_Progress = { pt = "{found}/{total} descobertos", en = "{found}/{total} discovered" },
	Index_Bonus = { pt = "Complete uma raridade: +5% de renda", en = "Complete a rarity: +5% income" },
	Shop_Title = { pt = "Loja", en = "Shop" },
	Shop_Passes = { pt = "Passes (para sempre)", en = "Passes (forever)" },
	Shop_Products = { pt = "Itens", en = "Items" },
	Shop_Empty = { pt = "Loja em breve!", en = "Shop coming soon!" },
	Pass_VIP = { pt = "VIP", en = "VIP" },
	Pass_VIP_Desc = { pt = "2x dinheiro, offline de 12h, tag VIP", en = "2x cash, 12h offline, VIP tag" },
	Pass_AutoCollect = { pt = "Auto-Coletar", en = "Auto-Collect" },
	Pass_AutoCollect_Desc = { pt = "Dinheiro vai direto pra você", en = "Cash goes straight to you" },
	Pass_ExtraPedestals = { pt = "+5 Pedestais", en = "+5 Pedestals" },
	Pass_ExtraPedestals_Desc = { pt = "Mais espaço na base", en = "More room in your base" },
	Pass_QuickBuy = { pt = "Compra Rápida", en = "Quick Buy" },
	Pass_QuickBuy_Desc = { pt = "Compre na esteira sem segurar", en = "Buy on the belt without holding" },
	Product_CoinsSmall = { pt = "Saco de Dinheiro", en = "Bag of Cash" },
	Product_CoinsMedium = { pt = "Cofre de Dinheiro", en = "Vault of Cash" },
	Product_CoinsLarge = { pt = "Montanha de Dinheiro", en = "Mountain of Cash" },
	Product_Coins_Desc = { pt = "+{amount} agora", en = "+{amount} now" },
	Product_Boost15 = { pt = "2x Dinheiro 15 min", en = "2x Cash 15 min" },
	Product_Boost15_Desc = { pt = "Dobra toda a renda", en = "Doubles all income" },
	Product_DoubleOffline = { pt = "Dobrar offline", en = "Double offline" },
	Product_DoubleOffline_Desc = { pt = "Dobra o ganho offline pendente", en = "Doubles pending offline earnings" },
	Product_StarterPack = { pt = "Pacote Inicial", en = "Starter Pack" },
	Product_StarterPack_Desc = {
		pt = "25K + 30 min de 2x + Capivara Turbo Dourada",
		en = "25K + 30 min 2x + Golden Turbo Capybara",
	},
	Quests_Title = { pt = "Missões e Diário", en = "Quests & Daily" },
	Quests_Daily = { pt = "Login diário - dia {day}", en = "Daily login - day {day}" },
	Quests_DailyDone = { pt = "Volte amanhã!", en = "Come back tomorrow!" },
	Quest_buy = { pt = "Compre {target} personagens", en = "Buy {target} characters" },
	Quest_collect = { pt = "Colete o cofre {target} vezes", en = "Collect your vault {target} times" },
	Quest_fuse = { pt = "Faça {target} fusão", en = "Do {target} fusion" },
	Quest_playMinutes = { pt = "Jogue {target} minutos", en = "Play {target} minutes" },
	Quest_buyRare = { pt = "Compre {target} Raros ou melhores", en = "Buy {target} Rare or better" },
	Rebirth_Title = { pt = "Rebirth", en = "Rebirth" },
	Rebirth_Desc = {
		pt = "Reinicia dinheiro, personagens e pedestais.\nGanha +50% de renda para sempre e +1 pedestal.",
		en = "Resets cash, characters and pedestals.\nGain +50% income forever and +1 pedestal.",
	},
	Rebirth_Cost = { pt = "Custo: {amount}", en = "Cost: {amount}" },
	Rebirth_Current = { pt = "Rebirths: {n}  (renda x{mult})", en = "Rebirths: {n}  (income x{mult})" },
	Offline_Title = { pt = "Bem-vindo de volta!", en = "Welcome back!" },
	Offline_Desc = {
		pt = "Seus personagens ganharam {amount} enquanto você estava fora.",
		en = "Your characters earned {amount} while you were away.",
	},
	Settings_Title = { pt = "Ajustes", en = "Settings" },
	Settings_Music = { pt = "Música", en = "Music" },
	Settings_Sfx = { pt = "Efeitos sonoros", en = "Sound effects" },
	Settings_LowFx = { pt = "Modo leve (celular fraco)", en = "Low effects mode" },
	Codes_Title = { pt = "Códigos", en = "Codes" },
	Codes_Placeholder = { pt = "Digite o código", en = "Enter code" },
	Codes_Hint = { pt = "Siga nas redes para códigos novos!", en = "Follow us for new codes!" },
	On = { pt = "Ligado", en = "On" },
	Off = { pt = "Desligado", en = "Off" },

	-- Reward text pieces
	Reward_Coins = { pt = "{amount}", en = "{amount}" },
	Reward_Boost = { pt = "{minutes} min de 2x", en = "{minutes} min of 2x" },
	Reward_Character = { pt = "{name}", en = "{name}" },

	-- Tutorial
	Tutorial_1 = {
		pt = "Bem-vindo! Personagens passam na ESTEIRA. Vá até ela e compre um!",
		en = "Welcome! Characters ride the BELT. Go there and buy one!",
	},
	Tutorial_2 = {
		pt = "Eles geram dinheiro no seu COFRE. Pise no cofre da sua base para coletar!",
		en = "They make cash in your VAULT. Step on your base's vault to collect!",
	},
	Tutorial_3 = {
		pt = "Junte 2 iguais e FUNDA em um Gigante. Boa sorte!",
		en = "Get 2 identical ones and FUSE them into a Giant. Good luck!",
	},

	-- World
	World_Belt = { pt = "ESTEIRA DO CAOS", en = "CHAOS BELT" },
	World_Base = { pt = "Base de {player}", en = "{player}'s Base" },
	World_FreeBase = { pt = "Base livre", en = "Free base" },
	World_TopEarned = { pt = "MAIS RICOS", en = "RICHEST" },
	World_TopRebirths = { pt = "MAIS REBIRTHS", en = "MOST REBIRTHS" },
	World_RebirthAltar = { pt = "ALTAR DO REBIRTH", en = "REBIRTH ALTAR" },
}

local Locale = {}

function Locale.detect(localeId: string): string
	return if string.sub(string.lower(localeId), 1, 2) == "pt" then "pt" else "en"
end

function Locale.t(lang: string, key: string, args: { [string]: any }?): string
	local entry = strings[key]
	local text = if entry then (entry :: any)[lang] or entry.en else key
	if args then
		text = string.gsub(text, "{(%w+)}", function(name)
			local value = args[name]
			return if value ~= nil then tostring(value) else "{" .. name .. "}"
		end)
	end
	return text
end

return Locale
