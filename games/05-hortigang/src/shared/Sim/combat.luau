--!nocheck
-- Port of packages/sim/src/combat.ts
-- Core combat rules shared by every ability: damage, death, targeting, timers, explosions, zones.
return function(S)
	-- Enemies closer than this always see you, bush or not.
	S.REVEAL_DISTANCE = 2.5
	-- Seconds a hero stays visible after attacking or being hit.
	local REVEAL_SECONDS = 1
	local REVEAL_TICKS = S.round(REVEAL_SECONDS * S.TICK_RATE)
	local REGEN_DELAY_TICKS = S.round(S.REGEN_DELAY_SECONDS * S.TICK_RATE)

	local function findHeroById(world, id)
		for _, h in world.heroes do
			if h.id == id then
				return h
			end
		end
		return nil
	end

	-- Iterates like a JS for-of (by index, re-reading the length), so a list that grows is fully visited.
	local function forOf(list, fn)
		local i = 1
		while i <= #list do
			fn(list[i])
			i += 1
		end
	end

	local respawn -- defined below (not exported in TS)

	-- Can be hit, damaged and pushed.
	function S.isTargetable(hero)
		return hero.alive and hero.form == "normal"
	end

	-- Cooldowns, reload, regen, heat, statuses and respawn. Runs for every hero, dead or alive.
	function S.updateHeroTimers(world, hero)
		if not hero.alive then
			hero.respawnTicks -= 1
			if hero.respawnTicks <= 0 then
				respawn(world, hero)
			end
			return
		end
		local kit = S.KITS[hero.character]
		if hero.attackCooldownTicks > 0 then
			hero.attackCooldownTicks -= 1
		end
		if hero.faceLockTicks > 0 then
			hero.faceLockTicks -= 1
		end
		if hero.dizzyTicks > 0 then
			hero.dizzyTicks -= 1
		end
		if hero.jamTicks > 0 then
			hero.jamTicks -= 1
		end
		if hero.revealTicks > 0 then
			hero.revealTicks -= 1
		end
		if hero.cloakTicks > 0 then
			hero.cloakTicks -= 1
		end
		if hero.status then
			hero.status.ticksLeft -= 1
			if hero.status.ticksLeft <= 0 then
				S.clearStatus(hero)
			end
		end
		if hero.ammo < kit.maxAmmo then
			hero.ammo = math.min(kit.maxAmmo, hero.ammo + S.DT / kit.reloadSeconds)
		end
		hero.ticksSinceCombat += 1
		hero.ticksSinceFire += 1

		if kit.heat and hero.ticksSinceFire > kit.heat.coolDelaySeconds * S.TICK_RATE then
			hero.heat = math.max(0, hero.heat - kit.heat.coolPerSecond * S.DT)
		end

		if hero.form ~= "normal" then
			hero.formTicks -= 1
			if hero.formTicks <= 0 then
				local transform = S.transformOf(hero)
				hero.form = "normal"
				local back = if transform and transform.hpOnReturn ~= nil then transform.hpOnReturn else 1
				hero.hp = math.max(1, S.round(hero.maxHp * back))
				table.insert(world.events, { type = "form", heroId = hero.id, form = "normal" })
				return
			end
		end

		-- Structures and minions do not heal.
		if
			hero.ticksSinceCombat > REGEN_DELAY_TICKS
			and hero.hp < hero.maxHp
			and hero.form == "normal"
			and not S.CHARACTERS[hero.character].unit
		then
			hero.hp = math.min(hero.maxHp, hero.hp + hero.maxHp * S.REGEN_PER_SECOND * S.DT)
		end
	end

	-- The transform this hero's kit can apply (from a dash ability), if any.
	function S.transformOf(hero)
		local kit = S.KITS[hero.character]
		for _, ability in { kit.super, kit.attack } do
			if ability.type == "dash" and ability.transform then
				return ability.transform
			end
		end
		return nil
	end

	function respawn(world, hero)
		hero.alive = true
		hero.respawnTicks = 0
		hero.hp = hero.maxHp
		hero.pos = S.vec2(hero.spawn.x, hero.spawn.y)
		hero.vel = S.vec2()
		hero.ammo = S.KITS[hero.character].maxAmmo
		hero.attackCooldownTicks = 0
		hero.ticksSinceCombat = 0
		hero.dash = nil
		hero.pull = nil
		hero.spinTicks = 0
		hero.dizzyTicks = 0
		hero.cloakTicks = 0
		S.clearStatus(hero)
		hero.form = "normal"
		hero.formTicks = 0
		hero.heat = 0
		hero.jamTicks = 0
		table.insert(world.events, { type = "respawn", heroId = hero.id })
		-- Back on its feet, a bot may still be sore about it.
		local sulk = S.botEmote(world, hero, false)
		if sulk then
			table.insert(world.events, { type = "emote", heroId = hero.id, emote = sulk })
		end
	end

	-- Adds knockback along a unit direction, scaled by how heavy the target is.
	function S.pushHero(hero, nx, ny, strength)
		if not S.isTargetable(hero) or hero.pull then
			return
		end
		local k = strength * S.CHARACTERS[hero.character].knockbackTaken
		hero.vel.x += nx * k
		hero.vel.y += ny * k
	end

	function S.dealDamage(world, target, amount, sourceId, chargesSuper, kind)
		if not S.isTargetable(target) or amount <= 0 then
			return
		end
		local source = findHeroById(world, sourceId)
		-- The super charges by the attack's own damage: a higher level hits harder, not more often.
		-- A shrunk hero hits softer (and charges its super slower).
		local factor = 1
		if source and source.status and source.status.damageFactor ~= nil then
			factor = source.status.damageFactor
		end
		local baseAmount = amount * S.damageMultiplier(world, sourceId) * factor
		amount = baseAmount * S.levelPower(if source then source.level else 1)
		if S.isShielded(world, target) then
			table.insert(world.events, { type = "shielded", targetId = target.id, pos = S.vec2(target.pos.x, target.pos.y) })
			return
		end
		local dealt = math.min(amount, target.hp)
		target.hp -= amount
		target.ticksSinceCombat = 0
		target.revealTicks = REVEAL_TICKS
		table.insert(world.events, {
			type = "hit",
			targetId = target.id,
			sourceId = sourceId,
			amount = amount,
			pos = S.vec2(target.pos.x, target.pos.y),
			kind = kind,
		})

		if source and source ~= target then
			source.ticksSinceCombat = 0
			if chargesSuper then
				source.superCharge = math.min(1, source.superCharge + baseAmount / S.KITS[source.character].superChargeDamage)
			end
		end

		S.onDamaged(world, target, dealt, sourceId)

		if target.hp <= 0 then
			target.hp = 0
			target.alive = false
			local seconds = S.unitRespawnSeconds(target)
			if seconds == nil then
				seconds = S.respawnSecondsFor(world, S.RESPAWN_SECONDS)
			end
			target.respawnTicks = S.round(seconds * S.TICK_RATE)
			target.vel = S.vec2()
			target.dash = nil
			target.pull = nil
			target.spinTicks = 0
			target.deaths += 1
			-- Popping a summoned unit is not a knockout.
			if source and source ~= target and target.ownerId == 0 then
				source.kills += 1
			end
			S.onKnockout(world, target, sourceId)
			table.insert(world.events, {
				type = "death",
				heroId = target.id,
				killerId = sourceId,
				pos = S.vec2(target.pos.x, target.pos.y),
			})
			-- Bots have feelings too (emotes only: nothing in the match changes).
			if target.ownerId == 0 and not S.CHARACTERS[target.character].unit then
				local gloat = if source and source ~= target then S.botEmote(world, source, true) else nil
				if gloat then
					table.insert(world.events, { type = "emote", heroId = source.id, emote = gloat })
				end
			end
		end
	end

	-- Gives life back to `target` (never above its maximum; not to units or transformed heroes).
	-- With `chargesSuper`, healing someone else fills the healer's super like damage would.
	-- Returns what was actually restored.
	function S.healHero(world, target, amount, sourceId, chargesSuper)
		if not S.isTargetable(target) or S.CHARACTERS[target.character].unit or amount <= 0 then
			return 0
		end
		local healed = math.min(amount, target.maxHp - target.hp)
		if healed <= 0 then
			return 0
		end
		target.hp += healed
		table.insert(world.events, {
			type = "heal",
			targetId = target.id,
			sourceId = sourceId,
			amount = healed,
			pos = S.vec2(target.pos.x, target.pos.y),
		})
		local source = findHeroById(world, sourceId)
		if chargesSuper and source and source ~= target then
			source.superCharge = math.min(1, source.superCharge + healed / S.KITS[source.character].superChargeDamage)
		end
		return healed
	end

	-- Area damage around `at` to everyone not on `side` (use -1 to hit everybody), pushing them outward.
	-- `fallbackDir` is used for targets exactly at the center.
	function S.explodeAt(world, at, explosion, side, ownerId, chargesSuper, kind, fallbackDir)
		fallbackDir = fallbackDir or S.vec2(1, 0)
		table.insert(world.events, { type = "explosion", kind = kind, pos = S.vec2(at.x, at.y), radius = explosion.radius })
		local owner = findHeroById(world, ownerId)
		S.pushBallFrom(world, at, explosion.radius, 6 + explosion.knockback, if owner then owner.team else nil)
		forOf(world.heroes, function(hero)
			if not S.isTargetable(hero) then
				return
			end
			local dx = hero.pos.x - at.x
			local dy = hero.pos.y - at.y
			local d = S.hypot(dx, dy)
			local near = d <= explosion.radius + hero.radius
			local nx = if d > 1e-6 then dx / d else fallbackDir.x
			local ny = if d > 1e-6 then dy / d else fallbackDir.y
			if hero.side == side then
				-- A healing blast gives life back to the thrower's allies caught in it (not to the thrower),
				-- and a "broken" one shoves them around without hurting them.
				if hero.id == ownerId or not near then
					return
				end
				local heal = explosion.heal
				if heal and heal ~= 0 then
					S.healHero(world, hero, heal, ownerId, chargesSuper)
				end
				local allyKnockback = explosion.allyKnockback
				if allyKnockback and allyKnockback ~= 0 then
					S.pushHero(hero, nx, ny, allyKnockback)
				end
				return
			end
			if not near then
				return
			end
			S.pushHero(hero, nx, ny, explosion.knockback)
			S.dealDamage(world, hero, explosion.damage, ownerId, chargesSuper, kind)
		end)
	end

	-- Puts `spec` on `target` for its duration, replacing whatever was there, except a status of another
	-- kind with more time left (a quick soak does not wash a shrink away). Structures are immune.
	function S.applyStatus(target, spec)
		local stats = S.CHARACTERS[target.character]
		if not target.alive or (stats.unit and stats.unit.static) then
			return
		end
		local ticks = S.round(spec.seconds * S.TICK_RATE)
		if target.status and target.status.kind ~= spec.kind and target.status.ticksLeft > ticks then
			return
		end
		target.status = {
			kind = spec.kind,
			ticksLeft = ticks,
			damageFactor = spec.damageFactor,
			scale = spec.scale,
			speedFactor = spec.speedFactor,
		}
		target.radius = stats.radius * spec.scale
	end

	-- Ends the hero's status: back to its own size.
	function S.clearStatus(hero)
		hero.status = nil
		hero.radius = S.CHARACTERS[hero.character].radius
	end

	-- Leaves a lingering zone at `at`, owned by whoever made it.
	-- `owner` = { ownerId, team, side }.
	function S.spawnZone(world, spec, owner, at)
		local ticks = S.round(spec.durationSeconds * S.TICK_RATE)
		local id = world.nextId
		world.nextId += 1
		table.insert(world.zones, {
			id = id,
			kind = spec.kind,
			ownerId = owner.ownerId,
			team = owner.team,
			side = owner.side,
			pos = S.vec2(at.x, at.y),
			radius = spec.radius,
			slow = spec.slow,
			damagePerSecond = if spec.damagePerSecond ~= nil then spec.damagePerSecond else 0,
			healPerSecond = if spec.healPerSecond ~= nil then spec.healPerSecond else 0,
			slowsAllies = if spec.slowsAllies ~= nil then spec.slowsAllies else false,
			ticksLeft = ticks,
			totalTicks = ticks,
		})
	end

	-- In cover: inside a bush, inside a broccoli forest planted by your own team, or cloaked.
	function S.inCover(world, hero)
		if hero.cloakTicks > 0 then
			return true
		end
		if S.bushAt(world.bushes, hero.pos) then
			return true
		end
		for _, z in world.zones do
			if
				z.kind == "broccoli-forest"
				and z.side == hero.side
				and S.hypot(hero.pos.x - z.pos.x, hero.pos.y - z.pos.y) <= z.radius
			then
				return true
			end
		end
		return false
	end

	-- Whether `hero` is invisible to the `viewer` side: in cover, not revealed, and no viewer ally close by.
	function S.isHiddenFrom(world, hero, viewer)
		if hero.side == viewer or hero.revealTicks > 0 or not S.inCover(world, hero) then
			return false
		end
		for _, h in world.heroes do
			if h.alive and h.side == viewer and S.hypot(h.pos.x - hero.pos.x, h.pos.y - hero.pos.y) <= S.REVEAL_DISTANCE then
				return false
			end
		end
		return true
	end

	-- Living, targetable, visible enemy closest to `hero` within `maxDistance`.
	function S.nearestEnemy(world, hero, maxDistance)
		return S.nearestTarget(world, hero.pos, function(h)
			return S.isFoe(world, h, hero.side) and not S.isHiddenFrom(world, h, hero.side) and not S.isShielded(world, h)
		end, maxDistance)
	end

	-- Whether AI on `side` should go after `other`: anyone on another side, except jungle creatures,
	-- which are left alone unless they are fighting someone on `side`.
	function S.isFoe(world, other, side)
		if other.side == side then
			return false
		end
		if other.side ~= S.NEUTRAL_SIDE then
			return true
		end
		-- `aggroId` 0 means none (falsy in JS).
		local target = if other.aggroId and other.aggroId ~= 0 then findHeroById(world, other.aggroId) else nil
		return target ~= nil and target.side == side
	end

	function S.nearestTarget(world, from, filter, maxDistance)
		local best = nil
		local bestDist = if maxDistance ~= nil then maxDistance else math.huge
		for _, other in world.heroes do
			if not S.isTargetable(other) or not filter(other) then
				continue
			end
			local d = S.hypot(other.pos.x - from.x, other.pos.y - from.y)
			if d <= bestDist then
				best = other
				bestDist = d
			end
		end
		return best
	end

	-- Where the hero is aiming: explicit aim offset if given, else the nearest
	-- enemy within range, else straight ahead at full range. Returns { dir, distance }.
	function S.resolveAim(world, hero, range)
		local aimLen = S.length(hero.input.aim)
		if aimLen > 0 then
			return { dir = S.vec2(hero.input.aim.x / aimLen, hero.input.aim.y / aimLen), distance = aimLen }
		end
		local target = S.nearestEnemy(world, hero, range)
		if target then
			local dx = target.pos.x - hero.pos.x
			local dy = target.pos.y - hero.pos.y
			local d = S.hypot(dx, dy)
			if d > 0 then
				return { dir = S.vec2(dx / d, dy / d), distance = d }
			end
		end
		return { dir = S.vec2(math.cos(hero.facing), math.sin(hero.facing)), distance = range }
	end

	local function zonePulseTicks()
		return S.round(S.ZONE_PULSE_SECONDS * S.TICK_RATE)
	end

	-- Whether `hero` is standing in this zone.
	function S.inZone(zone, hero)
		return S.hypot(hero.pos.x - zone.pos.x, hero.pos.y - zone.pos.y) <= zone.radius + hero.radius * 0.5
	end

	local ZONE_EFFECT = { ["pepper-fire"] = "pepper-fire", ["sprinkler-rain"] = "sprinkler-rain" }

	function S.updateZones(world)
		local pulse = zonePulseTicks()
		forOf(world.zones, function(zone)
			zone.ticksLeft -= 1
			-- Burning zones hurt enemies inside in pulses, and healing ones give their own side life back
			-- (the owner too). Neither recharges the super.
			local age = zone.totalTicks - zone.ticksLeft
			if (zone.damagePerSecond <= 0 and zone.healPerSecond <= 0) or S.jsmod(age, pulse) ~= 0 then
				return
			end
			forOf(world.heroes, function(hero)
				if not S.isTargetable(hero) or not S.inZone(zone, hero) then
					return
				end
				if hero.side == zone.side then
					if zone.healPerSecond > 0 then
						S.healHero(world, hero, zone.healPerSecond * S.ZONE_PULSE_SECONDS, zone.ownerId, false)
					end
				elseif zone.damagePerSecond > 0 then
					S.dealDamage(
						world,
						hero,
						zone.damagePerSecond * S.ZONE_PULSE_SECONDS,
						zone.ownerId,
						false,
						ZONE_EFFECT[zone.kind] or "generic"
					)
				end
			end)
		end)
		world.zones = S.filter(world.zones, function(z)
			return z.ticksLeft > 0
		end)
	end

	-- Move speed multiplier from enemy zones (and "broken" zones that slow their own side too) and enemy
	-- sauce puddles. Overlapping slows do not stack.
	function S.speedMultiplier(world, hero)
		local multiplier = 1
		for _, zone in world.zones do
			if zone.side == hero.side and not zone.slowsAllies then
				continue
			end
			local d = S.hypot(hero.pos.x - zone.pos.x, hero.pos.y - zone.pos.y)
			if d <= zone.radius then
				multiplier = math.min(multiplier, 1 - zone.slow)
			end
		end
		for _, other in world.heroes do
			if not other.alive or other.form ~= "sauce" or other.side == hero.side then
				continue
			end
			local transform = S.transformOf(other)
			if not transform then
				continue
			end
			local d = S.hypot(hero.pos.x - other.pos.x, hero.pos.y - other.pos.y)
			if d <= transform.slowRadius + hero.radius then
				multiplier = math.min(multiplier, 1 - transform.slow)
			end
		end
		return multiplier
	end

	-- Ticks a dash ability lasts for a given distance.
	function S.dashTicks(ability, distance)
		return math.max(1, math.ceil((distance / ability.speed) * S.TICK_RATE))
	end

	-- Earliest fraction t in [0, 1] along segment a->b where it comes within `r` of
	-- `center`, or nil if it never does.
	function S.segmentCircleHit(a, b, center, r)
		local dx = b.x - a.x
		local dy = b.y - a.y
		local fx = a.x - center.x
		local fy = a.y - center.y
		local c = fx * fx + fy * fy - r * r
		if c <= 0 then
			return 0 -- Starts inside.
		end
		local aa = dx * dx + dy * dy
		if aa == 0 then
			return nil
		end
		local bb = 2 * (fx * dx + fy * dy)
		local disc = bb * bb - 4 * aa * c
		if disc < 0 then
			return nil
		end
		local t = (-bb - math.sqrt(disc)) / (2 * aa)
		return if t >= 0 and t <= 1 then t else nil
	end
end
