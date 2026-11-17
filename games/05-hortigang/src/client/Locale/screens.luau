--!nocheck
-- Translations: ["Portuguese text"] = { en = "...", es = "..." }.
-- MenuModes, MenuRanking, MenuFriends, Chest and TutorialCard.
return {
	-- MenuModes
	["Escolha o modo"] = { en = "Choose a mode", es = "Elige el modo" },
	["Partida rápida"] = { en = "Quick match", es = "Partida rápida" },
	["JOGAR JÁ"] = { en = "PLAY NOW", es = "JUGAR YA" },
	["Entra na partida online com mais gente, em qualquer modo. Sem ninguém on-line, o modo da vez é <b>{mode}</b> (troca a cada {minutes} min)."] = {
		en = "Joins the online match with the most players, in any mode. With nobody online, the current mode is <b>{mode}</b> (changes every {minutes} min).",
		es = "Entra a la partida en línea con más gente, en cualquier modo. Sin nadie en línea, el modo del momento es <b>{mode}</b> (cambia cada {minutes} min).",
	},
	["Ou escolha um modo"] = { en = "Or pick a mode", es = "O elige un modo" },

	-- MenuRanking
	["Abre depois de {total} partidas online (faltam {left})."] = {
		en = "Unlocks after {total} online matches ({left} to go).",
		es = "Se abre después de {total} partidas en línea (faltan {left}).",
	},
	["Modo da hora: <b>{mode}</b> · muda em {time}"] = { en = "Mode of the hour: <b>{mode}</b> · changes in {time}", es = "Modo de la hora: <b>{mode}</b> · cambia en {time}" },
	["<b>#{position}</b> no ranking"] = { en = "<b>#{position}</b> in the ranking", es = "<b>#{position}</b> en el ranking" },
	["<b>{points}</b> pontos"] = { en = "<b>{points}</b> points", es = "<b>{points}</b> puntos" },
	["{n} ponto para a próxima divisão"] = { en = "{n} point to the next division", es = "{n} punto para la próxima división" },
	["{n} pontos para a próxima divisão"] = { en = "{n} points to the next division", es = "{n} puntos para la próxima división" },
	["{n} vitória"] = { en = "{n} win", es = "{n} victoria" },
	["{n} vitórias"] = { en = "{n} wins", es = "{n} victorias" },
	["{n} derrota"] = { en = "{n} loss", es = "{n} derrota" },
	["{n} derrotas"] = { en = "{n} losses", es = "{n} derrotas" },
	["recorde {best}"] = { en = "best {best}", es = "récord {best}" },
	["JOGAR RANQUEADA"] = { en = "PLAY RANKED", es = "JUGAR CLASIFICATORIA" },
	["acaba em {time}"] = { en = "ends in {time}", es = "termina en {time}" },
	["Ranking geral"] = { en = "Leaderboard", es = "Ranking general" },
	["Carregando o ranking…"] = { en = "Loading the leaderboard…", es = "Cargando el ranking…" },
	["Não deu para carregar o ranking. Confira a conexão."] = { en = "Couldn't load the leaderboard. Check your connection.", es = "No se pudo cargar el ranking. Revisa tu conexión." },
	["Ninguém jogou ranqueada nesta temporada ainda. A vaga de #1 é sua!"] = {
		en = "Nobody has played ranked this season yet. The #1 spot is yours!",
		es = "Nadie ha jugado clasificatoria esta temporada. ¡El puesto #1 es tuyo!",
	},
	["<b>{points}</b> pts"] = { en = "<b>{points}</b> pts", es = "<b>{points}</b> pts" },
	["Como funciona"] = { en = "How it works", es = "Cómo funciona" },
	["Vitória dá pontos, derrota tira. Ganhar de quem tem mais pontos vale mais."] = {
		en = "Wins give points, losses take them away. Beating higher-ranked players is worth more.",
		es = "Ganar da puntos y perder los quita. Ganarle a quien tiene más puntos vale más.",
	},
	["Sair no meio da partida conta como derrota."] = { en = "Leaving mid-match counts as a loss.", es = "Salir a mitad de partida cuenta como derrota." },
	["Se não fechar 6 pessoas em {seconds} s, bots completam os times, mais fortes quanto maior o seu rank (fáceis até Prata, médios em Ouro e Platina, difíceis de Diamante em diante). Sem ninguém no time adversário, vale metade."] = {
		en = "If 6 players don't show up within {seconds} s, bots fill the teams, tougher the higher your rank (easy up to Silver, medium in Gold and Platinum, hard from Diamond up). With no players on the other team, it's worth half.",
		es = "Si no se juntan 6 personas en {seconds} s, los bots completan los equipos, más fuertes cuanto más alto tu rango (fáciles hasta Plata, medios en Oro y Platino, difíciles desde Diamante). Sin nadie en el equipo rival, vale la mitad.",
	},
	["Cada temporada dura um mês. Na virada, quem passou de Ouro perde metade do que tinha acima de Ouro."] = {
		en = "Each season lasts a month. When it rolls over, anyone above Gold loses half of their points above Gold.",
		es = "Cada temporada dura un mes. Al cambiar, quien pasó de Oro pierde la mitad de lo que tenía por encima de Oro.",
	},

	-- MenuFriends
	["Entrar com código"] = { en = "Join with a code", es = "Entrar con código" },
	["Quem entra pelo código joga o modo da sala. A sala precisa estar neste servidor do Roblox."] = {
		en = "Joining by code plays the room's mode. The room has to be on this Roblox server.",
		es = "Quien entra con el código juega el modo de la sala. La sala tiene que estar en este servidor de Roblox.",
	},
	["Código da sala"] = { en = "Room code", es = "Código de sala" },
	["Código inválido: são 5 letras ou números."] = { en = "Invalid code: it's 5 letters or numbers.", es = "Código inválido: son 5 letras o números." },
	["Entrar na sala"] = { en = "Join room", es = "Entrar a la sala" },
	["Criar sala privada"] = { en = "Create private room", es = "Crear sala privada" },
	["Modo: <b>{mode}</b> (troque no Início). Passe o código para os amigos que estão neste servidor; os lugares vazios ficam com bots."] = {
		en = "Mode: <b>{mode}</b> (change it on Home). Share the code with friends on this server; empty seats get bots.",
		es = "Modo: <b>{mode}</b> (cámbialo en Inicio). Pasa el código a tus amigos que están en este servidor; los lugares vacíos se llenan con bots.",
	},
	["Níveis iguais: todos jogam no nível 1"] = { en = "Equal levels: everyone plays at level 1", es = "Niveles iguales: todos juegan en nivel 1" },
	["Convidar amigos"] = { en = "Invite friends", es = "Invitar amigos" },
	["Salas privadas valem dentro deste servidor do Roblox: convide seus amigos para entrarem aqui com você e passe o código da sala."] = {
		en = "Private rooms work inside this Roblox server: invite your friends to join you here and share the room code.",
		es = "Las salas privadas funcionan dentro de este servidor de Roblox: invita a tus amigos a entrar aquí contigo y pásales el código de la sala.",
	},
	["Convites não estão disponíveis agora."] = { en = "Invites aren't available right now.", es = "Las invitaciones no están disponibles ahora." },
	["Nível dos bots"] = { en = "Bot level", es = "Nivel de los bots" },
	["Vale no treino e nas salas privadas que você criar."] = {
		en = "Applies to training and to private rooms you create.",
		es = "Vale para el entrenamiento y las salas privadas que crees.",
	},

	-- Chest
	["{name}!"] = { en = "{name}!", es = "¡{name}!" },
	["Vitória! Seu caixote chegou"] = { en = "Victory! Your crate is here", es = "¡Victoria! Llegó tu cajón" },
	["Seu caixote chegou"] = { en = "Your crate is here", es = "Llegó tu cajón" },
	["Toque para abrir"] = { en = "Tap to open", es = "Toca para abrir" },
	["Tokens de {name}"] = { en = "{name} tokens", es = "Fichas de {name}" },
	["Sementes Mágicas"] = { en = "Magic Seeds", es = "Semillas Mágicas" },
	["{name} já pode subir para o <b>nível {level}</b>! Suba no menu."] = {
		en = "{name} can now level up to <b>level {level}</b>! Upgrade in the menu.",
		es = "¡{name} ya puede subir al <b>nivel {level}</b>! Súbelo en el menú.",
	},
	["{name} · nível máximo"] = { en = "{name} · max level", es = "{name} · nivel máximo" },
	["{name} · nível {level}"] = { en = "{name} · level {level}", es = "{name} · nivel {level}" },
	["{have}/{need} tokens"] = { en = "{have}/{need} tokens", es = "{have}/{need} fichas" },
	["Continuar"] = { en = "Continue", es = "Continuar" },

	-- TutorialCard
	["Ande pela horta"] = { en = "Walk around the garden", es = "Camina por la huerta" },
	["Arraste o lado esquerdo da tela."] = { en = "Drag on the left side of the screen.", es = "Arrastra el lado izquierdo de la pantalla." },
	["Use W A S D."] = { en = "Use W A S D.", es = "Usa W A S D." },
	["Acerte o boneco de treino"] = { en = "Hit the training dummy", es = "Golpea al muñeco de práctica" },
	["Toque no botão vermelho, ou arraste-o para mirar."] = { en = "Tap the red button, or drag it to aim.", es = "Toca el botón rojo, o arrástralo para apuntar." },
	["Mire com o mouse e clique."] = { en = "Aim with the mouse and click.", es = "Apunta con el mouse y haz clic." },
	["Seu SUPER carregou!"] = { en = "Your SUPER is charged!", es = "¡Tu SÚPER está cargado!" },
	["Toque em SUPER (ou arraste para mirar)."] = { en = "Tap SUPER (or drag to aim).", es = "Toca SÚPER (o arrastra para apuntar)." },
	["Esconda-se numa alface"] = { en = "Hide in a lettuce", es = "Escóndete en una lechuga" },
	["Entre numa alface gigante: de longe ninguém te vê."] = { en = "Step into a giant lettuce: nobody can see you from afar.", es = "Métete en una lechuga gigante: de lejos nadie te ve." },
	["Agora derrube o boneco!"] = { en = "Now knock the dummy out!", es = "¡Ahora derriba al muñeco!" },
	["Ele está quase caindo. Capriche."] = { en = "It's about to fall. Make it count.", es = "Está a punto de caer. Dale con todo." },
	["Pronto, você já sabe jogar!"] = { en = "Done, you know how to play!", es = "¡Listo, ya sabes jugar!" },
	["Vença partidas para ganhar caixotes e subir seus personagens."] = {
		en = "Win matches to earn crates and level up your characters.",
		es = "Gana partidas para conseguir cajones y subir de nivel a tus personajes.",
	},
	["Segure {key} e clique (ou use o botão direito)."] = { en = "Hold {key} and click (or use the right mouse button).", es = "Mantén {key} y haz clic (o usa el botón derecho)." },
	["Bora jogar!"] = { en = "Let's play!", es = "¡A jugar!" },
	-- Key names (TutorialCard keyLabel)
	["Shift"] = { en = "Shift", es = "Shift" },
	["Shift direito"] = { en = "Right Shift", es = "Shift derecho" },
	["Ctrl"] = { en = "Ctrl", es = "Ctrl" },
	["Ctrl direito"] = { en = "Right Ctrl", es = "Ctrl derecho" },
	["Alt"] = { en = "Alt", es = "Alt" },
	["Alt Gr"] = { en = "Alt Gr", es = "Alt Gr" },
	["Caps Lock"] = { en = "Caps Lock", es = "Bloq Mayús" },
}
