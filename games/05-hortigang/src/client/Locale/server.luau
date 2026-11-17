--!nocheck
-- Texts the server sends to the player (src/server/Lobby.luau `t = "error"` messages). The server
-- keeps sending Portuguese in `message`; the client shows L(message.key or message.message, message.vars).
return {
	["Personagem desconhecido."] = { en = "Unknown character.", es = "Personaje desconocido." },
	["Seu perfil ainda está carregando. Tente de novo."] = { en = "Your profile is still loading. Try again.", es = "Tu perfil todavía se está cargando. Inténtalo de nuevo." },
	["A ranqueada abre depois de {total} partidas online. Faltam {left}."] = {
		en = "Ranked unlocks after {total} online matches. {left} to go.",
		es = "La clasificatoria se abre después de {total} partidas en línea. Faltan {left}.",
	},
	["Modo de jogo desconhecido."] = { en = "Unknown game mode.", es = "Modo de juego desconocido." },
	["Sala não encontrada. Confira o código."] = { en = "Room not found. Check the code.", es = "Sala no encontrada. Revisa el código." },
	["Sala não encontrada."] = { en = "Room not found.", es = "Sala no encontrada." },
	["Essa sala está cheia."] = { en = "That room is full.", es = "Esa sala está llena." },
	["Não foi possível entrar na partida."] = { en = "Couldn't join the match.", es = "No se pudo entrar a la partida." },
}
