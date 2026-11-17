--!nocheck
-- Port of packages/sim/src/match.ts
-- Match rules: modes, scoring, timer, overtime and the end of the match.
-- See docs/game-design.md section 6.
return function(S)
	-- Mode ids in source order (TS iterates MODE_IDS; Luau records have no order).
	S.MODE_IDS = { "food-fight", "hill", "compost", "melon", "potato", "salad", "harvest" }

	function S.isModeId(value)
		return table.find(S.MODE_IDS, value) ~= nil
	end

	-- "Partida rápida": join whatever public match has the most people, in any mode.
	S.QUICK_MATCH = "quick"

	function S.isMatchMode(value)
		return value == S.QUICK_MATCH or S.isModeId(value)
	end

	-- Modes a quick match creates when there is no open room, one after another.
	S.QUICK_ROTATION = { "food-fight", "hill", "melon", "potato", "compost", "harvest", "salad" }
	S.QUICK_ROTATION_MINUTES = 5

	-- The mode of the quick-match rotation at a given time (milliseconds since the epoch).
	function S.quickRotationMode(nowMs)
		local slot = math.floor(nowMs / (S.QUICK_ROTATION_MINUTES * 60000))
		local n = #S.QUICK_ROTATION
		-- Luau `%` is already non-negative for a positive divisor; +1 for the 1-based array.
		return S.QUICK_ROTATION[slot % n + 1]
	end

	-- Respawn time that never comes (modes without respawn). Finite so it survives JSON.
	S.NEVER_RESPAWN_SECONDS = 1e6
	-- Hit points of each Horta Mãe in Colheita; dealing them all to the enemy base wins.
	S.MOTHER_PLANT_HP = 30000

	-- `objective = nil` (absent) means score comes from knockouts.
	S.MODES = {
		["food-fight"] = {
			id = "food-fight",
			name = "Guerra de Comida",
			description = "O primeiro time a 10 nocautes vence.",
			durationSeconds = 150,
			targetScore = 10,
			overtimeSeconds = 30,
			respawnSeconds = 3,
			layout = "horta",
			objective = nil,
			scoreUnit = "nocautes",
			overtimeText = "PRORROGAÇÃO! Próximo nocaute vence",
		},
		hill = {
			id = "hill",
			name = "Rei da Horta",
			description = "Fique sozinho na zona do centro. 40 s de controle vencem.",
			durationSeconds = 150,
			targetScore = 40,
			overtimeSeconds = 30,
			respawnSeconds = 3,
			layout = "colina",
			objective = "hill",
			scoreUnit = "s",
			overtimeText = "PRORROGAÇÃO! Quem segurar a zona vence",
		},
		compost = {
			id = "compost",
			name = "Caça ao Adubo",
			description = "Leve os sacos de adubo do meio ao seu compostor. 12 entregas vencem.",
			durationSeconds = 150,
			targetScore = 12,
			overtimeSeconds = 30,
			respawnSeconds = 3,
			layout = "composteira",
			objective = "compost",
			scoreUnit = "sacos",
			overtimeText = "PRORROGAÇÃO! Próxima entrega vence",
		},
		melon = {
			id = "melon",
			name = "Melancia de Futebol",
			description = "Empurre a melancia para o gol inimigo com tiros, golpes e o corpo. 3 gols vencem.",
			durationSeconds = 150,
			targetScore = 3,
			overtimeSeconds = 30,
			respawnSeconds = 3,
			layout = "campinho",
			objective = "melon",
			scoreUnit = "gols",
			overtimeText = "GOL DE OURO! Sem gol, vence quem ataca",
		},
		potato = {
			id = "potato",
			name = "Batata Quente",
			description = "Acerte um inimigo para passar a batata-bomba. Ela explode a cada 20 s: vence o time que explodir menos.",
			durationSeconds = 150,
			-- Decided by the clock: the score is how many times the enemy team blew up.
			targetScore = 99,
			overtimeSeconds = 30,
			respawnSeconds = 3,
			layout = "batatal",
			objective = "potato",
			scoreUnit = "explosões",
			overtimeText = "PRORROGAÇÃO! A próxima explosão decide",
		},
		salad = {
			id = "salad",
			name = "Salada Mista",
			description = "Todos contra todos, sem voltar. O trator ara as bordas e a arena encolhe: o último em pé vence.",
			durationSeconds = 150,
			targetScore = 99,
			overtimeSeconds = 0,
			respawnSeconds = S.NEVER_RESPAWN_SECONDS,
			layout = "saladeira",
			objective = "salad",
			scoreUnit = "vivos",
			freeForAll = true,
			hpMultiplier = 1.8,
			overtimeText = "",
		},
		harvest = {
			id = "harvest",
			name = "Colheita",
			description = "Modo MOBA: derrube os espantalhos e a Horta Mãe inimiga, com ondas de Brotinhos marchando pelas trilhas.",
			durationSeconds = 300,
			targetScore = S.MOTHER_PLANT_HP,
			overtimeSeconds = 60,
			respawnSeconds = 5,
			layout = "colheita",
			objective = "harvest",
			scoreUnit = "dano na base",
			overtimeText = "MORTE SÚBITA! O trator está arando a horta",
			chaos = false,
		},
	}

	-- The map a mode is played on (S.LAYOUTS is resolved at call time).
	function S.layoutFor(mode)
		return S.LAYOUTS[S.MODES[mode].layout]
	end

	-- winner / winnerHeroId are nil (JS null) until the match ends.
	function S.createMatch(mode)
		return {
			mode = mode,
			phase = "playing",
			ticksLeft = S.round(S.MODES[mode].durationSeconds * S.TICK_RATE),
			score = { blue = 0, red = 0 },
			winner = nil,
			winnerHeroId = nil,
		}
	end

	local function otherTeam(team)
		return if team == "blue" then "red" else "blue"
	end

	local function finish(world, winner)
		S.endMatch(world, winner, nil)
	end

	-- Applies this tick's events to the score and advances the clock. Runs at the end of `step()`.
	function S.updateMatch(world)
		local match = world.match
		if not match or match.phase == "ended" then
			return
		end
		local mode = S.MODES[match.mode]

		if mode.freeForAll then
			-- The objective ends it when one hero is left; here only the clock: then the healthiest survivor wins.
			match.ticksLeft -= 1
			if match.ticksLeft <= 0 then
				local best = nil
				for _, hero in world.heroes do
					if hero.alive and not S.isUnit(hero.character) and (not best or hero.hp / hero.maxHp > best.hp / best.maxHp) then
						best = hero
					end
				end
				S.endMatch(world, if best then best.team else "draw", if best then best.id else nil)
			end
			return
		end

		-- Objective modes score in updateObjective; only Food Fight counts knockouts.
		for _, event in world.events do
			if event.type ~= "death" or mode.objective then
				continue
			end
			local victim = S.find(world.heroes, function(h)
				return h.id == event.heroId
			end)
			-- Any knockout scores for the other team, even self-inflicted ones (corn overheat).
			if victim and victim.ownerId == 0 then
				local other = otherTeam(victim.team)
				match.score[other] += 1
			end
		end

		local blue, red = match.score.blue, match.score.red
		if blue >= mode.targetScore or red >= mode.targetScore then
			finish(world, if blue > red then "blue" elseif red > blue then "red" else "draw")
			return
		end
		if match.phase == "overtime" and blue ~= red then
			finish(world, if blue > red then "blue" else "red")
			return
		end

		match.ticksLeft -= 1
		if match.ticksLeft > 0 then
			return
		end
		if match.phase == "playing" and blue == red and mode.overtimeSeconds > 0 then
			match.phase = "overtime"
			match.ticksLeft = S.round(mode.overtimeSeconds * S.TICK_RATE)
			table.insert(world.events, { type = "overtime" })
			return
		end
		finish(world, if blue > red then "blue" elseif red > blue then "red" else "draw")
	end

	-- Ends the match now. `heroId` names the winner in free-for-all (nil otherwise).
	function S.endMatch(world, winner, heroId)
		local match = world.match
		if not match or match.phase == "ended" then
			return
		end
		match.phase = "ended"
		match.winner = winner
		match.winnerHeroId = heroId
		match.ticksLeft = 0
		table.insert(world.events, { type = "match-end", winner = winner })
	end

	function S.respawnSecondsFor(world, fallback)
		return if world.match then S.MODES[world.match.mode].respawnSeconds else fallback
	end
end
