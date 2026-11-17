--!nocheck
-- Port of packages/sim/src/potato.ts
-- Batata Quente (design doc 6.3): a potato-bomb sits on one hero. Hitting an
-- enemy passes it to them. Every 20 s it explodes on whoever holds it, hurting
-- everyone around (both teams) and knocking the holder out. The team that blew
-- up fewer times wins; the score shown is how many times the *enemy* blew up.
return function(S)
	S.POTATO_FUSE_SECONDS = 20
	-- A new potato appears this long after one explodes (and at the start).
	S.POTATO_ASSIGN_SECONDS = 3
	-- The new holder cannot hit it back right away.
	S.POTATO_PASS_LOCK_SECONDS = 1
	-- The holder runs a bit faster, to chase someone to pass it to.
	S.POTATO_HOLDER_SPEED = 1.15
	S.POTATO_EXPLOSION = { radius = 3, damage = 1800, knockback = 9 }

	local function otherTeam(team)
		return if team == "blue" then "red" else "blue"
	end

	-- holderId is nil (JS null) while a new potato is on its way.
	function S.createPotato()
		return {
			kind = "potato",
			holderId = nil,
			fuseTicks = 0,
			passLockTicks = 0,
			assignTicks = S.round(S.POTATO_ASSIGN_SECONDS * S.TICK_RATE),
			explosions = { blue = 0, red = 0 },
		}
	end

	local function canHold(hero)
		return hero.alive and hero.form == "normal" and not S.isUnit(hero.character)
	end

	function S.updatePotato(world, potato)
		if potato.holderId == nil then
			potato.assignTicks -= 1
			if potato.assignTicks > 0 then
				return
			end
			local candidates = S.filter(world.heroes, canHold)
			if #candidates == 0 then
				return
			end
			local r = S.nextRandom(world.rngState)
			world.rngState = r.state
			-- +1: Luau arrays are 1-based.
			local holder = candidates[math.floor(r.value * #candidates) + 1]
			potato.holderId = holder.id
			potato.fuseTicks = S.round(S.POTATO_FUSE_SECONDS * S.TICK_RATE)
			potato.passLockTicks = 0
			table.insert(world.events, { type = "potato-new", heroId = holder.id })
			return
		end

		local holder = S.find(world.heroes, function(h)
			return h.id == potato.holderId
		end)
		if not holder or not holder.alive then
			-- Holder left the match (online): start over.
			potato.holderId = nil
			potato.assignTicks = S.round(S.POTATO_ASSIGN_SECONDS * S.TICK_RATE)
			return
		end
		if potato.passLockTicks > 0 then
			potato.passLockTicks -= 1
		end
		potato.fuseTicks -= 1
		if potato.fuseTicks > 0 then
			return
		end

		-- BOOM.
		local pos = S.vec2(holder.pos.x, holder.pos.y)
		potato.explosions[holder.team] += 1
		if world.match then
			local other = otherTeam(holder.team)
			world.match.score[other] += 1
		end
		potato.holderId = nil
		potato.assignTicks = S.round(S.POTATO_ASSIGN_SECONDS * S.TICK_RATE)
		table.insert(world.events, { type = "potato-boom", heroId = holder.id, team = holder.team, pos = pos })
		-- No hiding from it: a Tomato in sauce form is pulled back to normal to take the blast.
		if holder.form ~= "normal" then
			holder.form = "normal"
			holder.formTicks = 0
			table.insert(world.events, { type = "form", heroId = holder.id, form = "normal" })
		end
		-- Side -1: the blast hits everyone, teammates included.
		S.explodeAt(world, pos, S.POTATO_EXPLOSION, -1, holder.id, false, "potato-boom")
		if holder.alive then
			S.dealDamage(world, holder, holder.hp + 1, holder.id, false, "potato-boom")
		end
	end

	-- Hitting an enemy while holding the potato hands it over.
	function S.onPotatoDamaged(world, potato, target, sourceId)
		if sourceId ~= potato.holderId or potato.passLockTicks > 0 then
			return
		end
		local source = S.find(world.heroes, function(h)
			return h.id == sourceId
		end)
		-- A finishing blow does not hand it over (the victim drops it right away anyway).
		if not source or source.side == target.side or not canHold(target) or target.hp <= 0 then
			return
		end
		potato.holderId = target.id
		potato.passLockTicks = S.round(S.POTATO_PASS_LOCK_SECONDS * S.TICK_RATE)
		table.insert(world.events, { type = "potato-pass", fromId = source.id, toId = target.id })
	end

	-- A knocked-out holder drops it on whoever is closest (any team).
	function S.onPotatoKnockout(world, potato, hero)
		if potato.holderId ~= hero.id then
			return
		end
		local nextHero = nil
		local best = math.huge
		for _, other in world.heroes do
			if other == hero or not canHold(other) then
				continue
			end
			local d = S.hypot(other.pos.x - hero.pos.x, other.pos.y - hero.pos.y)
			if d < best then
				best = d
				nextHero = other
			end
		end
		if not nextHero then
			potato.holderId = nil
			potato.assignTicks = S.round(S.POTATO_ASSIGN_SECONDS * S.TICK_RATE)
			return
		end
		potato.holderId = nextHero.id
		potato.passLockTicks = S.round(S.POTATO_PASS_LOCK_SECONDS * S.TICK_RATE)
		table.insert(world.events, { type = "potato-pass", fromId = hero.id, toId = nextHero.id })
	end

	function S.potatoSpeed(potato, hero)
		return if potato.holderId == hero.id then S.POTATO_HOLDER_SPEED else 1
	end
end
