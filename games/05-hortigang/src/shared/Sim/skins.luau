--!nocheck
-- Port of packages/sim/src/skins.ts
-- Skins: other looks for a character (another palette and a few swapped or extra parts).
-- Purely visual: nothing here changes combat, hitboxes or reach. This is the catalog; who owns
-- what is in progression.luau, and how each one looks is in the client (Models/Skins).
return function(S)
	S.SKIN_RARITIES = { "common", "rare", "epic" }

	S.SKIN_RARITY_NAME = { common = "Comum", rare = "Rara", epic = "Épica" }

	-- Every character has three skins: one of each rarity.
	local CATALOG = {
		{ id = "carrot-purple", character = "carrot-sniper", name = "Cenoura Roxa", rarity = "common" },
		{ id = "carrot-pirate", character = "carrot-sniper", name = "Cenoura Pirata", rarity = "rare" },
		{ id = "carrot-agent", character = "carrot-sniper", name = "Agente Cenoura", rarity = "epic" },
		{ id = "broccoli-cauliflower", character = "broccoli-tank", name = "Couve-Flor", rarity = "common" },
		{ id = "broccoli-xmas", character = "broccoli-tank", name = "Brócolis de Natal", rarity = "rare" },
		{ id = "broccoli-bonsai", character = "broccoli-tank", name = "Bonsai Zen", rarity = "epic" },
		{ id = "tomato-green", character = "tomato-kamikaze", name = "Tomate Verde", rarity = "common" },
		{ id = "tomato-luchador", character = "tomato-kamikaze", name = "Tomate Lutador", rarity = "rare" },
		{ id = "tomato-ketchup", character = "tomato-kamikaze", name = "Ketchup", rarity = "epic" },
		{ id = "corn-rainbow", character = "corn-popper", name = "Milho Crioulo", rarity = "common" },
		{ id = "corn-cinema", character = "corn-popper", name = "Pipoca de Cinema", rarity = "rare" },
		{ id = "corn-junino", character = "corn-popper", name = "Milho Junino", rarity = "epic" },
		{ id = "et-bubblegum", character = "et-abductor", name = "ET Chiclete", rarity = "common" },
		{ id = "et-tourist", character = "et-abductor", name = "ET Turista", rarity = "rare" },
		{ id = "et-varginha", character = "et-abductor", name = "ET de Varginha", rarity = "epic" },
		{ id = "blender-retro", character = "blender-bot", name = "Liquidificador Retrô", rarity = "common" },
		{ id = "blender-smoothie", character = "blender-bot", name = "Vitamina de Morango", rarity = "rare" },
		{ id = "blender-gold", character = "blender-bot", name = "Edição de Luxo", rarity = "epic" },
		{ id = "pepper-jalapeno", character = "pepper-flamer", name = "Jalapeño", rarity = "common" },
		{ id = "pepper-firefighter", character = "pepper-flamer", name = "Pimenta Bombeira", rarity = "rare" },
		{ id = "pepper-dragon", character = "pepper-flamer", name = "Pimenta Dragão", rarity = "epic" },
		{ id = "garlic-black", character = "garlic-healer", name = "Alho Negro", rarity = "common" },
		{ id = "garlic-vampire", character = "garlic-healer", name = "Caça-Vampiros", rarity = "rare" },
		{ id = "garlic-doctor", character = "garlic-healer", name = "Doutor Alho", rarity = "epic" },
		{ id = "onion-red", character = "onion-ninja", name = "Cebola Roxa", rarity = "common" },
		{ id = "onion-samurai", character = "onion-ninja", name = "Cebola Samurai", rarity = "rare" },
		{ id = "onion-rings", character = "onion-ninja", name = "Anéis de Cebola", rarity = "epic" },
		{ id = "cloner-evil", character = "et-cloner", name = "Gêmeo do Mal", rarity = "common" },
		{ id = "cloner-sheep", character = "et-cloner", name = "Ovelha Clonada", rarity = "rare" },
		{ id = "cloner-hologram", character = "et-cloner", name = "Holograma", rarity = "epic" },
		{ id = "scientist-toxic", character = "et-scientist", name = "Lixo Tóxico", rarity = "common" },
		{ id = "scientist-professor", character = "et-scientist", name = "Professor Aloprado", rarity = "rare" },
		{ id = "scientist-franken", character = "et-scientist", name = "Dr. Frankenhorta", rarity = "epic" },
		{ id = "toaster-retro", character = "toaster-bot", name = "Anos 50", rarity = "common" },
		{ id = "toaster-burnt", character = "toaster-bot", name = "Torrada Queimada", rarity = "rare" },
		{ id = "toaster-breakfast", character = "toaster-bot", name = "Café da Manhã", rarity = "epic" },
		{ id = "vacuum-pink", character = "vacuum-bot", name = "Faxina Rosa", rarity = "common" },
		{ id = "vacuum-disco", character = "vacuum-bot", name = "Faxina Disco", rarity = "rare" },
		{ id = "vacuum-ghost", character = "vacuum-bot", name = "Caça-Assombração", rarity = "epic" },
		{ id = "baler-green", character = "baler-bot", name = "Enfardadeira Verde", rarity = "common" },
		{ id = "baler-junino", character = "baler-bot", name = "Fardo Junino", rarity = "rare" },
		{ id = "baler-monster", character = "baler-bot", name = "Fardo Monstro", rarity = "epic" },
		{ id = "sprinkler-garden", character = "sprinkler-bot", name = "Regador de Jardim", rarity = "common" },
		{ id = "sprinkler-pool", character = "sprinkler-bot", name = "Dia de Piscina", rarity = "rare" },
		{ id = "sprinkler-rainbow", character = "sprinkler-bot", name = "Arco-Íris", rarity = "epic" },
		{ id = "harvester-red", character = "harvester-bot", name = "Colheitadeira Vermelha", rarity = "common" },
		{ id = "harvester-rust", character = "harvester-bot", name = "Sucata Enferrujada", rarity = "rare" },
		{ id = "harvester-mecha", character = "harvester-bot", name = "Mecha da Safra", rarity = "epic" },
		{ id = "seeder-vintage", character = "seeder-bot", name = "Semeadeira Antiga", rarity = "common" },
		{ id = "seeder-sunflower", character = "seeder-bot", name = "Girassol", rarity = "rare" },
		{ id = "seeder-pumpkin", character = "seeder-bot", name = "Abóbora Assombrada", rarity = "epic" },
	}

	-- Skin ids in catalog order.
	S.SKIN_IDS = S.map(CATALOG, function(s)
		return s.id
	end)
	S.SKINS = {}
	for _, s in CATALOG do
		S.SKINS[s.id] = s
	end

	function S.isSkinId(value)
		return type(value) == "string" and S.SKINS[value] ~= nil
	end

	local function rarityIndex(rarity)
		return table.find(S.SKIN_RARITIES, rarity) or 0
	end

	-- The skins of a character, common first.
	function S.skinsOf(character)
		local list = S.filter(CATALOG, function(s)
			return s.character == character
		end)
		return S.stableSort(list, function(a, b)
			return rarityIndex(a.rarity) < rarityIndex(b.rarity)
		end)
	end

	-- How many skins each character is meant to have (checked by the tests).
	S.SKINS_PER_CHARACTER = 3
	function S.skinCatalogComplete()
		return S.every(S.CHARACTER_IDS, function(id)
			local skins = S.skinsOf(id)
			return #skins == S.SKINS_PER_CHARACTER
				and S.every(S.SKIN_RARITIES, function(r)
					return S.some(skins, function(s)
						return s.rarity == r
					end)
				end)
		end)
	end
end
