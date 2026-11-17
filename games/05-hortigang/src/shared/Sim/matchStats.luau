--!nocheck
-- Port of packages/sim/src/match-stats.ts
-- Who did what in a match, counted from the events of each step (damage, healing, knockouts),
-- for the highlights on the end screen. It only reads the world: the client keeps one per match,
-- and someone who joined halfway only has the numbers from then on.
--
-- The TS class becomes `S.MatchStats.new()` with methods `stats:record(world, event)` and
-- `stats:highlights(playerId)`. The tallies keep their insertion order (JS Map), which picks
-- the winner of ties.
return function(S)
	-- A knockout weighs this much damage when picking the highlight of the match.
	local KNOCKOUT_WEIGHT = 1500
	local MAX_HIGHLIGHTS = 3

	local function heroById(world, id)
		for _, h in world.heroes do
			if h.id == id then
				return h
			end
		end
		return nil
	end

	-- The player hero a deed counts for: what a clone or a turret does is its owner's, and what a
	-- minion, a tower or a creature does is nobody's.
	function S.creditedHero(world, id)
		local hero = heroById(world, id)
		local owner
		if hero and hero.ownerId ~= 0 then
			owner = heroById(world, hero.ownerId)
		else
			owner = hero
		end
		if owner and not S.CHARACTERS[owner.character].unit then
			return owner
		end
		return nil
	end

	local MatchStats = {}
	MatchStats.__index = MatchStats

	function MatchStats.new()
		-- `order` lists hero ids in insertion order (a JS Map iterates that way).
		return setmetatable({ tallies = {}, order = {} }, MatchStats)
	end

	function MatchStats:of(id)
		local tally = self.tallies[id]
		if not tally then
			tally = { damage = 0, healing = 0, knockouts = 0 }
			self.tallies[id] = tally
			table.insert(self.order, id)
		end
		return tally
	end

	function MatchStats:record(world, event)
		if event.type == "hit" then
			local source = S.creditedHero(world, event.sourceId)
			if source and source.id ~= event.targetId then
				local tally = self:of(source.id)
				tally.damage += event.amount
			end
		elseif event.type == "heal" then
			local source = S.creditedHero(world, event.sourceId)
			if source then
				local tally = self:of(source.id)
				tally.healing += event.amount
			end
		elseif event.type == "death" then
			local victim = heroById(world, event.heroId)
			-- Minions, towers, clones and turrets do not count as knockouts.
			if not victim or S.CHARACTERS[victim.character].unit then
				return
			end
			local killer = S.creditedHero(world, event.killerId)
			if killer and killer.id ~= victim.id then
				local tally = self:of(killer.id)
				tally.knockouts += 1
			end
		end
	end

	-- Up to three lines: the highlight of the match, the best healer (or the most damage) and the player.
	-- Each line is `{ kind = "mvp" | "damage" | "healing" | "you", heroId, tally }`.
	function MatchStats:highlights(playerId)
		-- Entries are { id, tally } (TS: [id, tally]).
		local entries = {}
		for _, id in self.order do
			local t = self.tallies[id]
			if t.damage > 0 or t.healing > 0 or t.knockouts > 0 then
				table.insert(entries, { id, t })
			end
		end
		if #entries == 0 then
			return {}
		end
		local function best(score)
			local a = entries[1]
			for i = 2, #entries do
				local b = entries[i]
				if score(b[2]) > score(a[2]) then
					a = b
				end
			end
			return a
		end
		local lines = {}
		local function hasLine(heroId)
			for _, l in lines do
				if l.heroId == heroId then
					return true
				end
			end
			return false
		end
		local function add(kind, entry)
			if not entry or #lines >= MAX_HIGHLIGHTS or hasLine(entry[1]) then
				return
			end
			table.insert(lines, { kind = kind, heroId = entry[1], tally = entry[2] })
		end
		add(
			"mvp",
			best(function(t)
				return t.knockouts * KNOCKOUT_WEIGHT + t.damage + t.healing
			end)
		)
		local healer = best(function(t)
			return t.healing
		end)
		if healer[2].healing > 0 then
			add("healing", healer)
		end
		add(
			"damage",
			best(function(t)
				return t.damage
			end)
		)
		if playerId ~= nil then
			local mine = nil
			for _, e in entries do
				if e[1] == playerId then
					mine = e
					break
				end
			end
			if mine and not hasLine(playerId) then
				-- The player always gets a line: it takes the place of the last one when there are three.
				if #lines >= MAX_HIGHLIGHTS then
					table.remove(lines)
				end
				add("you", mine)
			end
		end
		return lines
	end

	S.MatchStats = MatchStats
end
