-- Every text the player reads in Bait Buddy, in English (base), Portuguese
-- and Spanish. Formatted by CommonClient.Text; tests/Text.spec checks that
-- every entry has all three languages with the same {variables}.
-- Species names stay in English in every language, like brand names.

return {
	-- Spots, gear, rarity, roles
	spot_1 = { en = "Pier", pt = "Píer", es = "Muelle" },
	spot_2 = { en = "Reef", pt = "Recife", es = "Arrecife" },
	spot_3 = { en = "Abyss", pt = "Abismo", es = "Abismo" },
	gear_2 = { en = "Reef Line", pt = "Linha do Recife", es = "Sedal del Arrecife" },
	gear_3 = { en = "Abyss Suit", pt = "Roupa do Abismo", es = "Traje del Abismo" },
	rarity_1 = { en = "Common", pt = "Comum", es = "Común" },
	rarity_2 = { en = "Uncommon", pt = "Incomum", es = "Poco común" },
	rarity_3 = { en = "Rare", pt = "Raro", es = "Raro" },
	rarity_4 = { en = "Epic", pt = "Épico", es = "Épico" },
	rarity_5 = { en = "Legendary", pt = "Lendário", es = "Legendario" },
	role_bait = { en = "bait", pt = "isca", es = "carnada" },
	role_rod = { en = "rod", pt = "vara", es = "caña" },
	robot = { en = "robot", pt = "robô", es = "robot" },
	fish = { en = "fish", pt = "peixe", es = "pez" },
	tag_shiny = { en = "SHINY", pt = "BRILHANTE", es = "BRILLANTE" },
	tag_giant = { en = "GIANT", pt = "GIGANTE", es = "GIGANTE" },

	-- Buttons and bars
	codex_button = { en = "CODEX", pt = "CÓDEX", es = "CÓDICE" },
	bar_breath = { en = "BREATH", pt = "FÔLEGO", es = "ALIENTO" },
	bar_tension = { en = "TENSION", pt = "TENSÃO", es = "TENSIÓN" },
	bar_line = { en = "LINE", pt = "LINHA", es = "SEDAL" },
	tension_shaking = {
		en = "IT'S SHAKING - GET READY",
		pt = "ELE ESTÁ SE SACUDINDO - PREPARE-SE",
		es = "SE ESTÁ SACUDIENDO - PREPÁRATE",
	},
	tension_let_go = {
		en = "TENSION - LET GO!",
		pt = "TENSÃO - SOLTE!",
		es = "TENSIÓN - ¡SUELTA!",
	},
	line_out = { en = "LINE OUT {m} m", pt = "LINHA SOLTA {m} m", es = "SEDAL FUERA {m} m" },
	role_button_bait = {
		en = "YOU: BAIT  (swap)\nrod: {partner}",
		pt = "VOCÊ: ISCA  (trocar)\nvara: {partner}",
		es = "TÚ: CARNADA  (cambiar)\ncaña: {partner}",
	},
	role_button_rod = {
		en = "YOU: ROD  (swap)\nbait: {partner}",
		pt = "VOCÊ: VARA  (trocar)\nisca: {partner}",
		es = "TÚ: CAÑA  (cambiar)\ncarnada: {partner}",
	},
	leave_button = {
		en = "LEAVE {name} (fish alone)",
		pt = "SAIR DA DUPLA COM {name}",
		es = "DEJAR A {name} (pescar solo)",
	},
	fake_lag = {
		en = "FAKE LAG +{ms} ms (Studio)",
		pt = "ATRASO FALSO +{ms} ms (Studio)",
		es = "RETRASO FALSO +{ms} ms (Studio)",
	},
	spot_button = {
		en = "SPOT: {spot}\n{hint}",
		pt = "PONTO: {spot}\n{hint}",
		es = "LUGAR: {spot}\n{hint}",
	},
	spot_go_to = {
		en = "tap: go to {spot}",
		pt = "toque: ir para {spot}",
		es = "toca: ir a {spot}",
	},
	spot_locked = {
		en = "{gear}: {have}/{need} {spot} species",
		pt = "{gear}: {have}/{need} espécies do {spot}",
		es = "{gear}: {have}/{need} especies de {spot}",
	},
	join_button = {
		en = "JOIN {name} at the {spot} (be the {role})",
		pt = "ENTRAR COM {name} no {spot} (ser a {role})",
		es = "UNIRSE A {name} en {spot} (ser la {role})",
	},
	record = {
		en = "{spot} record: {best}\nyour best: {mine}",
		pt = "Recorde do {spot}: {best}\nseu melhor: {mine}",
		es = "Récord de {spot}: {best}\ntu mejor: {mine}",
	},
	record_value = { en = "{kg} kg ({names})", pt = "{kg} kg ({names})", es = "{kg} kg ({names})" },
	loading = { en = "loading...", pt = "carregando...", es = "cargando..." },
	stats = {
		en = "caught {caught}   codex {codex}/{total}\npearls {pearls}   ping {ping} ms",
		pt = "pescados {caught}   códex {codex}/{total}\npérolas {pearls}   ping {ping} ms",
		es = "pescados {caught}   códice {codex}/{total}\nperlas {pearls}   ping {ping} ms",
	},
	swallow_bait = {
		en = "SWALLOWED! TAP TICKLE",
		pt = "ENGOLIDA! TOQUE EM CÓCEGAS",
		es = "¡TRAGADA! TOCA COSQUILLAS",
	},
	swallow_rod = {
		en = "YOUR BUDDY WAS SWALLOWED",
		pt = "SEU PARCEIRO FOI ENGOLIDO",
		es = "TU COMPAÑERO FUE TRAGADO",
	},
	action_tickle = { en = "TICKLE!", pt = "CÓCEGAS!", es = "¡COSQUILLAS!" },
	action_hold_on = {
		en = "HOLD ON\n(stick against it)",
		pt = "SEGURA\n(polegar contra ele)",
		es = "AGUANTA\n(palanca en contra)",
	},
	action_grab_ready = { en = "GRAB!", pt = "AGARRA!", es = "¡AGARRA!" },
	action_grab = { en = "GRAB", pt = "AGARRAR", es = "AGARRAR" },
	action_reeling = { en = "REELING", pt = "RECOLHENDO", es = "RECOGIENDO" },
	action_reel = { en = "REEL\n(hold)", pt = "RECOLHER\n(segure)", es = "RECOGER\n(mantén)" },
	help_bait = {
		en = "You are the BAIT. Swim with your left thumb (or WASD). In front of a fish, when it opens its mouth, tap GRAB.",
		pt = "Você é a ISCA. Nade com o polegar esquerdo (ou WASD). Na frente de um peixe, quando ele abrir a boca, toque em AGARRAR.",
		es = "Eres la CARNADA. Nada con el pulgar izquierdo (o WASD). Frente a un pez, cuando abra la boca, toca AGARRAR.",
	},
	help_sharks = {
		en = " Sharks can't reach the surface.",
		pt = " Tubarões não chegam à superfície.",
		es = " Los tiburones no llegan a la superficie.",
	},
	help_rod = {
		en = "You are the ROD. Hold REEL (or Space). When the fish shakes, it is about to pull: let go before the red.",
		pt = "Você é a VARA. Segure RECOLHER (ou Espaço). Quando o peixe se sacode, ele vai puxar: solte antes do vermelho.",
		es = "Eres la CAÑA. Mantén RECOGER (o Espacio). Cuando el pez se sacude, va a tirar: suelta antes del rojo.",
	},

	-- Codex
	codex_cell = {
		en = "{name} · {rarity}\n{marks} · best {kg} kg · x{count}",
		pt = "{name} · {rarity}\n{marks} · recorde {kg} kg · x{count}",
		es = "{name} · {rarity}\n{marks} · mejor {kg} kg · x{count}",
	},
	codex_unknown = {
		en = "???\n{spot} · {size}",
		pt = "???\n{spot} · {size}",
		es = "???\n{spot} · {size}",
	},
	mark_normal = { en = "● normal", pt = "● normal", es = "● normal" },
	mark_giant_yes = { en = "◆ giant", pt = "◆ gigante", es = "◆ gigante" },
	mark_giant_no = { en = "◇ giant?", pt = "◇ gigante?", es = "◇ ¿gigante?" },
	mark_shiny_yes = { en = "✦ shiny", pt = "✦ brilhante", es = "✦ brillante" },
	mark_shiny_no = { en = "✧ shiny?", pt = "✧ brilhante?", es = "✧ ¿brillante?" },

	-- Toasts
	not_while_hooked = {
		en = "Not while a fish is on the line",
		pt = "Não com peixe na linha",
		es = "No con un pez en el sedal",
	},
	deeper_spots = {
		en = "Deeper spots: {hint}",
		pt = "Pontos mais fundos: {hint}",
		es = "Lugares más profundos: {hint}",
	},
	revenge_back = {
		en = "THE ONE THAT GOT AWAY IS BACK! ({kg} kg)",
		pt = "O PEIXE QUE ESCAPOU VOLTOU! ({kg} kg)",
		es = "¡EL PEZ QUE SE ESCAPÓ VOLVIÓ! ({kg} kg)",
	},
	hooked = {
		en = "HOOKED: {name}{tags}",
		pt = "FISGADO: {name}{tags}",
		es = "ENGANCHADO: {name}{tags}",
	},
	missed = {
		en = "MISSED - the fish got scared",
		pt = "ERROU - o peixe se assustou",
		es = "FALLASTE - el pez se asustó",
	},
	escape_snap = { en = "LINE SNAPPED", pt = "A LINHA ARREBENTOU", es = "¡SE ROMPIÓ EL SEDAL!" },
	escape_deep = {
		en = "IT TOOK THE LINE TO THE DEEP",
		pt = "ELE LEVOU A LINHA PARA O FUNDO",
		es = "SE LLEVÓ EL SEDAL AL FONDO",
	},
	escape_swallowed = {
		en = "IT SWAM OFF WITH THE BAIT... AND SPAT IT OUT",
		pt = "ELE FUGIU COM A ISCA... E CUSPIU",
		es = "SE FUE CON LA CARNADA... Y LA ESCUPIÓ",
	},
	escape_shark = {
		en = "A SHARK STOLE IT!",
		pt = "UM TUBARÃO ROUBOU!",
		es = "¡UN TIBURÓN LO ROBÓ!",
	},
	escape_other = { en = "IT GOT AWAY", pt = "ESCAPOU", es = "SE ESCAPÓ" },
	out_of_breath = { en = "OUT OF BREATH", pt = "SEM FÔLEGO", es = "SIN ALIENTO" },
	chomp = {
		en = "CHOMP! The shark spat you back to the surface",
		pt = "NHAC! O tubarão te cuspiu de volta na superfície",
		es = "¡ÑAM! El tiburón te escupió a la superficie",
	},
	spat_out = {
		en = "SPAT OUT! Hold on, it is dizzy",
		pt = "CUSPIU! Segura, ele está tonto",
		es = "¡TE ESCUPIÓ! Aguanta, está mareado",
	},
	swallowed = {
		en = "SWALLOWED! Tickle it!",
		pt = "ENGOLIDA! Faça cócegas!",
		es = "¡TRAGADA! ¡Hazle cosquillas!",
	},
	caught = {
		en = "{name}{tags}, {kg} kg! ({rarity}) +{pearls} pearls",
		pt = "{name}{tags}, {kg} kg! ({rarity}) +{pearls} pérolas",
		es = "¡{name}{tags}, {kg} kg! ({rarity}) +{pearls} perlas",
	},
	revenge = { en = "REVENGE!", pt = "REVANCHE!", es = "¡REVANCHA!" },
	new_species = { en = "NEW SPECIES", pt = "ESPÉCIE NOVA", es = "ESPECIE NUEVA" },
	new_variant = {
		en = "NEW {variant} IN THE CODEX",
		pt = "{variant} NOVO NO CÓDEX",
		es = "{variant} NUEVO EN EL CÓDICE",
	},
	server_record = {
		en = "SERVER RECORD",
		pt = "RECORDE DO SERVIDOR",
		es = "RÉCORD DEL SERVIDOR",
	},
	your_best = { en = "YOUR BEST HERE", pt = "SEU MELHOR AQUI", es = "TU MEJOR AQUÍ" },
	gear_earned = {
		en = "{gear} EARNED! The {spot} is open - tap SPOT",
		pt = "{gear} CONQUISTADA! {spot} aberto - toque em PONTO",
		es = "¡{gear} GANADO! {spot} abierto - toca LUGAR",
	},
	partner_joined = {
		en = "{name} is fishing with you!",
		pt = "{name} está pescando com você!",
		es = "¡{name} está pescando contigo!",
	},
	partner_left = {
		en = "{name} left - the robot is back",
		pt = "{name} saiu - o robô voltou",
		es = "{name} se fue - volvió el robot",
	},
	marked = {
		en = "{name} ({kg} kg) got away... it will be back.",
		pt = "{name} ({kg} kg) escapou... ele vai voltar.",
		es = "{name} ({kg} kg) se escapó... volverá.",
	},
	-- Aquarium
	aquariums_button = { en = "AQUARIUMS", pt = "AQUÁRIOS", es = "ACUARIOS" },
	my_aquarium = { en = "My aquarium", pt = "Meu aquário", es = "Mi acuario" },
	aquarium_title = {
		en = "{name}'s aquarium · beauty {beauty} · ♥ {likes}",
		pt = "Aquário de {name} · beleza {beauty} · ♥ {likes}",
		es = "Acuario de {name} · belleza {beauty} · ♥ {likes}",
	},
	like_button = {
		en = "♥ LIKE (+{pearls} pearls to the owner)",
		pt = "♥ CURTIR (+{pearls} pérolas ao dono)",
		es = "♥ ME GUSTA (+{pearls} perlas al dueño)",
	},
	liked_already = { en = "♥ liked today", pt = "♥ curtido hoje", es = "♥ te gustó hoy" },
	close = { en = "CLOSE", pt = "FECHAR", es = "CERRAR" },
	aquarium_empty = {
		en = "Empty tank - catch fish to fill it",
		pt = "Tanque vazio - pesque para enchê-lo",
		es = "Tanque vacío - pesca para llenarlo",
	},
	display_added = {
		en = "On display in your aquarium",
		pt = "No seu aquário",
		es = "En tu acuario",
	},
	display_removed = {
		en = "Taken off display",
		pt = "Saiu do aquário",
		es = "Salió del acuario",
	},
	display_full = {
		en = "Aquarium full (12): tap a fish in the codex to take it off",
		pt = "Aquário cheio (12): toque num peixe do códex para tirar",
		es = "Acuario lleno (12): toca un pez del códice para sacarlo",
	},
	liked_you = {
		en = "{name} liked your aquarium! +{pearls} pearls",
		pt = "{name} curtiu seu aquário! +{pearls} pérolas",
		es = "¡A {name} le gustó tu acuario! +{pearls} perlas",
	},
	mark_display = { en = "★ on display", pt = "★ no aquário", es = "★ en el acuario" },
	-- Decorations
	decor_button = { en = "DECOR", pt = "DECORAR", es = "DECORAR" },
	decor_title = {
		en = "Decorations · {pearls} pearls",
		pt = "Decoração · {pearls} pérolas",
		es = "Decoración · {pearls} perlas",
	},
	decor_price = {
		en = "{name} · {price} pearls",
		pt = "{name} · {price} pérolas",
		es = "{name} · {price} perlas",
	},
	decor_shown = {
		en = "{name} · shown (tap to hide)",
		pt = "{name} · à mostra (toque para esconder)",
		es = "{name} · a la vista (toca para ocultar)",
	},
	decor_hidden = {
		en = "{name} · tap to show",
		pt = "{name} · toque para mostrar",
		es = "{name} · toca para mostrar",
	},
	decor_bg_use = {
		en = "{name} · tap to use",
		pt = "{name} · toque para usar",
		es = "{name} · toca para usar",
	},
	decor_bg_used = { en = "{name} · in use", pt = "{name} · em uso", es = "{name} · en uso" },
	decor_exclusive = {
		en = "{name} · complete the {spot} codex",
		pt = "{name} · complete o códex do {spot}",
		es = "{name} · completa el códice de {spot}",
	},
	decor_bought = { en = "Bought: {name}!", pt = "Comprado: {name}!", es = "¡Comprado: {name}!" },
	decor_poor = {
		en = "Not enough pearls",
		pt = "Pérolas insuficientes",
		es = "No tienes suficientes perlas",
	},
	decor_full = {
		en = "6 decorations at most: hide one first",
		pt = "No máximo 6 enfeites: esconda um antes",
		es = "Máximo 6 adornos: oculta uno primero",
	},
	exclusive_earned = {
		en = "{spot} codex complete! You earned the {name}",
		pt = "Códex do {spot} completo! Você ganhou: {name}",
		es = "¡Códice de {spot} completo! Ganaste: {name}",
	},
	decor_bg_lagoon = { en = "Lagoon water", pt = "Água de lagoa", es = "Agua de laguna" },
	decor_bg_sunset = { en = "Sunset water", pt = "Água de pôr do sol", es = "Agua de atardecer" },
	decor_bg_night = { en = "Night water", pt = "Água noturna", es = "Agua nocturna" },
	decor_kelp = { en = "Kelp", pt = "Alga gigante", es = "Kelp" },
	decor_seagrass = { en = "Seagrass", pt = "Capim-marinho", es = "Pasto marino" },
	decor_coral_pink = { en = "Pink coral", pt = "Coral rosa", es = "Coral rosa" },
	decor_coral_fan = { en = "Fan coral", pt = "Coral leque", es = "Coral abanico" },
	decor_chest = { en = "Treasure chest", pt = "Baú do tesouro", es = "Cofre del tesoro" },
	decor_castle = { en = "Sand castle", pt = "Castelo de areia", es = "Castillo de arena" },
	decor_pier_anchor = { en = "Golden Anchor", pt = "Âncora Dourada", es = "Ancla Dorada" },
	decor_reef_crown = { en = "Coral Crown", pt = "Coroa de Coral", es = "Corona de Coral" },
	decor_abyss_lantern = {
		en = "Abyss Lantern",
		pt = "Lanterna do Abismo",
		es = "Linterna del Abismo",
	},
	-- Fish paints
	decor_paint_neon = { en = "Neon paint", pt = "Tinta neon", es = "Pintura neón" },
	decor_paint_gold = { en = "Gold paint", pt = "Tinta dourada", es = "Pintura dorada" },
	decor_paint_galaxy = { en = "Galaxy paint", pt = "Tinta galáxia", es = "Pintura galaxia" },
	decor_paint_use = {
		en = "{name} · tap, then tap a fish",
		pt = "{name} · toque e depois toque num peixe",
		es = "{name} · toca y luego toca un pez",
	},
	paint_bought = {
		en = "Bought: {name}! Tap it, then tap a fish",
		pt = "Comprado: {name}! Toque nela e depois num peixe",
		es = "¡Comprado: {name}! Tócala y luego toca un pez",
	},
	paint_pick = {
		en = "Tap a fish to paint it ({name})",
		pt = "Toque num peixe para pintar ({name})",
		es = "Toca un pez para pintarlo ({name})",
	},
	paint_done = {
		en = "Painted with {name}!",
		pt = "Pintado com {name}!",
		es = "¡Pintado con {name}!",
	},
	paint_cleared = {
		en = "{name} removed",
		pt = "{name} removida",
		es = "{name} quitada",
	},
	paint_not_shown = {
		en = "Only fish in your tank can be painted",
		pt = "Só dá para pintar peixes do seu aquário",
		es = "Solo se pueden pintar peces de tu acuario",
	},
	-- Shop
	decor_premium = {
		en = "{name} · R$ {robux}",
		pt = "{name} · R$ {robux}",
		es = "{name} · R$ {robux}",
	},
	decor_bg_aurora = { en = "Aurora water", pt = "Água de aurora", es = "Agua de aurora" },
	decor_shipwreck = { en = "Shipwreck", pt = "Navio afundado", es = "Barco hundido" },
	decor_royal_castle = { en = "Royal castle", pt = "Castelo real", es = "Castillo real" },
	decor_paint_lava = { en = "Lava paint", pt = "Tinta de lava", es = "Pintura de lava" },
	decor_paint_rainbow = {
		en = "Rainbow paint",
		pt = "Tinta arco-íris",
		es = "Pintura arcoíris",
	},
	shop_owned_toast = { en = "You already have it", pt = "Você já tem", es = "Ya lo tienes" },
	revenge_offer = {
		en = "REVENGE NOW · R$ {robux}",
		pt = "REVANCHE AGORA · R$ {robux}",
		es = "REVANCHA YA · R$ {robux}",
	},
	revenge_soon = {
		en = "It comes back in {seconds} seconds!",
		pt = "Ele volta em {seconds} segundos!",
		es = "¡Vuelve en {seconds} segundos!",
	},
	revenge_none = {
		en = "No fish got away here",
		pt = "Nenhum peixe escapou aqui",
		es = "Ningún pez escapó aquí",
	},
	-- Simulator HUD
	swap_button = { en = "SWAP", pt = "TROCAR", es = "CAMBIAR" },
	role_info_bait = {
		en = "YOU: BAIT · rod: {partner}",
		pt = "VOCÊ: ISCA · vara: {partner}",
		es = "TÚ: CARNADA · caña: {partner}",
	},
	role_info_rod = {
		en = "YOU: ROD · bait: {partner}",
		pt = "VOCÊ: VARA · isca: {partner}",
		es = "TÚ: CAÑA · carnada: {partner}",
	},
	stats_short = {
		en = "🐟 {caught}   📖 {codex}/{total}   📶 {ping}",
		pt = "🐟 {caught}   📖 {codex}/{total}   📶 {ping}",
		es = "🐟 {caught}   📖 {codex}/{total}   📶 {ping}",
	},
	-- Island
	island_button = { en = "ISLAND", pt = "ILHA", es = "ISLA" },
	prompt_fish = { en = "Fish here", pt = "Pescar aqui", es = "Pescar aquí" },
	help_lobby = {
		en = "Walk down the dock to a glowing spot and press it to fish!",
		pt = "Ande pelo píer até um ponto brilhante e aperte para pescar!",
		es = "¡Camina por el muelle hasta un punto brillante y púlsalo para pescar!",
	},
	prompt_join = { en = "Join as buddy", pt = "Entrar na dupla", es = "Unirse a la pareja" },
	prompt_visit = { en = "Visit tank", pt = "Visitar aquário", es = "Visitar acuario" },
	-- Shop panel and gear
	shop_button = { en = "SHOP", pt = "LOJA", es = "TIENDA" },
	shop_title = { en = "🛒 Shop", pt = "🛒 Loja", es = "🛒 Tienda" },
	shop_owned = {
		en = "{name} · owned ✓",
		pt = "{name} · já é seu ✓",
		es = "{name} · ya es tuyo ✓",
	},
	shop_wear = {
		en = "{name} · tap to wear",
		pt = "{name} · toque para usar",
		es = "{name} · toca para usar",
	},
	shop_wearing = {
		en = "{name} · wearing ✓",
		pt = "{name} · usando ✓",
		es = "{name} · usando ✓",
	},
	shop_in_tank = {
		en = "Place it from DECOR in your aquarium",
		pt = "Coloque pelo DECORAR no seu aquário",
		es = "Colócalo desde DECORAR en tu acuario",
	},
	gear_equipped = { en = "Wearing: {name}", pt = "Usando: {name}", es = "Usando: {name}" },
	gear_unequipped = { en = "Took off: {name}", pt = "Tirou: {name}", es = "Te quitaste: {name}" },
	decor_costume_donut = { en = "Donut float", pt = "Boia de donut", es = "Flotador de dona" },
	decor_costume_shark = {
		en = "Shark suit",
		pt = "Fantasia de tubarão",
		es = "Disfraz de tiburón",
	},
	decor_costume_worm = { en = "Giant worm", pt = "Minhoca gigante", es = "Gusano gigante" },
	decor_line_gold = { en = "Gold line", pt = "Linha dourada", es = "Línea dorada" },
	decor_line_neon = { en = "Neon line", pt = "Linha neon", es = "Línea neón" },
	decor_line_rainbow = { en = "Rainbow line", pt = "Linha arco-íris", es = "Línea arcoíris" },
	-- King plaques, frames and invites
	king_title = {
		en = "👑 KING OF THE {spot}",
		pt = "👑 REI DO {spot}",
		es = "👑 REY DEL {spot}",
	},
	decor_frame_gold = { en = "Gold frame", pt = "Moldura dourada", es = "Marco dorado" },
	decor_frame_coral = { en = "Coral frame", pt = "Moldura de coral", es = "Marco de coral" },
	decor_frame_galaxy = { en = "Galaxy frame", pt = "Moldura galáxia", es = "Marco galaxia" },
	invite_button = { en = "INVITE", pt = "CONVIDAR", es = "INVITAR" },
	invite_unavailable = {
		en = "Invites are not available here",
		pt = "Convites não estão disponíveis aqui",
		es = "Las invitaciones no están disponibles aquí",
	},
	invite_nudge = {
		en = "Fishing is better with a friend! Tap INVITE to call one as your buddy",
		pt = "Pescar é melhor com um amigo! Toque em CONVIDAR para chamar um parceiro",
		es = "¡Pescar es mejor con un amigo! Toca INVITAR para llamar a un compañero",
	},
	shop_card_wear = { en = "WEAR", pt = "USAR", es = "USAR" },
	shop_card_wearing = { en = "WEARING ✓", pt = "USANDO ✓", es = "USANDO ✓" },
	shop_card_owned = { en = "OWNED ✓", pt = "É SEU ✓", es = "ES TUYO ✓" },
	-- Codex cards
	codex_title = {
		en = "📖 Codex {count}/{total}",
		pt = "📖 Códex {count}/{total}",
		es = "📖 Códice {count}/{total}",
	},
	codex_info = {
		en = "x{count} · best {kg} kg",
		pt = "x{count} · recorde {kg} kg",
		es = "x{count} · récord {kg} kg",
	},
	codex_hint = { en = "Not caught yet", pt = "Ainda não pescado", es = "Aún no pescado" },
	size_S = { en = "Small", pt = "Pequeno", es = "Pequeño" },
	size_M = { en = "Medium", pt = "Médio", es = "Mediano" },
	size_L = { en = "Large", pt = "Grande", es = "Grande" },
	size_XL = { en = "Huge", pt = "Enorme", es = "Enorme" },
}
