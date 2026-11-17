--!nocheck
-- Port of packages/sim/src/summon.ts
-- Units that heroes summon (the ET Clonador's clone): on the owner's side, run by their own AI
-- (bots), gone after a while. They are heroes for the sim, but never score, hold objectives
-- or count as knockouts.
return function(S)
	-- Math.round(NEVER_RESPAWN_SECONDS * TICK_RATE); computed lazily since it reads match.luau.
	local function neverTicks()
		return S.round(S.NEVER_RESPAWN_SECONDS * S.TICK_RATE)
	end
	-- A fallen summon stays this long, so its knockout effect can play.
	local CLEANUP_TICKS = 15

	-- Whether `hero` was summoned by someone.
	function S.isSummon(hero)
		return hero.ownerId ~= 0
	end

	-- The ability that summoned this unit, from its owner's kit.
	local function summonAbilityOf(world, unit)
		local owner = nil
		for _, h in world.heroes do
			if h.id == unit.ownerId then
				owner = h
				break
			end
		end
		if not owner then
			return nil
		end
		local kit = S.KITS[owner.character]
		for _, a in { kit.super, kit.attack } do
			if a.type == "summon" and a.unit == unit.character then
				return a
			end
		end
		return nil
	end

	local function blast(world, unit)
		local ability = summonAbilityOf(world, unit)
		local explosion = ability and ability.deathExplosion
		if explosion then
			S.explodeAt(world, unit.pos, explosion, unit.side, unit.ownerId, false, explosion.kind, S.vec2(1, 0))
		end
	end

	-- Time is up (or a new one took its place): the unit goes away with its blast.
	local function popSummon(world, unit)
		unit.alive = false
		unit.hp = 0
		unit.lifeTicks = 0
		unit.respawnTicks = neverTicks()
		unit.vel = S.vec2()
		table.insert(world.events, { type = "death", heroId = unit.id, killerId = 0, pos = S.vec2(unit.pos.x, unit.pos.y) })
		blast(world, unit)
	end

	-- Puts the unit of `ability` on the field, `distance` away from `owner` toward `dir`. The previous one pops.
	function S.summonUnit(world, owner, ability, dir, distance)
		local heroes = world.heroes
		local i = 1
		while i <= #heroes do
			local old = heroes[i]
			if old.alive and old.ownerId == owner.id and old.character == ability.unit then
				popSummon(world, old)
			end
			i += 1
		end
		local pos = S.vec2(owner.pos.x + dir.x * distance, owner.pos.y + dir.y * distance)
		local unit = S.spawnHero(world, ability.unit, owner.team, pos, {
			bot = true,
			owner = owner,
			lifeTicks = math.max(1, S.round(ability.lifeSeconds * S.TICK_RATE)),
		})
		unit.facing = owner.facing
		table.insert(world.events, { type = "explosion", kind = ability.kind, pos = S.vec2(pos.x, pos.y), radius = 1 })
		return unit
	end

	function S.updateSummons(world)
		local never = neverTicks()
		local fallen = false
		local heroes = world.heroes
		local i = 1
		while i <= #heroes do
			local hero = heroes[i]
			i += 1
			if not S.isSummon(hero) then
				continue
			end
			if hero.alive then
				if hero.lifeTicks > 0 then
					hero.lifeTicks -= 1
					if hero.lifeTicks == 0 then
						popSummon(world, hero)
					end
				end
			elseif hero.lifeTicks > 0 then
				-- Knocked out before its time: it still blows up.
				hero.lifeTicks = 0
				blast(world, hero)
			elseif never - hero.respawnTicks > CLEANUP_TICKS then
				fallen = true
			end
		end
		if fallen then
			world.heroes = S.filter(world.heroes, function(h)
				return not S.isSummon(h) or h.alive or never - h.respawnTicks <= CLEANUP_TICKS
			end)
		end
	end
end
