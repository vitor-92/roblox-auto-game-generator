--!nocheck
-- Port of packages/sim/src/projectiles.ts
-- Projectile spawning and flight: hits, piercing, bounces, lobs, detonations, chains, pulls.
return function(S)
	local TICK_RATE = S.TICK_RATE
	local DT = S.DT

	-- Lobbed shots always fly at least this far, so aiming at your own feet still throws.
	local MIN_LOB_DISTANCE = 1
	-- Marker in `hitIds` for the melon (hero ids start at 1).
	local BALL_HIT_ID = -1

	local function random(world)
		local r = S.nextRandom(world.rngState)
		world.rngState = r.state
		return r.value
	end

	-- JS truthiness for optional numeric fields (`if (x)`: undefined and 0 are falsy).
	local function truthyNum(x)
		return x ~= nil and x ~= 0
	end

	-- `Math.hypot(x, y) || 1`
	local function speedOf(vel)
		local s = S.hypot(vel.x, vel.y)
		return if s ~= 0 then s else 1
	end

	-- Spawns the projectiles of one use of a projectile ability. Returns the base aim angle.
	function S.fireProjectiles(world, hero, ability, aim, chargesSuper)
		local spec = ability.projectile
		local baseAngle = math.atan2(aim.dir.y, aim.dir.x)
		local range = if spec.lob then math.min(spec.range, math.max(MIN_LOB_DISTANCE, aim.distance)) else spec.range
		local hitsAllies = if truthyNum(spec.allyHitChance) then random(world) < spec.allyHitChance else false
		for i = 0, ability.count - 1 do
			local angle = if ability.count > 1
				then baseAngle - ability.spread / 2 + (ability.spread * i) / (ability.count - 1)
				else baseAngle
			if truthyNum(ability.jitter) then
				angle += (random(world) * 2 - 1) * ability.jitter
			end
			local dir = S.vec2(math.cos(angle), math.sin(angle))
			-- Lobbed shots start at the hero so `range` is exactly the landing distance.
			local offset = if spec.lob then 0 else hero.radius + spec.radius
			local id = world.nextId
			world.nextId += 1
			table.insert(world.projectiles, {
				id = id,
				ownerId = hero.id,
				team = hero.team,
				side = hero.side,
				kind = spec.kind,
				pos = S.vec2(hero.pos.x + dir.x * offset, hero.pos.y + dir.y * offset),
				vel = S.vec2(dir.x * spec.speed, dir.y * spec.speed),
				radius = spec.radius,
				damage = spec.damage,
				falloff = spec.falloff,
				range = range,
				traveled = 0,
				pierceLeft = spec.pierce,
				bouncesLeft = spec.bounces,
				knockback = spec.knockback,
				chargesSuper = chargesSuper,
				hitIds = {},
				lob = if spec.lob ~= nil then spec.lob else false,
				explosion = spec.explosion,
				zone = spec.zone,
				chain = spec.chain,
				chainLeft = if spec.chain and spec.chain.jumps ~= nil then spec.chain.jumps else 0,
				pull = spec.pull,
				status = spec.status,
				hitsAllies = hitsAllies,
				allyHeal = if spec.allyHeal ~= nil then spec.allyHeal else 0,
				mine = if spec.lob and spec.mine then spec.mine else nil,
				parked = false,
				mineTicks = 0,
			})
		end
		return baseAngle
	end

	local advanceProjectile, canHit, healsThrough, finish, detonate, spawnChain, bounceOffWalls, hitBall, applyDirectHit
	local land, witherExtraMines, updateMine

	function S.updateProjectiles(world)
		local current = world.projectiles
		-- Projectiles spawned during this update (chain jumps) land in the fresh array.
		world.projectiles = {}
		local survivors = {}
		for _, p in current do
			if advanceProjectile(world, p) then
				table.insert(survivors, p)
			end
		end
		for _, p in world.projectiles do
			table.insert(survivors, p)
		end
		world.projectiles = survivors
		witherExtraMines(world)
	end

	function canHit(p, hero)
		if not S.isTargetable(hero) or hero.id == p.ownerId or table.find(p.hitIds, hero.id) then
			return false
		end
		return p.hitsAllies or hero.side ~= p.side
	end

	-- An ally the projectile only passes through, healing it on the way.
	function healsThrough(p, hero)
		return p.allyHeal > 0
			and not p.hitsAllies
			and hero.side == p.side
			and hero.id ~= p.ownerId
			and S.isTargetable(hero)
			and not table.find(p.hitIds, hero.id)
	end

	-- Moves one projectile a tick, resolving hits, bounces and detonation. Returns false when it is gone.
	function advanceProjectile(world, p)
		if p.parked then
			return updateMine(world, p)
		end
		local from = p.pos
		local speed = speedOf(p.vel)
		local stepLen = math.min(speed * DT, p.range - p.traveled)
		local to = S.vec2(from.x + (p.vel.x / speed) * stepLen, from.y + (p.vel.y / speed) * stepLen)

		if not p.lob then
			-- Hits along the swept segment, nearest first so piercing order is correct.
			local hits = {}
			for _, hero in world.heroes do
				local heal = healsThrough(p, hero)
				if not heal and not canHit(p, hero) then
					continue
				end
				local t = S.segmentCircleHit(from, to, hero.pos, hero.radius + p.radius)
				if t ~= nil then
					table.insert(hits, { hero = hero, t = t, heal = heal })
				end
			end
			S.stableSort(hits, function(a, b)
				if a.t ~= b.t then
					return a.t < b.t
				end
				return a.hero.id < b.hero.id
			end)

			-- The melon stops shots like a hero does (and gets knocked along the shot).
			local ball = S.ballOf(world)
			local ballT = nil
			if ball and not table.find(p.hitIds, BALL_HIT_ID) then
				ballT = S.segmentCircleHit(from, to, ball.pos, ball.radius + p.radius)
			end
			local ballDone = ballT == nil

			for _, h in hits do
				local hero, t = h.hero, h.t
				if not ballDone and ballT <= t then
					ballDone = true
					if hitBall(world, p) then
						return finish(world, p, S.vec2(ball.pos.x, ball.pos.y))
					end
				end
				if h.heal then
					-- Teammates in the way drink up and let it through.
					table.insert(p.hitIds, hero.id)
					S.healHero(world, hero, p.allyHeal, p.ownerId, p.chargesSuper)
					continue
				end
				applyDirectHit(world, p, hero, p.traveled + stepLen * t)
				if p.pierceLeft > 0 then
					p.pierceLeft -= 1
				else
					if p.chainLeft > 0 then
						spawnChain(world, p, hero)
					end
					return finish(world, p, S.vec2(hero.pos.x, hero.pos.y))
				end
			end
			if not ballDone and hitBall(world, p) then
				return finish(world, p, S.vec2(ball.pos.x, ball.pos.y))
			end
		end

		if not p.lob then
			local block = S.obstacleAt(world.obstacles, to, p.radius)
			if block then
				if p.bouncesLeft <= 0 then
					return finish(world, p, S.vec2(from.x, from.y))
				end
				-- Reflect on the axis we came in through.
				local cameFromSideX = math.abs(from.x - block.x) > block.w / 2 + p.radius
				if cameFromSideX then
					p.vel.x = -p.vel.x
				else
					p.vel.y = -p.vel.y
				end
				p.bouncesLeft -= 1
				p.hitIds = {}
				p.traveled += stepLen
				return p.traveled < p.range
			end
		end

		p.pos = to
		p.traveled += stepLen
		if not bounceOffWalls(world, p) then
			return finish(world, p, S.vec2(p.pos.x, p.pos.y))
		end
		if p.traveled >= p.range - 1e-9 then
			return if p.mine then land(world, p) else finish(world, p, S.vec2(p.pos.x, p.pos.y))
		end
		return true
	end

	-- Heroes on another side than the mine's (the ones it hurts), anywhere within `reach` of their edge.
	local function enemyNear(world, p, reach)
		return S.some(world.heroes, function(h)
			return S.isTargetable(h) and h.side ~= p.side and S.hypot(h.pos.x - p.pos.x, h.pos.y - p.pos.y) <= reach + h.radius
		end)
	end

	-- A mine reaching the ground: on top of an enemy it goes off at once; otherwise it parks there.
	function land(world, p)
		if enemyNear(world, p, p.radius) then
			return finish(world, p, S.vec2(p.pos.x, p.pos.y))
		end
		p.parked = true
		p.vel = S.vec2()
		p.mineTicks = 0
		table.insert(world.events, { type = "mine-planted", kind = p.kind, pos = S.vec2(p.pos.x, p.pos.y) })
		return true
	end

	-- Too many mines of one owner on the ground: the oldest ones wither away (no blast).
	function witherExtraMines(world)
		-- Owners in order of first appearance (a JS Map keeps insertion order).
		local owners = {}
		local counts = {}
		for _, p in world.projectiles do
			if p.parked then
				if counts[p.ownerId] == nil then
					counts[p.ownerId] = 0
					table.insert(owners, p.ownerId)
				end
				counts[p.ownerId] += 1
			end
		end
		local withered = {}
		local any = false
		for _, ownerId in owners do
			local count = counts[ownerId]
			local planted = S.stableSort(
				S.filter(world.projectiles, function(p)
					return p.parked and p.ownerId == ownerId
				end),
				function(a, b)
					return a.id < b.id
				end
			)
			local max = math.huge
			for _, p in planted do
				max = math.min(max, p.mine.maxPerOwner)
			end
			if count <= max then
				continue
			end
			for i = 1, count - max do
				local p = planted[i]
				withered[p.id] = true
				any = true
				table.insert(world.events, { type = "projectile-end", kind = p.kind, pos = S.vec2(p.pos.x, p.pos.y) })
			end
		end
		if any then
			world.projectiles = S.filter(world.projectiles, function(p)
				return not withered[p.id]
			end)
		end
	end

	-- A parked mine: ages, and once armed goes off when anyone but its owner steps near. Enemies (any
	-- other side, units too) get the explosion; teammates (heroes, not units) set it off too but only
	-- take its `allyKnockback`. Withers away when its time is up.
	function updateMine(world, p)
		local mine = p.mine
		p.mineTicks += 1
		if p.mineTicks >= S.round(mine.lifeSeconds * TICK_RATE) then
			table.insert(world.events, { type = "projectile-end", kind = p.kind, pos = S.vec2(p.pos.x, p.pos.y) })
			return false
		end
		if p.mineTicks < S.round(mine.armSeconds * TICK_RATE) then
			return true
		end
		local stepper = S.some(world.heroes, function(h)
			return S.isTargetable(h)
				and h.id ~= p.ownerId
				and (h.side ~= p.side or not S.CHARACTERS[h.character].unit)
				and S.hypot(h.pos.x - p.pos.x, h.pos.y - p.pos.y) <= mine.triggerRadius + h.radius
		end)
		return if stepper then finish(world, p, S.vec2(p.pos.x, p.pos.y)) else true
	end

	-- Whether a mine on the ground is ready to go off.
	function S.mineArmed(p)
		return p.parked == true and p.mine ~= nil and p.mineTicks >= S.round(p.mine.armSeconds * TICK_RATE)
	end

	-- `end` in TS (a Luau keyword). Removes a projectile, detonating it first if it
	-- carries an explosion or zone. Always returns false.
	function finish(world, p, at)
		if p.explosion or p.zone then
			detonate(world, p, at)
		else
			table.insert(world.events, { type = "projectile-end", kind = p.kind, pos = at })
		end
		return false
	end

	function detonate(world, p, at)
		local speed = speedOf(p.vel)
		local throwDir = S.vec2(p.vel.x / speed, p.vel.y / speed)
		if p.explosion then
			S.explodeAt(world, at, p.explosion, p.side, p.ownerId, p.chargesSuper, p.kind, throwDir)
		elseif p.zone then
			table.insert(world.events, { type = "explosion", kind = p.kind, pos = S.vec2(at.x, at.y), radius = p.zone.radius })
		end
		if p.zone then
			S.spawnZone(world, p.zone, p, at)
		end
	end

	-- Sends a weaker copy of the projectile from `from` to the nearest unhit target in chain range.
	function spawnChain(world, p, from)
		if not p.chain then
			return
		end
		local nextTarget = S.nearestTarget(world, from.pos, function(h)
			return h.id ~= from.id
				and h.id ~= p.ownerId
				and not table.find(p.hitIds, h.id)
				and (p.hitsAllies or h.side ~= p.side)
		end, p.chain.range)
		if not nextTarget then
			return
		end
		local dx = nextTarget.pos.x - from.pos.x
		local dy = nextTarget.pos.y - from.pos.y
		local d = S.hypot(dx, dy)
		if d == 0 then
			d = 1
		end
		local speed = S.hypot(p.vel.x, p.vel.y)
		local copy = table.clone(p)
		copy.id = world.nextId
		world.nextId += 1
		copy.pos = S.vec2(from.pos.x, from.pos.y)
		copy.vel = S.vec2((dx / d) * speed, (dy / d) * speed)
		copy.damage = S.round(p.damage * p.chain.damageFactor)
		copy.range = d + nextTarget.radius + 0.5
		copy.traveled = 0
		copy.pierceLeft = 0
		copy.hitIds = table.clone(p.hitIds)
		copy.chainLeft = p.chainLeft - 1
		table.insert(world.projectiles, copy)
	end

	-- Reflects off the arena edges. Returns false if it hit a wall with no bounces left.
	function bounceOffWalls(world, p)
		local halfW = world.arena.width / 2 - p.radius
		local halfH = world.arena.height / 2 - p.radius
		local hitWall = false
		if p.pos.x > halfW or p.pos.x < -halfW then
			hitWall = true
			p.pos.x = if p.pos.x > halfW then 2 * halfW - p.pos.x else -2 * halfW - p.pos.x
			p.vel.x = -p.vel.x
		end
		if p.pos.y > halfH or p.pos.y < -halfH then
			hitWall = true
			p.pos.y = if p.pos.y > halfH then 2 * halfH - p.pos.y else -2 * halfH - p.pos.y
			p.vel.y = -p.vel.y
		end
		if not hitWall then
			return true
		end
		if p.bouncesLeft <= 0 then
			-- Stop at the wall instead of past it, so detonations happen inside the arena.
			p.pos.x = math.max(-halfW, math.min(halfW, p.pos.x))
			p.pos.y = math.max(-halfH, math.min(halfH, p.pos.y))
			return false
		end
		p.bouncesLeft -= 1
		p.hitIds = {}
		return true
	end

	-- Knocks the melon along the shot (or toward the owner for pulls). Returns true if the shot stops.
	function hitBall(world, p)
		table.insert(p.hitIds, BALL_HIT_ID)
		local speed = speedOf(p.vel)
		local nx = p.vel.x / speed
		local ny = p.vel.y / speed
		if p.pull then
			nx = -nx
			ny = -ny
		end
		S.kickBall(world, nx, ny, math.min(14, 4 + p.knockback + p.damage / 300), p.team)
		if p.pierceLeft > 0 then
			p.pierceLeft -= 1
			return false
		end
		return true
	end

	function applyDirectHit(world, p, target, traveled)
		table.insert(p.hitIds, target.id)
		local speed = speedOf(p.vel)
		S.pushHero(target, p.vel.x / speed, p.vel.y / speed, p.knockback)

		if p.status then
			S.applyStatus(target, p.status)
		end
		local unit = S.CHARACTERS[target.character].unit
		if p.pull and not (unit and unit.static) then
			target.pull = {
				towardId = p.ownerId,
				ticksLeft = S.round(p.pull.durationSeconds * TICK_RATE),
				speed = p.pull.speed,
			}
			target.vel = S.vec2()
			target.dash = nil
			table.insert(world.events, { type = "pulled", targetId = target.id, sourceId = p.ownerId })
		end

		-- Teammates hit by "broken" shots only get the effects, never damage.
		if target.side == p.side then
			return
		end
		local multiplier = 1
		if p.falloff then
			local near, far = p.falloff[1], p.falloff[2]
			multiplier = near + (far - near) * math.min(1, traveled / p.range)
		end
		S.dealDamage(world, target, S.round(p.damage * multiplier), p.ownerId, p.chargesSuper, p.kind)
	end
end
