--!nocheck
-- Port of packages/sim/src/emotes.ts
-- Emotes: a face over your hero for a moment, the only chat the game has. They change nothing in
-- the match (an event and nothing else), so anyone can send them any time, alive or not.
return function(S)
	S.EMOTE_IDS = { "laugh", "thumbs", "angry", "cry", "gg", "wave" }

	S.EMOTES = {
		laugh = { icon = "😂", label = "Risada" },
		thumbs = { icon = "👍", label = "Boa!" },
		angry = { icon = "😡", label = "Bravo" },
		cry = { icon = "😭", label = "Chorando" },
		gg = { icon = "🥕", label = "Bom jogo" },
		wave = { icon = "👋", label = "Oi" },
	}

	function S.isEmoteId(value)
		return table.find(S.EMOTE_IDS, value) ~= nil
	end

	-- A player can send one emote this often (the server enforces it).
	S.EMOTE_COOLDOWN_SECONDS = 2

	-- What a bot feels about a knockout, if anything: the one who scored it gloats now and then, the
	-- one who fell sulks now and then. Picked from the tick and the hero (never from the world's
	-- random numbers: emotes must not change how a match plays out).
	function S.botEmote(world, hero, scored)
		if not hero.bot or S.CHARACTERS[hero.character].unit then
			return nil
		end
		local roll = (world.tick * 31 + hero.id * 17) % 10
		if scored then
			return if roll < 2 then "laugh" elseif roll < 4 then "thumbs" else nil
		end
		return if roll < 2 then "angry" elseif roll < 3 then "cry" else nil
	end
end
