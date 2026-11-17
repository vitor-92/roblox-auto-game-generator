--!nocheck
-- Port of packages/sim/src/harvest.ts
-- Colheita (design doc 6.3, the shelved MOBA): each team has a Horta Mãe (base)
-- and two Espantalhos (towers, one per lane). Waves of Brotinhos (minions) walk
-- both lanes toward the enemy base. The base only takes damage once both of its
-- scarecrows have fallen (or in sudden death, when every shield drops). Destroying
-- the enemy base wins; at the end of the clock the team that dealt more damage to
-- the enemy base wins (the score); a tie goes to sudden death, where the tractor
-- plows the field from the edges.
--
-- Units are heroes for the sim (they take damage, fire and block like heroes)
-- driven by their own AI in bots, and never respawn.
--
-- Jungle (design doc 6.5): between the lanes live creatures of no team. Worms
-- and crows give compost (heal and super charge) to whoever takes them down;
-- the Slug Queen in the middle gives the team that defeats her a blessing
-- (more damage for a while). Creatures fight back only whoever hits them, and
-- go home to heal if they are pulled too far. Cleared camps come back later.
--
-- Lane indices (`hero.lane`, the `lane` argument) keep their TS 0-based values.
return function(S)
	S.FIRST_WAVE_SECONDS = 4
	S.WAVE_SECONDS = 25
	S.SPROUTS_PER_LANE = 3
	-- Sudden death: the tractor closes in from this radius to this one over this long.
	local SUDDEN_DEATH_PLOW = { startRadius = 30, endRadius = 7, seconds = 50 }
	-- Dead units are removed from the world after this long (time for the knockout effect).
	local UNIT_CLEANUP_TICKS = 15
	local function neverTicks()
		return S.round(S.NEVER_RESPAWN_SECONDS * S.TICK_RATE)
	end

	-- Creatures per camp; the Queen is alone.
	local CAMP_SIZE = { worm = 2, crow = 2, ["slug-queen"] = 1 }
	-- When each camp first appears, and how long a cleared camp takes to come back.
	local CAMP_FIRST_SECONDS = { worm = 0, crow = 0, ["slug-queen"] = 45 }
	local CAMP_RESPAWN_SECONDS = { worm = 40, crow = 40, ["slug-queen"] = 90 }
	-- A creature drops the fight when it or its target gets this far from its home.
	S.JUNGLE_LEASH = 6
	-- Resting creatures heal this fraction of their max HP per second.
	local JUNGLE_REGEN_PER_SECOND = 0.15
	-- Compost from a worm or crow: heal and super charge for the hero who took it down.
	S.COMPOST_HEAL = 900
	S.COMPOST_SUPER = 0.25
	-- The Slug Queen's blessing: the team deals this much more damage for this long.
	S.BLESSING_DAMAGE = 1.25
	S.BLESSING_SECONDS = 60

	local TEAMS = { "blue", "red" }

	local function otherTeam(team)
		return if team == "blue" then "red" else "blue"
	end

	local function copy(p)
		return S.vec2(p.x, p.y)
	end

	-- plow and blessing are nil (JS null) until they happen.
	function S.createHarvest(layout)
		local h = layout.harvest
		if h == nil then
			h = {
				bases = { blue = S.vec2(0, layout.height / 2 - 2.7), red = S.vec2(0, -layout.height / 2 + 2.7) },
				towers = { blue = {}, red = {} },
				lanes = { { S.vec2(0, layout.height / 2 - 4), S.vec2(0, -layout.height / 2 + 2.7) } },
			}
		end
		return {
			kind = "harvest",
			lanes = S.map(h.lanes, function(lane)
				return S.map(lane, copy)
			end),
			bases = { blue = copy(h.bases.blue), red = copy(h.bases.red) },
			towers = { blue = S.map(h.towers.blue, copy), red = S.map(h.towers.red, copy) },
			waveTicks = S.round(S.FIRST_WAVE_SECONDS * S.TICK_RATE),
			wave = 0,
			plow = nil,
			camps = S.map(h.camps or {}, function(c)
				return {
					kind = c.kind,
					pos = copy(c.pos),
					ids = {},
					spawnTicks = S.round(CAMP_FIRST_SECONDS[c.kind] * S.TICK_RATE),
				}
			end),
			blessing = nil,
		}
	end

	-- Places both bases and all scarecrows. Called once when the world is created.
	function S.spawnStructures(world, harvest)
		for _, team in TEAMS do
			local base = S.spawnHero(world, "mother-plant", team, harvest.bases[team], { bot = true })
			base.hp = S.MOTHER_PLANT_HP
			base.maxHp = S.MOTHER_PLANT_HP
			for _, pos in harvest.towers[team] do
				S.spawnHero(world, "scarecrow", team, pos, { bot = true })
			end
		end
	end

	-- The path minions of `team` follow in `lane` (0-based), from their base to the enemy base.
	function S.lanePath(harvest, team, lane)
		local path = harvest.lanes[lane + 1] -- +1: Luau arrays are 1-based
		if path == nil then
			path = harvest.lanes[1]
		end
		if team == "blue" then
			return path
		end
		return S.map(path, function(p)
			return S.vec2(-p.x, -p.y)
		end)
	end

	local function structureHealth(world, team)
		local hp = 0
		local max = 0
		for _, h in world.heroes do
			local unit = S.CHARACTERS[h.character].unit
			if h.team ~= team or not (unit and unit.static) then
				continue
			end
			hp += if h.alive then h.hp else 0
			max += h.maxHp
		end
		return if max > 0 then hp / max else 0
	end

	local function spawnCamp(world, camp)
		local size = CAMP_SIZE[camp.kind]
		camp.ids = {}
		for i = 0, size - 1 do
			local offset = (i - (size - 1) / 2) * 1.6
			-- Team is meaningless for creatures (their side is neutral); 'red' just fills the field.
			local creature = S.spawnHero(world, camp.kind, "red", S.vec2(camp.pos.x + offset, camp.pos.y), { bot = true })
			table.insert(camp.ids, creature.id)
		end
	end

	-- Camps (re)spawn when due, resting creatures heal, and the blessing runs out.
	local function updateJungle(world, harvest)
		if harvest.blessing then
			harvest.blessing.ticksLeft -= 1
			if harvest.blessing.ticksLeft <= 0 then
				harvest.blessing = nil
			end
		end
		for _, camp in harvest.camps do
			local alive = S.filter(camp.ids, function(id)
				return S.some(world.heroes, function(h)
					return h.id == id and h.alive
				end)
			end)
			if #alive > 0 then
				camp.ids = alive
				continue
			end
			if #camp.ids > 0 then
				-- Just cleared: come back later.
				camp.ids = {}
				camp.spawnTicks = S.round(CAMP_RESPAWN_SECONDS[camp.kind] * S.TICK_RATE)
			end
			-- `camp.spawnTicks-- > 0`: compare the old value, then decrement.
			local ticks = camp.spawnTicks
			camp.spawnTicks = ticks - 1
			if ticks > 0 then
				continue
			end
			spawnCamp(world, camp)
		end
		for _, hero in world.heroes do
			if hero.side ~= S.NEUTRAL_SIDE or not hero.alive or hero.aggroId ~= 0 or hero.hp >= hero.maxHp then
				continue
			end
			hero.hp = math.min(hero.maxHp, hero.hp + (hero.maxHp * JUNGLE_REGEN_PER_SECOND) / S.TICK_RATE)
		end
	end

	function S.updateHarvest(world, harvest)
		updateJungle(world, harvest)
		harvest.waveTicks -= 1
		if harvest.waveTicks <= 0 then
			harvest.waveTicks = S.round(S.WAVE_SECONDS * S.TICK_RATE)
			harvest.wave += 1
			for _, team in TEAMS do
				for laneIndex = 1, #harvest.lanes do
					local lane = laneIndex - 1 -- TS 0-based lane index (stored on the sprout)
					local start = S.lanePath(harvest, team, lane)[1]
					for i = 0, S.SPROUTS_PER_LANE - 1 do
						-- A little column, so they do not spawn stacked.
						local offset = (i - (S.SPROUTS_PER_LANE - 1) / 2) * 1
						local sprout = S.spawnHero(world, "sprout", team, S.vec2(start.x + offset, start.y), { bot = true })
						sprout.lane = lane
						sprout.waypoint = 1
					end
				end
			end
			table.insert(world.events, { type = "wave", wave = harvest.wave })
		end

		-- Sudden death: the tractor plows the edges until a base takes damage.
		if world.match and world.match.phase == "overtime" and not harvest.plow then
			local p = SUDDEN_DEATH_PLOW
			harvest.plow = S.createPlow(S.vec2(), p.startRadius, p.endRadius, 0, p.seconds)
		end
		if harvest.plow then
			S.advancePlow(world, harvest.plow)
		end

		-- Sudden death about to run out still tied: the team whose structures stand stronger wins.
		local match = world.match
		if match and match.phase == "overtime" and match.ticksLeft <= 1 and match.score.blue == match.score.red then
			local blue = structureHealth(world, "blue")
			local red = structureHealth(world, "red")
			if math.abs(blue - red) > 1e-9 then
				S.endMatch(world, if blue > red then "blue" else "red", nil)
			end
		end

		-- Fallen units leave the world (after their knockout effect had time to play).
		local NEVER_TICKS = neverTicks()
		if
			S.some(world.heroes, function(h)
				return not h.alive and S.isUnit(h.character) and NEVER_TICKS - h.respawnTicks > UNIT_CLEANUP_TICKS
			end)
		then
			world.heroes = S.filter(world.heroes, function(h)
				return h.alive or not S.isUnit(h.character) or NEVER_TICKS - h.respawnTicks <= UNIT_CLEANUP_TICKS
			end)
		end
	end

	local function standingScarecrows(world, team)
		local n = 0
		for _, h in world.heroes do
			if h.character == "scarecrow" and h.team == team and h.alive then
				n += 1
			end
		end
		return n
	end

	-- The Horta Mãe is untouchable while any of its scarecrows stands (shields drop in sudden death).
	function S.harvestShielded(world, target)
		if target.character ~= "mother-plant" or (world.match and world.match.phase == "overtime") then
			return false
		end
		return standingScarecrows(world, target.team) > 0
	end

	-- Damage to a base is the score; a hit creature turns on whoever hit it.
	function S.onHarvestDamaged(world, target, dealt, sourceId)
		if target.side == S.NEUTRAL_SIDE then
			local source = S.find(world.heroes, function(h)
				return h.id == sourceId
			end)
			-- Creatures turn on heroes and minions, never on a tower or base far away. The whole camp joins in.
			if not source or source.side == S.NEUTRAL_SIDE then
				return
			end
			local sourceUnit = S.CHARACTERS[source.character].unit
			if sourceUnit and sourceUnit.static then
				return
			end
			target.aggroId = source.id
			local camp = nil
			if world.objective and world.objective.kind == "harvest" then
				camp = S.find(world.objective.camps, function(c)
					return table.find(c.ids, target.id) ~= nil
				end)
			end
			for _, id in (if camp then camp.ids else {}) do
				local mate = S.find(world.heroes, function(h)
					return h.id == id
				end)
				if mate and mate.alive and mate.aggroId == 0 then
					mate.aggroId = source.id
				end
			end
			return
		end
		if target.character ~= "mother-plant" or not world.match then
			return
		end
		local other = otherTeam(target.team)
		world.match.score[other] += S.round(dealt)
	end

	function S.onHarvestKnockout(world, harvest, hero, sourceId)
		if hero.character == "mother-plant" then
			S.endMatch(world, otherTeam(hero.team), nil)
		end
		if not S.isNeutral(hero.character) then
			return
		end
		local killer = S.find(world.heroes, function(h)
			return h.id == sourceId and h.side ~= S.NEUTRAL_SIDE
		end)
		if not killer then
			return
		end
		local pos = S.vec2(hero.pos.x, hero.pos.y)
		if hero.character == "slug-queen" then
			harvest.blessing = { team = killer.team, ticksLeft = S.round(S.BLESSING_SECONDS * S.TICK_RATE) }
			table.insert(world.events, {
				type = "jungle-reward",
				reward = "blessing",
				heroId = killer.id,
				team = killer.team,
				pos = pos,
			})
		elseif not S.isUnit(killer.character) then
			-- Compost: only heroes pick it up (a minion that lands the last bite gets nothing).
			killer.hp = math.min(killer.maxHp, killer.hp + S.COMPOST_HEAL)
			killer.superCharge = math.min(1, killer.superCharge + S.COMPOST_SUPER)
			table.insert(world.events, {
				type = "jungle-reward",
				reward = "compost",
				heroId = killer.id,
				team = killer.team,
				pos = pos,
			})
		end
	end

	-- Hits by the blessed team (heroes and their units) deal more damage.
	function S.harvestDamageMultiplier(world, harvest, sourceId)
		if not harvest.blessing or sourceId == 0 then
			return 1
		end
		local source = S.find(world.heroes, function(h)
			return h.id == sourceId
		end)
		return if source and source.side ~= S.NEUTRAL_SIDE and source.team == harvest.blessing.team
			then S.BLESSING_DAMAGE
			else 1
	end

	-- Units never come back (nil for regular heroes, like JS null).
	function S.unitRespawnSeconds(hero)
		return if S.CHARACTERS[hero.character].unit then S.NEVER_RESPAWN_SECONDS else nil
	end
end
