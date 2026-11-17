--!nocheck
-- Port of packages/sim/src/bots.ts
--
-- Bot AI with three difficulty levels. All levels walk toward a target, keep
-- at ~70% of their attack range, strafe, attack, use the super and steer around
-- obstacles; the level changes how well they do it:
--
-- - easy: wide aim error, slow trigger finger, rarely uses the super, never
--   retreats, only notices enemies close by.
-- - medium: the reference bot used for balancing (do not change lightly).
-- - hard: near-perfect aim that leads moving targets, sidesteps incoming shots,
--   focuses weakened enemies, retreats earlier to heal.
--
-- Deterministic: only reads world state and the world RNG (the number and order
-- of `random(world)` calls matches the TypeScript exactly).
return function(S)
	S.BOT_LEVELS = { "easy", "medium", "hard" }

	function S.isBotLevel(value)
		return table.find(S.BOT_LEVELS, value) ~= nil
	end

	local PROFILES = {
		easy = {
			aimJitter = 0.5,
			fireChance = 0.05,
			superChance = 0.01,
			retreatHp = 0,
			strafe = 0.3,
			awareness = 9,
			lead = false,
			dodge = false,
			focusWeak = false,
		},
		medium = {
			aimJitter = 0.15,
			fireChance = 1,
			superChance = 1,
			retreatHp = 0.3,
			strafe = 0.7,
			awareness = math.huge,
			lead = false,
			dodge = false,
			focusWeak = false,
		},
		hard = {
			aimJitter = 0.05,
			fireChance = 1,
			superChance = 1,
			retreatHp = 0.4,
			strafe = 0.85,
			awareness = math.huge,
			lead = true,
			dodge = true,
			focusWeak = true,
		},
	}

	-- Salada Mista bots only pick fights this close; the tractor brings everyone together later.
	local SALAD_AWARENESS = 5.5
	-- Overheat-prone bots stop shooting above this heat... most of the time.
	local HEAT_CAUTION = 0.8
	-- Share of the usual strafe a melee fighter keeps while it closes in on its target.
	local MELEE_APPROACH_STRAFE = 0.3
	-- With nobody in sight, a bot below this share of its life waits for it to come back before pushing on.
	local REST_HP = 0.7
	-- A hurt bot alone against a longer-ranged enemy only runs if it would be out of reach within this long...
	local RETREAT_MAX_SECONDS = 1.5
	-- ...or if a teammate is this close to cover it.
	local RETREAT_COVER_DISTANCE = 10
	-- Bots keep this much farther than a visible enemy mine's trigger reach.
	local MINE_CAUTION = 0.25
	-- Mine layers plant on the way in for enemies up to this far beyond their reach...
	local MINE_AHEAD = 4
	-- ...and not where one of their own mines (planted or in the air) is already this close.
	local MINE_SPACING = 1.6
	-- A short-reach enemy closing in this much beyond its reach gets a mine at the layer's feet (it must walk over it).
	local TRAP_AHEAD = 3.5
	-- How far ahead of its feet the layer drops that mine (the shortest lob).
	local TRAP_REACH = 1
	-- A healing rain is worth it when a friend is this close to the edge of where it would land next to an enemy.
	local RAIN_FIGHT_DISTANCE = 4
	-- A carrying dash aims this far past the enemy it goes for, to carry it along.
	local DASH_CARRY_EXTRA = 2
	-- Hard bots react to shots that would hit within this many seconds.
	local DODGE_HORIZON_SECONDS = 0.5
	-- Easy bots only notice a chaos mark when it is about to land.
	local EASY_CHAOS_NOTICE_SECONDS = 1.2

	-- Colheita: an enemy hero this close to one of our structures is attacking it...
	local GUARD_RADIUS = 9
	-- ...and heroes this close to that structure drop what they are doing to defend it.
	local GUARD_CALL = 18
	-- How far a summoned unit notices enemies.
	local SUMMON_SIGHT = 10
	-- With nobody to fight, a summoned unit stays about this close to its owner.
	local SUMMON_LEASH = 2.5

	local function random(world)
		local r = S.nextRandom(world.rngState)
		world.rngState = r.state
		return r.value
	end

	local function vec2(x, y)
		return { x = x or 0, y = y or 0 }
	end

	local function unitOf(hero)
		return S.CHARACTERS[hero.character].unit
	end

	local function isStatic(hero)
		local unit = unitOf(hero)
		return unit ~= nil and unit.static == true
	end

	local function withMove(input, move)
		local out = table.clone(input)
		out.move = move
		return out
	end

	local function idleInput()
		return { move = vec2(), aim = vec2(), attack = false, super = false }
	end

	local function toward(from, to, scale)
		scale = if scale == nil then 1 else scale
		local dx = to.x - from.x
		local dy = to.y - from.y
		local d = S.hypot(dx, dy)
		return if d > 1e-6 then vec2((dx / d) * scale, (dy / d) * scale) else vec2()
	end

	-- If the next step runs into an obstacle, turn left or right (whichever is free)
	-- so bots slide around hay bales instead of pushing into them forever.
	local function steerAroundObstacles(world, hero, move)
		local len = S.hypot(move.x, move.y)
		if len == 0 or #world.obstacles == 0 then
			return move
		end
		local function free(dir)
			local probe = vec2(hero.pos.x + dir.x * (hero.radius + 0.9), hero.pos.y + dir.y * (hero.radius + 0.9))
			return not S.obstacleAt(world.obstacles, probe, hero.radius * 0.6)
		end
		local dir = vec2(move.x / len, move.y / len)
		if free(dir) then
			return move
		end
		-- Prefer a consistent side per hero so it does not jitter between left and right.
		local sides = if hero.id % 2 == 0 then { 1, -1 } else { -1, 1 }
		for _, turn in { 1.1, 1.9 } do
			for _, side in sides do
				local a = math.atan2(dir.y, dir.x) + side * turn
				local candidate = vec2(math.cos(a), math.sin(a))
				if free(candidate) then
					return vec2(candidate.x * len, candidate.y * len)
				end
			end
		end
		return move
	end

	-- Whether `hero`, running from `target`, would be out of its reach soon enough to be worth it.
	-- Running bots zigzag, so they only make about 80% of their speed away from the enemy.
	local function canOutrun(hero, target, dist, enemyRange)
		local gap = enemyRange + hero.radius - dist
		if gap <= 0 then
			return true
		end
		local gain = S.CHARACTERS[hero.character].speed * 0.8 - S.CHARACTERS[target.character].speed
		return gain > 0 and gap / gain <= RETREAT_MAX_SECONDS
	end

	-- Whether a living teammate (a hero, not a unit) is within `distance`: someone to retreat behind.
	local function allyNearby(world, hero, distance)
		for _, h in world.heroes do
			if
				h ~= hero
				and h.side == hero.side
				and h.alive
				and not unitOf(h)
				and S.hypot(h.pos.x - hero.pos.x, h.pos.y - hero.pos.y) <= distance
			then
				return true
			end
		end
		return false
	end

	-- How far this kit's basic attack can heal allies (0: it does not): a healing blast, or shots that heal who they pass through.
	local function healRange(kit)
		if kit.attack.type ~= "projectile" then
			return 0
		end
		local projectile = kit.attack.projectile
		local explosion = projectile.explosion
		local heal = explosion and explosion.heal
		local healsBlast = heal ~= nil and heal ~= 0 and heal ~= false
		local healsThrough = projectile.allyHeal ~= nil and projectile.allyHeal ~= 0
		return if healsBlast or healsThrough then projectile.range else 0
	end

	-- The ally (not the bot itself, not a unit) most hurt within `range`, if any is below 65% life.
	local function woundedAlly(world, hero, range)
		local best = nil
		for _, other in world.heroes do
			if other == hero or other.side ~= hero.side or not S.isTargetable(other) or unitOf(other) then
				continue
			end
			if other.hp >= other.maxHp * 0.65 then
				continue
			end
			if S.hypot(other.pos.x - hero.pos.x, other.pos.y - hero.pos.y) > range then
				continue
			end
			if not best or other.hp / other.maxHp < best.hp / best.maxHp then
				best = other
			end
		end
		return best
	end

	-- The visible enemy within `maxDistance` that is cheapest to finish: close and hurt.
	local function weakestNearby(world, hero, maxDistance, fallbackDistance)
		fallbackDistance = if fallbackDistance == nil then math.huge else fallbackDistance
		local best = nil
		local bestScore = math.huge
		for _, other in world.heroes do
			if
				not S.isTargetable(other)
				or not S.isFoe(world, other, hero.side)
				or S.isHiddenFrom(world, other, hero.side)
				or S.harvestShielded(world, other)
			then
				continue
			end
			local d = S.hypot(other.pos.x - hero.pos.x, other.pos.y - hero.pos.y)
			if d > maxDistance then
				continue
			end
			local score = d + (other.hp / other.maxHp) * 6
			if score < bestScore then
				best = other
				bestScore = score
			end
		end
		if best ~= nil then
			return best
		end
		return S.nearestEnemy(world, hero, fallbackDistance)
	end

	-- Where the target will be when a shot (or dash) from `hero` reaches it, assuming it keeps moving.
	local function leadTarget(hero, target, ability)
		local speed = if ability.type == "projectile"
			then ability.projectile.speed
			elseif ability.type == "dash" then ability.speed
			else math.huge
		-- Number.isFinite (also false for NaN / undefined)
		if speed == nil or speed ~= speed or speed == math.huge or speed == -math.huge then
			return { x = target.pos.x, y = target.pos.y }
		end
		local move = target.input.move
		local moveLen = math.min(1, S.hypot(move.x, move.y))
		if moveLen == 0 then
			return { x = target.pos.x, y = target.pos.y }
		end
		local targetSpeed = S.CHARACTERS[target.character].speed * moveLen
		local vx = (move.x / S.hypot(move.x, move.y)) * targetSpeed
		local vy = (move.y / S.hypot(move.x, move.y)) * targetSpeed
		local t = S.hypot(target.pos.x - hero.pos.x, target.pos.y - hero.pos.y) / speed
		return { x = target.pos.x + vx * t, y = target.pos.y + vy * t }
	end

	-- A sideways step away from the enemy projectile that would hit soonest, if any.
	local function dodgeIncoming(world, hero)
		local soonest = math.huge
		local escape = nil
		for _, p in world.projectiles do
			if p.lob or p.side == hero.side then
				continue
			end
			local rx = hero.pos.x - p.pos.x
			local ry = hero.pos.y - p.pos.y
			local speedSq = p.vel.x * p.vel.x + p.vel.y * p.vel.y
			if speedSq == 0 then
				continue
			end
			-- Time of closest approach along the projectile's path.
			local t = (rx * p.vel.x + ry * p.vel.y) / speedSq
			if t <= 0 or t > DODGE_HORIZON_SECONDS or t >= soonest then
				continue
			end
			local ox = rx - p.vel.x * t
			local oy = ry - p.vel.y * t
			local miss = S.hypot(ox, oy)
			if miss > hero.radius + p.radius + 0.35 then
				continue
			end
			soonest = t
			-- Step away from the line of fire (perpendicular to the shot).
			if miss > 1e-3 then
				escape = vec2(ox / miss, oy / miss)
			else
				local speed = math.sqrt(speedSq)
				escape = vec2(-p.vel.y / speed, p.vel.x / speed)
			end
		end
		return escape
	end

	-- Holder: chase the closest enemy to hit them. Enemies of the holder: keep away from it.
	local function potatoPlan(world, hero)
		local objective = world.objective
		if not objective or objective.kind ~= "potato" or objective.holderId == nil then
			return nil
		end
		if objective.holderId == hero.id then
			local victim = S.nearestEnemy(world, hero, math.huge)
			return if victim then { move = toward(hero.pos, victim.pos), urgent = true, shootBall = nil } else nil
		end
		local holder = S.find(world.heroes, function(h)
			return h.id == objective.holderId
		end)
		if not holder or holder.side == hero.side then
			return nil
		end
		local d = S.hypot(holder.pos.x - hero.pos.x, holder.pos.y - hero.pos.y)
		-- The closer the fuse is to zero, the more it is worth running.
		local panic = if objective.fuseTicks < 6 * 30 then 9 else 6
		return if d < panic then { move = toward(holder.pos, hero.pos), urgent = true, shootBall = nil } else nil
	end

	-- Colheita: the lane a bot takes (0-based, like the TS). The heroes of a team split over the
	-- lanes in turn (by order of arrival), whatever their ids are.
	function S.harvestLane(world, hero, lanes)
		local rank = 0
		for _, other in world.heroes do
			if other.team == hero.team and other.id < hero.id and other.ownerId == 0 and not unitOf(other) then
				rank += 1
			end
		end
		-- Red walks the mirrored lanes: counting from the other end puts both teams' pairs in the same lane.
		return if hero.team == "blue" then rank % lanes else lanes - 1 - (rank % lanes)
	end

	-- The enemy hero (not a unit) at one of our standing structures that `hero` should go and fight, nearest first.
	local function harvestIntruder(world, hero)
		local best = nil
		local bestDist = math.huge
		for _, structure in world.heroes do
			if not structure.alive or structure.side ~= hero.side or structure.ownerId ~= 0 or not isStatic(structure) then
				continue
			end
			if S.hypot(structure.pos.x - hero.pos.x, structure.pos.y - hero.pos.y) > GUARD_CALL then
				continue
			end
			for _, enemy in world.heroes do
				if
					not S.isTargetable(enemy)
					or enemy.side == hero.side
					or unitOf(enemy)
					or S.isHiddenFrom(world, enemy, hero.side)
				then
					continue
				end
				if S.hypot(enemy.pos.x - structure.pos.x, enemy.pos.y - structure.pos.y) > GUARD_RADIUS then
					continue
				end
				local d = S.hypot(enemy.pos.x - hero.pos.x, enemy.pos.y - hero.pos.y)
				if d < bestDist then
					best = enemy
					bestDist = d
				end
			end
		end
		return best
	end

	-- Heroes escort their minions down a lane (by id), holding near their own scarecrow when the lane is empty.
	local function harvestPlan(world, hero)
		local objective = world.objective
		if not objective or objective.kind ~= "harvest" then
			return nil
		end
		local lane = S.harvestLane(world, hero, #objective.lanes)
		local path = S.lanePath(objective, hero.team, lane)
		local enemyBase = path[#path]
		-- The friendly minion furthest along this lane.
		local front = nil
		local frontDist = math.huge
		for _, other in world.heroes do
			if not other.alive or other.character ~= "sprout" or other.team ~= hero.team or other.lane ~= lane then
				continue
			end
			local d = S.hypot(enemyBase.x - other.pos.x, enemyBase.y - other.pos.y)
			if d < frontDist then
				front = other
				frontDist = d
			end
		end
		-- Defend: an enemy hero at one of our structures comes before everything.
		local intruder = harvestIntruder(world, hero)
		if intruder then
			return { move = vec2(), urgent = false, shootBall = nil, focus = intruder }
		end
		-- Siege: an enemy structure in reach with friendly minions next to it (they take the tower shots).
		local range = S.abilityRange(S.KITS[hero.character].attack)
		local focus = nil
		for _, other in world.heroes do
			if not other.alive or other.side == hero.side or not isStatic(other) then
				continue
			end
			if S.hypot(other.pos.x - hero.pos.x, other.pos.y - hero.pos.y) > range + other.radius + 3 then
				continue
			end
			if S.harvestShielded(world, other) then
				continue
			end
			local escorted = S.some(world.heroes, function(s)
				return s.alive
					and s.character == "sprout"
					and s.team == hero.team
					and S.hypot(s.pos.x - other.pos.x, s.pos.y - other.pos.y) < 5
			end)
			-- Bases are fair game as soon as they are open; scarecrows need minions in front (or to be nearly down).
			if escorted or other.character == "mother-plant" or other.hp < other.maxHp * 0.3 then
				focus = other
			end
		end
		-- No minions in the lane: wait at the middle of the lane, not under the enemy tower.
		-- (TS: path.reduce(..., path[1]) -> initial value is the second point, Luau path[2].)
		local mid = path[2]
		for _, p in path do
			if math.abs(p.y) < math.abs(mid.y) then
				mid = p
			end
		end
		-- Our lane is open (its enemy scarecrow is down): march on the enemy base.
		local enemyTowers = S.filter(world.heroes, function(h)
			return h.alive and h.character == "scarecrow" and h.team ~= hero.team
		end)
		-- Help in the other lane when ours is done but the base is still shielded.
		local laneOpen = not S.some(enemyTowers, function(h)
			return math.abs(h.pos.x - mid.x) < 3
		end)
		if laneOpen and #enemyTowers > 0 then
			local other = enemyTowers[1]
			local approach = toward(other.pos, hero.pos, range * 0.8 + 1)
			local spot = vec2(other.pos.x + approach.x, other.pos.y + approach.y)
			local far = S.hypot(spot.x - hero.pos.x, spot.y - hero.pos.y) > 3.5
			if far then
				return { move = toward(hero.pos, spot), urgent = true, shootBall = nil }
			end
			return { move = vec2(), urgent = false, shootBall = nil, focus = focus }
		end
		local siege = toward(enemyBase, hero.pos, range * 0.8 + 2)
		local goal = if laneOpen
			then vec2(enemyBase.x + siege.x, enemyBase.y + siege.y)
			elseif front then front.pos
			else vec2(mid.x, 0)
		local d = S.hypot(goal.x - hero.pos.x, goal.y - hero.pos.y)
		local plan = if d > 3.5
			then { move = toward(hero.pos, goal), urgent = true, shootBall = nil }
			else { move = vec2(), urgent = false, shootBall = nil }
		if focus then
			plan.focus = focus
			plan.urgent = false
			plan.move = vec2()
		end
		return plan
	end

	local function melonPlan(world, hero, range)
		local objective = world.objective
		if not objective or objective.kind ~= "melon" then
			return nil
		end
		local ball = objective.ball
		local enemy = if hero.team == "blue" then "red" else "blue"
		local goal = vec2(0, S.goalLineY(world, enemy))
		local ownGoalY = S.goalLineY(world, hero.team)

		-- The teammate farthest from the ball hangs back unless the ball is in our half.
		local mates = S.filter(world.heroes, function(h)
			return h.alive and h.team == hero.team
		end)
		local function ballDist(h)
			return S.hypot(ball.pos.x - h.pos.x, ball.pos.y - h.pos.y)
		end
		local farthest = hero
		for _, b in mates do
			local a = farthest
			if ballDist(b) > ballDist(a) or (ballDist(b) == ballDist(a) and b.id > a.id) then
				farthest = b
			end
		end
		local ballInOurHalf = S.sign(ball.pos.y) == S.sign(ownGoalY)
		if #mates >= 3 and farthest == hero and not ballInOurHalf then
			local post = vec2(ball.pos.x * 0.4, ownGoalY * 0.55)
			return {
				move = toward(hero.pos, post, math.min(1, S.hypot(post.x - hero.pos.x, post.y - hero.pos.y) / 2)),
				urgent = true,
				shootBall = nil,
			}
		end

		local toGoal = toward(ball.pos, goal)
		local behindDist = ball.radius + hero.radius + 0.5
		local behind = vec2(ball.pos.x - toGoal.x * behindDist, ball.pos.y - toGoal.y * behindDist)
		local rx = hero.pos.x - ball.pos.x
		local ry = hero.pos.y - ball.pos.y
		local ahead = rx * toGoal.x + ry * toGoal.y
		local d = S.hypot(rx, ry)

		-- Lined up behind the ball: shoot it if it is in range.
		local shootBall = nil
		if ahead < 0 and d <= range * 0.9 then
			local toBall = toward(hero.pos, ball.pos)
			if toBall.x * toGoal.x + toBall.y * toGoal.y > 0.93 then
				shootBall = vec2(ball.pos.x - hero.pos.x, ball.pos.y - hero.pos.y)
			end
		end

		if ahead > -0.3 then
			-- On the wrong side: circle around the ball instead of pushing it toward our goal.
			local side = if rx * toGoal.y - ry * toGoal.x >= 0 then 1 else -1
			local around = vec2(behind.x + toGoal.y * side * 1.8, behind.y - toGoal.x * side * 1.8)
			return { move = toward(hero.pos, around), urgent = true, shootBall = shootBall }
		end
		if S.hypot(behind.x - hero.pos.x, behind.y - hero.pos.y) > 0.7 then
			return { move = toward(hero.pos, behind), urgent = true, shootBall = shootBall }
		end
		-- Behind the ball: dribble it toward the goal.
		return { move = toGoal, urgent = true, shootBall = shootBall }
	end

	-- What the mode objective asks of this bot right now.
	local function objectivePlan(world, hero, range)
		local objective = world.objective
		if not objective then
			return nil
		end
		local kind = objective.kind
		if kind == "hill" then
			local pos, radius = objective.zone.pos, objective.zone.radius
			local d = S.hypot(pos.x - hero.pos.x, pos.y - hero.pos.y)
			-- Outside: walk in. Inside: fight, but drift back toward the middle.
			if d > radius - 0.8 then
				return { move = toward(hero.pos, pos), urgent = true, shootBall = nil }
			end
			return { move = toward(hero.pos, pos, d / radius), urgent = false, shootBall = nil }
		elseif kind == "compost" then
			local bin = objective.bins[hero.team].pos
			local nearest = nil
			local nearestDist = math.huge
			for _, bag in objective.bags do
				local d = S.hypot(bag.pos.x - hero.pos.x, bag.pos.y - hero.pos.y)
				if d < nearestDist then
					nearest = bag.pos
					nearestDist = d
				end
			end
			local binDist = S.hypot(bin.x - hero.pos.x, bin.y - hero.pos.y)
			-- Bank the haul when it is worth it, or when the next bag is farther than the bin.
			if hero.carrying >= 3 or (hero.carrying > 0 and (not nearest or nearestDist > binDist)) then
				return { move = toward(hero.pos, bin), urgent = true, shootBall = nil }
			end
			if nearest then
				return { move = toward(hero.pos, nearest), urgent = true, shootBall = nil }
			end
			-- Nothing on the ground: hold the middle where the next bag appears.
			return { move = toward(hero.pos, objective.spawn.pos, 0.6), urgent = false, shootBall = nil }
		elseif kind == "melon" then
			return melonPlan(world, hero, range)
		elseif kind == "potato" then
			return potatoPlan(world, hero)
		elseif kind == "salad" then
			local center, radius = objective.plow.center, objective.plow.radius
			local d = S.hypot(center.x - hero.pos.x, center.y - hero.pos.y)
			-- Stay ahead of the tractor. Otherwise roam around the field and fight whoever comes close.
			if d > radius - 2.5 then
				return { move = toward(hero.pos, center), urgent = true, shootBall = nil }
			end
			local out = toward(center, hero.pos)
			local turn = if hero.id % 2 == 0 then 1 else -1
			return {
				move = vec2(-out.y * turn * 0.8, out.x * turn * 0.8),
				urgent = false,
				shootBall = nil,
				awareness = SALAD_AWARENESS,
			}
		elseif kind == "harvest" then
			return harvestPlan(world, hero)
		end
		return nil
	end

	local rainSpot, crowdDashAim, mineAt

	local function fightInput(world, hero)
		local profile = PROFILES[hero.botLevel]
		local kit = S.KITS[hero.character]
		local range = S.abilityRange(kit.attack)
		local plan = if world.objective then objectivePlan(world, hero, range) else nil
		local planAwareness = if plan and plan.awareness ~= nil then plan.awareness else math.huge
		local awareness = math.min(profile.awareness, planAwareness)
		local target = plan and plan.focus
		if target == nil then
			if profile.focusWeak then
				target = weakestNearby(world, hero, math.min(range * 1.6, awareness), awareness)
			else
				target = S.nearestEnemy(world, hero, awareness)
			end
		end

		if not target then
			if plan then
				local aim = if plan.shootBall ~= nil then plan.shootBall else vec2()
				return {
					move = steerAroundObstacles(world, hero, plan.move),
					aim = aim,
					attack = plan.shootBall ~= nil,
					super = false,
				}
			end
			-- Nobody to fight: push toward the enemy side. Hurt (or a sauce puddle), wait where it is.
			local hurt = profile.retreatHp > 0 and (hero.form ~= "normal" or hero.hp < hero.maxHp * REST_HP)
			return {
				move = if hurt then vec2() else vec2(0, if hero.team == "blue" then -1 else 1),
				aim = vec2(),
				attack = false,
				super = false,
			}
		end

		local dx = target.pos.x - hero.pos.x
		local dy = target.pos.y - hero.pos.y
		local dist = S.hypot(dx, dy)
		if dist == 0 then
			dist = 1 -- `|| 1`
		end
		local dir = vec2(dx / dist, dy / dist)

		-- Melee fighters must get within reach of the swing (measured to the target's edge), and go straight for it.
		local melee = kit.attack.type == "melee"
		-- Shooters stay just outside the reach of a shorter-ranged enemy when their own range allows it.
		local targetIsUnit = unitOf(target) ~= nil
		local enemyRange = if targetIsUnit then 0 else S.abilityRange(S.KITS[target.character].attack)
		local enemyReach = if targetIsUnit then 0 else enemyRange + hero.radius
		local kite = math.min(range * 0.9, math.max(range * 0.7, enemyReach + 1))
		local desired = if melee
			then range + target.radius - 0.4
			else math.max(kite, hero.radius + target.radius + 0.2)
		local radial = if dist > desired + (if melee then 0 else 0.5) then 1 elseif dist < desired - 1.5 then -1 else 0
		-- Sauce puddles chase enemies to slow them; everyone else may back off when hurt...
		-- ...unless running is pointless.
		local pointless = enemyRange >= range
			and not canOutrun(hero, target, dist, enemyRange)
			and not allyNearby(world, hero, RETREAT_COVER_DISTANCE)
		local retreating = hero.form ~= "sauce"
			and profile.retreatHp > 0
			and hero.hp < hero.maxHp * profile.retreatHp
			and not pointless
		if hero.form == "sauce" then
			radial = 1
		elseif retreating then
			radial = -1
		end

		-- Strafe direction flips every couple of seconds, offset per hero.
		local weave = if melee and radial == 1 then MELEE_APPROACH_STRAFE else 1
		local strafe = (if math.sin((world.tick + hero.id * 37) / 25) >= 0 then profile.strafe else -profile.strafe)
			* weave
		local move = vec2(dir.x * radial - dir.y * strafe, dir.y * radial + dir.x * strafe)
		if plan and not retreating and hero.form ~= "sauce" then
			-- The objective comes first; fight on the way (a little strafe so they are not sitting ducks).
			move = if plan.urgent
				then vec2(plan.move.x - dir.y * strafe * 0.35, plan.move.y + dir.x * strafe * 0.35)
				else vec2(move.x + plan.move.x, move.y + plan.move.y)
		end
		if profile.dodge then
			local escape = dodgeIncoming(world, hero)
			if escape ~= nil then
				move = escape
			end
		end

		local r = random(world)
		local aimAt = if profile.lead
			then leadTarget(hero, target, kit.attack)
			else { x = target.pos.x, y = target.pos.y }
		local ax = aimAt.x - hero.pos.x
		local ay = aimAt.y - hero.pos.y
		local aimDist = S.hypot(ax, ay)
		if aimDist == 0 then
			aimDist = dist -- `|| dist`
		end
		local aimAngle = math.atan2(ay, ax) + (r * 2 - 1) * profile.aimJitter

		-- Mostly respect heat, but sometimes get greedy and blow up.
		local tooHot = kit.heat ~= nil and hero.heat >= HEAT_CAUTION and r > 0.15
		-- A spin hits whoever its circle touches; everything else is used from 70% of its range.
		local superReach = if kit.super.type == "spin"
			then kit.super.radius + target.radius - 0.3
			else math.max(S.abilityRange(kit.super) * 0.7, hero.radius + target.radius + 1)
		-- Only easy bots hesitate; the extra roll keeps medium's RNG sequence unchanged.
		local hesitation = if profile.fireChance < 1 or profile.superChance < 1 then random(world) else 0

		if plan and plan.shootBall and not tooHot and hesitation < profile.fireChance then
			-- A clear shot on goal beats shooting at people.
			local ballAngle = math.atan2(plan.shootBall.y, plan.shootBall.x) + (r * 2 - 1) * profile.aimJitter * 0.5
			local ballDist = S.hypot(plan.shootBall.x, plan.shootBall.y)
			return {
				move = steerAroundObstacles(world, hero, move),
				aim = vec2(math.cos(ballAngle) * ballDist, math.sin(ballAngle) * ballDist),
				attack = true,
				super = false,
			}
		end

		local superReady = hero.superCharge >= 1 and hesitation < profile.superChance
		-- A healing rain goes where the bot's side is fighting (often on the bot itself).
		local superZone = if kit.super.type == "projectile" then kit.super.projectile.zone else nil
		local healZone = if superZone and superZone.healPerSecond ~= nil and superZone.healPerSecond ~= 0
			then superZone
			else nil
		if healZone and superReady then
			local spot = rainSpot(world, hero, healZone, S.abilityRange(kit.super), target)
			if spot then
				return { move = steerAroundObstacles(world, hero, move), aim = spot, attack = false, super = true }
			end
		end
		-- A dash that carries enemies along goes for the thickest crowd it can reach.
		if kit.super.type == "dash" and kit.super.carry and superReady then
			local aim = crowdDashAim(world, hero, kit.super, target)
			if aim then
				return { move = steerAroundObstacles(world, hero, move), aim = aim, attack = false, super = true }
			end
		end

		-- Healers: a hurt ally in reach gets the throw when no enemy is, or when the ally is in real trouble.
		local patient = if healRange(kit) > 0 then woundedAlly(world, hero, healRange(kit)) else nil
		if
			patient
			and not tooHot
			and hesitation < profile.fireChance
			and (dist > range + target.radius or patient.hp < patient.maxHp * 0.35)
		then
			return {
				move = steerAroundObstacles(world, hero, move),
				aim = vec2(patient.pos.x - hero.pos.x, patient.pos.y - hero.pos.y),
				attack = true,
				super = hero.superCharge >= 1 and dist <= superReach and hesitation < profile.superChance,
			}
		end

		local inReach = dist <= range * 0.95 + target.radius
		-- Mine layers also plant on the way in: between the bot and an enemy coming closer, where no mine of theirs is yet.
		-- A short-reach enemy about to get on them gets one at their feet instead: to hit them it has to stand on it.
		local layer = kit.attack.type == "projectile" and kit.attack.projectile.mine ~= nil
		local closing = layer
			and enemyRange < range * 0.6
			and dist > enemyReach + target.radius
			and dist <= enemyReach + TRAP_AHEAD
		local mineSpot = nil
		if closing then
			mineSpot = mineAt(world, hero, dir, TRAP_REACH)
		elseif layer and not inReach and dist <= range + MINE_AHEAD then
			mineSpot = mineAt(world, hero, dir, range * 0.85)
		end
		if mineSpot and not tooHot and hesitation < profile.fireChance then
			return { move = steerAroundObstacles(world, hero, move), aim = mineSpot, attack = true, super = false }
		end

		return {
			move = steerAroundObstacles(world, hero, move),
			-- Offset to the target, so lobbed attacks and aimed dashes land on it.
			aim = vec2(math.cos(aimAngle) * aimDist, math.sin(aimAngle) * aimDist),
			attack = inReach and not tooHot and hesitation < profile.fireChance,
			super = superReady and dist <= superReach,
		}
	end

	-- Position of an armed enemy mine (a sprout grown on the ground) that `hero` is about to step on.
	local function enemyMineNear(world, hero)
		for _, p in world.projectiles do
			if not p.mine or not S.mineArmed(p) or p.side == hero.side then
				continue
			end
			if S.hypot(hero.pos.x - p.pos.x, hero.pos.y - p.pos.y) <= p.mine.triggerRadius + hero.radius + MINE_CAUTION then
				return p.pos
			end
		end
		return nil
	end

	-- Where to drop a healing rain: between the enemy and whoever on the bot's side (the bot included)
	-- is closest to it, a little toward the friend so they stand in it. Nil when nobody is fighting.
	function rainSpot(world, hero, zone, range, target)
		local friend = nil
		local friendDist = math.huge
		for _, h in world.heroes do
			if h.side ~= hero.side or not S.isTargetable(h) or unitOf(h) then
				continue
			end
			if S.hypot(h.pos.x - hero.pos.x, h.pos.y - hero.pos.y) > range then
				continue
			end
			local d = S.hypot(target.pos.x - h.pos.x, target.pos.y - h.pos.y)
			if d < friendDist then
				friend = h
				friendDist = d
			end
		end
		if not friend or friendDist > zone.radius + RAIN_FIGHT_DISTANCE then
			return nil
		end
		local k = if friendDist > 1e-6 then math.min(0.5, (zone.radius * 0.6) / friendDist) else 0
		local spot = vec2(
			friend.pos.x + (target.pos.x - friend.pos.x) * k,
			friend.pos.y + (target.pos.y - friend.pos.y) * k
		)
		local offset = vec2(spot.x - hero.pos.x, spot.y - hero.pos.y)
		return if S.hypot(offset.x, offset.y) <= range then offset else nil
	end

	-- Aim for a carrying dash: at the reachable enemy with the most other enemies around it (the final
	-- blast catches them all), a bit past it so it gets carried. Nil when nobody is close enough.
	function crowdDashAim(world, hero, dash, target)
		local crowd = (if dash.endExplosion then dash.endExplosion.radius else 2) * 1.2
		local foes = S.filter(world.heroes, function(h)
			return S.isTargetable(h) and S.isFoe(world, h, hero.side) and not S.isHiddenFrom(world, h, hero.side)
		end)
		local best = target
		local bestScore = -math.huge
		for _, foe in foes do
			local d = S.hypot(foe.pos.x - hero.pos.x, foe.pos.y - hero.pos.y)
			if d > dash.distance * 0.8 then
				continue
			end
			local around = 0
			for _, o in foes do
				if o ~= foe and S.hypot(o.pos.x - foe.pos.x, o.pos.y - foe.pos.y) <= crowd then
					around += 1
				end
			end
			local score = around * 10 - d
			if score > bestScore then
				best = foe
				bestScore = score
			end
		end
		if bestScore == -math.huge then
			return nil
		end
		local dx = best.pos.x - hero.pos.x
		local dy = best.pos.y - hero.pos.y
		local d = S.hypot(dx, dy)
		if d == 0 then
			d = 1 -- `|| 1`
		end
		local reach = math.min(dash.distance, d + DASH_CARRY_EXTRA)
		return vec2((dx / d) * reach, (dy / d) * reach)
	end

	-- Aim offset to plant a mine `reach` ahead of the bot toward `dir`, or nil when a mine of its own is already there.
	function mineAt(world, hero, dir, reach)
		local spot = vec2(hero.pos.x + dir.x * reach, hero.pos.y + dir.y * reach)
		-- Mines still in the air count where they are going to land.
		local function landing(p)
			local speed = S.hypot(p.vel.x, p.vel.y)
			local left = p.range - p.traveled
			return if speed > 0 then vec2(p.pos.x + (p.vel.x / speed) * left, p.pos.y + (p.vel.y / speed) * left) else p.pos
		end
		local taken = S.some(world.projectiles, function(p)
			if not p.mine or p.ownerId ~= hero.id then
				return false
			end
			local at = landing(p)
			return S.hypot(at.x - spot.x, at.y - spot.y) < MINE_SPACING
		end)
		return if taken then nil else vec2(dir.x * reach, dir.y * reach)
	end

	-- Summoned units: go for the nearest enemy and attack from most of their range; with nobody around, tag along with the owner.
	local function summonInput(world, hero)
		local idle = idleInput()
		local still = isStatic(hero)
		local function enemy(h)
			return S.isFoe(world, h, hero.side) and not S.isHiddenFrom(world, h, hero.side) and not S.harvestShielded(world, h)
		end
		local foe = S.nearestTarget(world, hero.pos, enemy, SUMMON_SIGHT)
		if not foe then
			local owner = S.find(world.heroes, function(h)
				return h.id == hero.ownerId and h.alive
			end)
			if still or not owner or S.hypot(owner.pos.x - hero.pos.x, owner.pos.y - hero.pos.y) <= SUMMON_LEASH then
				return idle
			end
			return withMove(idle, steerAroundObstacles(world, hero, toward(hero.pos, owner.pos)))
		end
		local d = S.hypot(foe.pos.x - hero.pos.x, foe.pos.y - hero.pos.y)
		local reach = S.abilityRange(S.KITS[hero.character].attack) + foe.radius
		return {
			move = if not still and d > reach * 0.7
				then steerAroundObstacles(world, hero, toward(hero.pos, foe.pos))
				else vec2(),
			aim = vec2(foe.pos.x - hero.pos.x, foe.pos.y - hero.pos.y),
			attack = d <= reach,
			super = false,
		}
	end

	-- Colheita jungle creatures: rest at home until someone hits them, then fight that hero back.
	-- They give up and walk home (healing there) if the fight drags them, or the target, too far away.
	-- Note: changes `hero.aggroId` (like minions advance their waypoint).
	local function creatureInput(world, hero)
		local idle = idleInput()
		local home = hero.spawn
		local function fromHome(p)
			return S.hypot(p.x - home.x, p.y - home.y)
		end
		local target = nil
		if hero.aggroId ~= nil and hero.aggroId ~= 0 then
			target = S.find(world.heroes, function(h)
				return h.id == hero.aggroId
			end)
		end
		if
			not target
			or not S.isTargetable(target)
			or fromHome(target.pos) > S.JUNGLE_LEASH
			or fromHome(hero.pos) > S.JUNGLE_LEASH + 1
		then
			hero.aggroId = 0
			if fromHome(hero.pos) > 0.3 then
				return withMove(idle, steerAroundObstacles(world, hero, toward(hero.pos, home)))
			end
			return idle
		end
		local d = S.hypot(target.pos.x - hero.pos.x, target.pos.y - hero.pos.y)
		-- Melee reach is measured from the creature's center to the target's edge.
		local reach = S.abilityRange(S.KITS[hero.character].attack) + target.radius - 0.1
		return {
			move = if d > reach - 0.15 then steerAroundObstacles(world, hero, toward(hero.pos, target.pos)) else vec2(),
			aim = vec2(target.pos.x - hero.pos.x, target.pos.y - hero.pos.y),
			attack = d <= reach + 0.1,
			super = false,
		}
	end

	-- Colheita units: structures shoot what is in range (minions first); minions walk their lane and bite what they meet.
	local function unitInput(world, hero)
		if hero.ownerId ~= 0 then
			return summonInput(world, hero)
		end
		local unit = unitOf(hero)
		if unit and unit.neutral then
			return creatureInput(world, hero)
		end
		local idle = idleInput()
		local range = S.abilityRange(S.KITS[hero.character].attack)
		local function enemy(h)
			return S.isFoe(world, h, hero.side) and not S.isHiddenFrom(world, h, hero.side) and not S.harvestShielded(world, h)
		end
		if unit and unit.static then
			local best = nil
			local bestScore = math.huge
			for _, other in world.heroes do
				-- Towers and bases guard the lanes: they never shoot jungle creatures.
				if not S.isTargetable(other) or not enemy(other) or other.side == S.NEUTRAL_SIDE then
					continue
				end
				local d = S.hypot(other.pos.x - hero.pos.x, other.pos.y - hero.pos.y)
				if d > range + other.radius then
					continue
				end
				local score = d + (if other.character == "sprout" then 0 else 100)
				if score < bestScore then
					best = other
					bestScore = score
				end
			end
			if not best then
				return idle
			end
			idle.aim = vec2(best.pos.x - hero.pos.x, best.pos.y - hero.pos.y)
			idle.attack = true
			return idle
		end

		local foe = S.nearestTarget(world, hero.pos, enemy, 4.5)
		if foe then
			local d = S.hypot(foe.pos.x - hero.pos.x, foe.pos.y - hero.pos.y)
			local reach = range + hero.radius + foe.radius
			return {
				move = if d > reach - 0.15 then steerAroundObstacles(world, hero, toward(hero.pos, foe.pos)) else vec2(),
				aim = vec2(foe.pos.x - hero.pos.x, foe.pos.y - hero.pos.y),
				attack = d <= reach + 0.1,
				super = false,
			}
		end
		local objective = world.objective
		if not objective or objective.kind ~= "harvest" or hero.lane < 0 then
			return idle
		end
		local path = S.lanePath(objective, hero.team, hero.lane)
		-- hero.waypoint is a 0-based index (TS value): +1 to index the Luau array.
		local waypoint = path[hero.waypoint + 1]
		if
			waypoint
			and hero.waypoint < #path - 1
			and S.hypot(waypoint.x - hero.pos.x, waypoint.y - hero.pos.y) < 1.2
		then
			hero.waypoint += 1
			waypoint = path[hero.waypoint + 1]
		end
		if not waypoint then
			return idle
		end
		return withMove(idle, steerAroundObstacles(world, hero, toward(hero.pos, waypoint)))
	end

	local function botInput(world, hero)
		if unitOf(hero) then
			return unitInput(world, hero)
		end
		local input = fightInput(world, hero)
		-- Chaos marks on the ground: get out first (they hit everyone, and hard).
		local notice = if PROFILES[hero.botLevel].fireChance < 1
			then EASY_CHAOS_NOTICE_SECONDS * S.TICK_RATE
			else math.huge
		local strike = nil
		if world.chaos and #world.chaos.strikes > 0 then
			strike = S.chaosStrikeAt(world, hero.pos, hero.radius + 0.6, notice)
		end
		if not strike then
			-- Burning ground of the other side: step out of it (easy bots stand there and cook).
			local careful = PROFILES[hero.botLevel].fireChance >= 1
			local fire = nil
			if careful then
				fire = S.find(world.zones, function(z)
					return z.damagePerSecond > 0 and z.side ~= hero.side and S.inZone(z, hero)
				end)
			end
			-- Enemy mines on the ground are visible: step around them too (easy bots walk right over them).
			local hazard = if fire then fire.pos elseif careful then enemyMineNear(world, hero) else nil
			if not hazard then
				return input
			end
			local fx = hero.pos.x - hazard.x
			local fy = hero.pos.y - hazard.y
			local fd = S.hypot(fx, fy)
			local out = if fd > 1e-3 then vec2(fx / fd, fy / fd) else vec2(if hero.id % 2 == 0 then 1 else -1, 0)
			return withMove(input, steerAroundObstacles(world, hero, out))
		end
		local dx = hero.pos.x - strike.pos.x
		local dy = hero.pos.y - strike.pos.y
		local d = S.hypot(dx, dy)
		-- Dead center: pick a side per hero.
		local away = if d > 1e-3 then vec2(dx / d, dy / d) else vec2(if hero.id % 2 == 0 then 1 else -1, 0)
		return withMove(input, steerAroundObstacles(world, hero, away))
	end

	-- What the bot does this tick. The move is clamped to length 1, like a player's stick: a bot never
	-- walks faster than a person with the same character could.
	function S.computeBotInput(world, hero)
		local input = botInput(world, hero)
		return withMove(input, S.clampLength(input.move, 1))
	end
end
