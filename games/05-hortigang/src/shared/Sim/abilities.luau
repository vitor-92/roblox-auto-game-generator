--!nocheck
-- Port of packages/sim/src/abilities.ts
-- Using abilities (projectile, melee, dash, spin) and the movement states they cause.
return function(S)
	local TICK_RATE = S.TICK_RATE
	local DT = S.DT

	local FACE_LOCK_TICKS = S.round(S.FACE_LOCK_SECONDS * TICK_RATE)
	-- Attacking gives away your position for this long.
	local REVEAL_TICKS = TICK_RATE
	-- A carried enemy is dropped once it is this much farther than touching distance from the hero.
	local CARRY_SLACK = 0.6
	-- Spin damage is applied in pulses this many ticks apart, not every tick.
	local SPIN_DAMAGE_INTERVAL_TICKS = 6

	-- JS truthiness for optional numeric fields (`if (x)`: undefined and 0 are falsy).
	local function truthyNum(x)
		return x ~= nil and x ~= 0
	end

	-- Busy with something that blocks attacking: dashing, being pulled, spinning, or transformed.
	local function isBusy(hero)
		return hero.dash ~= nil or hero.pull ~= nil or hero.spinTicks > 0 or hero.form ~= "normal"
	end

	local swing, addHeat, useAbility, updatePull, updateDash, carryAlong, endDash, spinTick, swallowProjectiles

	-- Fires the super or basic attack if the hero's input asks for it and it is ready.
	function S.handleAttacks(world, hero)
		if not hero.alive or isBusy(hero) then
			return
		end
		local kit = S.KITS[hero.character]
		if hero.input.super and hero.superCharge >= 1 then
			hero.superCharge = 0
			table.insert(world.events, { type = "fire", heroId = hero.id, ability = "super" })
			useAbility(world, hero, kit.super, "super")
			return
		end
		if hero.input.attack and hero.ammo >= 1 and hero.attackCooldownTicks == 0 and hero.jamTicks == 0 then
			hero.ammo -= 1
			hero.attackCooldownTicks = S.round(kit.fireIntervalSeconds * TICK_RATE)
			hero.ticksSinceFire = 0
			table.insert(world.events, { type = "fire", heroId = hero.id, ability = "attack" })
			useAbility(world, hero, kit.attack, "attack")
			addHeat(world, hero)
		end
	end

	function useAbility(world, hero, ability, slot)
		local aim = S.resolveAim(world, hero, S.abilityRange(ability))
		local angle = math.atan2(aim.dir.y, aim.dir.x)
		hero.facing = angle
		hero.faceLockTicks = FACE_LOCK_TICKS
		hero.ticksSinceCombat = 0
		hero.revealTicks = math.max(hero.revealTicks, REVEAL_TICKS)
		local chargesSuper = slot == "attack"

		local t = ability.type
		if t == "projectile" then
			S.fireProjectiles(world, hero, ability, aim, chargesSuper)
			hero.vel.x -= aim.dir.x * ability.recoil
			hero.vel.y -= aim.dir.y * ability.recoil
			return
		elseif t == "melee" then
			swing(world, hero, ability, aim.dir, chargesSuper)
			return
		elseif t == "summon" then
			S.summonUnit(world, hero, ability, aim.dir, math.min(ability.range, math.max(1, aim.distance)))
			return
		elseif t == "dash" then
			local distance = if ability.aimedDistance
				then math.min(ability.distance, math.max(1, aim.distance))
				else ability.distance
			hero.dash = {
				ability = slot,
				dir = aim.dir,
				ticksLeft = S.dashTicks(ability, distance),
				bouncesLeft = ability.bounces,
				hitIds = {},
			}
			hero.vel = S.vec2()
			return
		elseif t == "spin" then
			hero.spinTicks = S.round(ability.seconds * TICK_RATE)
			hero.spinElapsed = 0
			return
		end
	end

	local function angleDiff(dy, dx, angle)
		local a = math.atan2(dy, dx) - angle
		return math.abs(math.atan2(math.sin(a), math.cos(a)))
	end

	-- Instant cone hit in front of the hero.
	function swing(world, hero, ability, dir, chargesSuper)
		local angle = math.atan2(dir.y, dir.x)
		table.insert(world.events, {
			type = "melee",
			heroId = hero.id,
			kind = ability.kind,
			pos = S.vec2(hero.pos.x, hero.pos.y),
			angle = angle,
			range = ability.range,
			arc = ability.arc,
		})
		hero.vel.x += dir.x * ability.lunge
		hero.vel.y += dir.y * ability.lunge
		local ball = S.ballOf(world)
		if ball then
			local dx = ball.pos.x - hero.pos.x
			local dy = ball.pos.y - hero.pos.y
			local d = S.hypot(dx, dy)
			local diff = angleDiff(dy, dx, angle)
			-- Swings send the melon along the swing direction.
			if d <= ability.range + ball.radius and (d <= hero.radius + ball.radius or diff <= ability.arc / 2) then
				-- A swing that drags heroes (negative knockback) still bumps the melon away: it is too heavy to be sucked in.
				S.kickBall(world, dir.x, dir.y, 6 + math.abs(ability.knockback) + ability.damage / 300, hero.team)
			end
		end
		for _, target in world.heroes do
			if not S.isTargetable(target) or target.side == hero.side then
				continue
			end
			local dx = target.pos.x - hero.pos.x
			local dy = target.pos.y - hero.pos.y
			local d = S.hypot(dx, dy)
			if d > ability.range + target.radius then
				continue
			end
			if d > 1e-6 then
				local diff = angleDiff(dy, dx, angle)
				-- Targets overlapping the hero always count; otherwise they must be inside the cone.
				if d > hero.radius + target.radius and diff > ability.arc / 2 then
					continue
				end
			end
			S.pushHero(
				target,
				if d > 1e-6 then dx / d else dir.x,
				if d > 1e-6 then dy / d else dir.y,
				ability.knockback
			)
			S.dealDamage(world, target, ability.damage, hero.id, chargesSuper, ability.kind)
		end
	end

	function addHeat(world, hero)
		local heat = S.KITS[hero.character].heat
		if not heat then
			return
		end
		hero.heat += heat.perShot
		if hero.heat < 1 - 1e-9 then
			return
		end
		-- Overheat: blow up around yourself, take some damage, and jam.
		hero.heat = 0
		hero.jamTicks = S.round(heat.jamSeconds * TICK_RATE)
		table.insert(world.events, {
			type = "overheat",
			heroId = hero.id,
			pos = S.vec2(hero.pos.x, hero.pos.y),
			radius = heat.explosion.radius,
		})
		S.explodeAt(world, hero.pos, heat.explosion, hero.side, hero.id, false, "corn-overheat")
		S.dealDamage(world, hero, heat.selfDamage, hero.id, false, "corn-overheat")
	end

	-- Moves the hero for this tick: pulled, dashing, or walking from input.
	function S.updateHeroMovement(world, hero)
		if hero.pull then
			updatePull(world, hero)
			return
		end
		if hero.dash then
			updateDash(world, hero)
			return
		end
		-- Nobody walks faster than a stick pushed all the way, whoever wrote the input (a player, a bot, a test).
		local move = S.clampLength(hero.input.move, 1)
		if move.x == 0 and move.y == 0 then
			return
		end
		local kit = S.KITS[hero.character]
		local speedFactor = if hero.status and hero.status.speedFactor ~= nil then hero.status.speedFactor else 1
		local speed = S.CHARACTERS[hero.character].speed
			* S.speedMultiplier(world, hero)
			* S.objectiveSpeed(world, hero)
			* speedFactor
		if hero.spinTicks > 0 and kit.super.type == "spin" then
			speed *= kit.super.speedMultiplier
		end
		if hero.form == "sauce" then
			local transform = if kit.super.type == "dash" then kit.super.transform else nil
			speed *= if transform and transform.speedMultiplier ~= nil then transform.speedMultiplier else 1
		end
		local sign = if hero.dizzyTicks > 0 then -1 else 1
		hero.pos.x += sign * move.x * speed * DT
		hero.pos.y += sign * move.y * speed * DT
		if hero.faceLockTicks == 0 then
			hero.facing = math.atan2(sign * move.y, sign * move.x)
		end
	end

	function updatePull(world, hero)
		local pull = hero.pull
		pull.ticksLeft -= 1
		local puller = S.find(world.heroes, function(h)
			return h.id == pull.towardId
		end)
		if not puller or not puller.alive then
			hero.pull = nil
			return
		end
		local dx = puller.pos.x - hero.pos.x
		local dy = puller.pos.y - hero.pos.y
		local d = S.hypot(dx, dy)
		local stopAt = hero.radius + puller.radius + 0.2
		local stepLen = math.min(pull.speed * DT, math.max(0, d - stopAt))
		if d > 1e-6 then
			hero.pos.x += (dx / d) * stepLen
			hero.pos.y += (dy / d) * stepLen
		end
		if pull.ticksLeft <= 0 or d - stepLen <= stopAt + 1e-6 then
			hero.pull = nil
		end
	end

	local function dashAbilityOf(hero)
		if not hero.dash then
			return nil
		end
		local ability = S.KITS[hero.character][hero.dash.ability]
		return if ability.type == "dash" then ability else nil
	end

	function updateDash(world, hero)
		local dash = hero.dash
		local ability = dashAbilityOf(hero)
		if not ability then
			hero.dash = nil
			return
		end
		hero.pos.x += dash.dir.x * ability.speed * DT
		hero.pos.y += dash.dir.y * ability.speed * DT
		hero.facing = math.atan2(dash.dir.y, dash.dir.x)
		dash.ticksLeft -= 1
		if ability.carry then
			carryAlong(world, hero, ability, dash.dir, dash.hitIds)
		end

		-- Bounce off the arena walls and obstacles.
		local halfW = world.arena.width / 2 - hero.radius
		local halfH = world.arena.height / 2 - hero.radius
		local blocked = S.resolveObstacles(world.obstacles, hero.pos, hero.radius)
		local hitX = math.abs(hero.pos.x) > halfW or blocked.x
		local hitY = math.abs(hero.pos.y) > halfH or blocked.y
		if hitX or hitY then
			if dash.bouncesLeft > 0 then
				dash.bouncesLeft -= 1
				if hitX then
					dash.dir = S.vec2(-dash.dir.x, dash.dir.y)
				end
				if hitY then
					dash.dir = S.vec2(dash.dir.x, -dash.dir.y)
				end
				dash.hitIds = {}
			else
				endDash(world, hero, ability)
				return
			end
		end

		-- Contact hits.
		local chargesSuper = dash.ability == "attack"
		for _, target in world.heroes do
			if not S.isTargetable(target) or target.side == hero.side or table.find(dash.hitIds, target.id) then
				continue
			end
			local d = S.hypot(target.pos.x - hero.pos.x, target.pos.y - hero.pos.y)
			if d > hero.radius + target.radius + ability.contactRadius then
				continue
			end
			table.insert(dash.hitIds, target.id)
			if ability.endOnContact then
				endDash(world, hero, ability)
				return
			end
			local nx = if d > 1e-6 then (target.pos.x - hero.pos.x) / d else dash.dir.x
			local ny = if d > 1e-6 then (target.pos.y - hero.pos.y) / d else dash.dir.y
			S.pushHero(target, nx, ny, ability.contactKnockback)
			S.dealDamage(world, target, ability.contactDamage, hero.id, chargesSuper, ability.kind)
		end

		if dash.ticksLeft <= 0 then
			endDash(world, hero, ability)
		end
	end

	-- Enemies already touched by a carrying dash move along with the hero, as long as they are still
	-- right in front of it (one that steps out of reach is dropped). Structures and pulled heroes stay put.
	function carryAlong(world, hero, ability, dir, carried)
		for _, id in carried do
			local target = S.find(world.heroes, function(h)
				return h.id == id
			end)
			local unit = target and S.CHARACTERS[target.character].unit
			if not target or not S.isTargetable(target) or target.pull or (unit and unit.static) then
				continue
			end
			local d = S.hypot(target.pos.x - hero.pos.x, target.pos.y - hero.pos.y)
			if d > hero.radius + target.radius + ability.contactRadius + CARRY_SLACK then
				continue
			end
			target.pos.x += dir.x * ability.speed * DT
			target.pos.y += dir.y * ability.speed * DT
			target.vel = S.vec2()
		end
	end

	function endDash(world, hero, ability)
		local chargesSuper = hero.dash ~= nil and hero.dash.ability == "attack"
		local dir = if hero.dash and hero.dash.dir ~= nil then hero.dash.dir else S.vec2(1, 0)
		hero.dash = nil
		-- `allyKnockback` ("broken on purpose") also shoves teammates around, without damage.
		if ability.endExplosion then
			S.explodeAt(world, hero.pos, ability.endExplosion, hero.side, hero.id, chargesSuper, ability.kind, dir)
		end
		if ability.transform then
			hero.form = ability.transform.form
			hero.formTicks = S.round(ability.transform.seconds * TICK_RATE)
			hero.vel = S.vec2()
			table.insert(world.events, { type = "form", heroId = hero.id, form = hero.form })
		end
		if ability.endZone then
			table.insert(world.events, {
				type = "explosion",
				kind = ability.kind,
				pos = S.vec2(hero.pos.x, hero.pos.y),
				radius = ability.endZone.radius,
			})
			S.spawnZone(world, ability.endZone, { ownerId = hero.id, team = hero.team, side = hero.side }, hero.pos)
		end
		if truthyNum(ability.cloakSeconds) then
			hero.cloakTicks = S.round(ability.cloakSeconds * TICK_RATE)
			-- The reveal from starting the dash would spoil the vanishing act.
			hero.revealTicks = 0
		end
	end

	-- Spin damage pulses and pull while spinning; dizziness when it ends.
	function S.updateSpin(world, hero)
		if hero.spinTicks <= 0 then
			return
		end
		local ability = S.KITS[hero.character].super
		if ability.type ~= "spin" then
			hero.spinTicks = 0
			return
		end
		spinTick(world, hero, ability)
		hero.spinTicks -= 1
		hero.spinElapsed += 1
		if hero.spinTicks == 0 then
			hero.dizzyTicks = S.round(ability.dizzySeconds * TICK_RATE)
		end
	end

	function spinTick(world, hero, ability)
		local pulse = hero.spinElapsed % SPIN_DAMAGE_INTERVAL_TICKS == 0
		local damage = S.round(ability.damagePerSecond * DT * SPIN_DAMAGE_INTERVAL_TICKS)
		local healPerSecond = if ability.healPerSecond ~= nil then ability.healPerSecond else 0
		local heal = S.round(healPerSecond * DT * SPIN_DAMAGE_INTERVAL_TICKS)
		for _, target in world.heroes do
			if not S.isTargetable(target) then
				continue
			end
			local dx = hero.pos.x - target.pos.x
			local dy = hero.pos.y - target.pos.y
			local d = S.hypot(dx, dy)
			if d > ability.radius + target.radius then
				continue
			end
			if target.side == hero.side then
				-- A healing aura: the hero and allies inside get life back on each pulse.
				if pulse and heal > 0 then
					S.healHero(world, target, heal, hero.id, false)
				end
				continue
			end
			local gap = d - hero.radius - target.radius
			local unit = S.CHARACTERS[target.character].unit
			local movable = d > 1e-6 and not (unit and unit.static) and not target.pull
			if movable and ability.pullSpeed < 0 then
				-- Pushed away from the hero.
				target.pos.x += (dx / d) * ability.pullSpeed * DT
				target.pos.y += (dy / d) * ability.pullSpeed * DT
			elseif movable and gap > 0 then
				local stepLen = math.min(ability.pullSpeed * DT, gap)
				target.pos.x += (dx / d) * stepLen
				target.pos.y += (dy / d) * stepLen
			end
			if pulse then
				S.dealDamage(world, target, damage, hero.id, false, ability.kind)
			end
		end
		if ability.absorbHeal ~= nil then
			swallowProjectiles(world, hero, ability.radius, ability.absorbHeal)
		end
	end

	-- Enemy projectiles within `radius` of the hero vanish (no hit, no blast, no zone); each one heals the hero.
	function swallowProjectiles(world, hero, radius, heal)
		local swallowed = 0
		world.projectiles = S.filter(world.projectiles, function(p)
			if p.side == hero.side or S.hypot(p.pos.x - hero.pos.x, p.pos.y - hero.pos.y) > radius then
				return true
			end
			table.insert(world.events, { type = "projectile-end", kind = p.kind, pos = S.vec2(p.pos.x, p.pos.y) })
			swallowed += 1
			return false
		end)
		if swallowed > 0 then
			S.healHero(world, hero, swallowed * heal, hero.id, false)
		end
	end
end
