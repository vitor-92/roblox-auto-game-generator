--!nocheck
-- Port of packages/sim/src/objective.ts
-- Mode objectives beyond knockouts (design doc 6.3):
-- - hill (Rei da Horta): a team alone in the central zone fills its bar.
-- - compost (Caça ao Adubo): pick up compost bags in the middle, deliver them to your bin.
-- - melon (Melancia de Futebol): push the watermelon into the enemy goal.
-- - potato (Batata Quente): see potato.luau.
-- - salad (Salada Mista): free-for-all inside a shrinking plowed circle, see plow.luau.
-- - harvest (Colheita, MOBA): structures, minion waves and lanes, see harvest.luau.
--
-- The objective is plain data on the world, updated once per tick by `updateObjective`.
-- Abilities call `kickBall`/`pushBallFrom` so every attack can move the melon.
-- JS `null` fields (holder, lastTouch...) are simply absent (nil).
return function(S)
	-- Tuning ------------------------------------------------------------------

	-- A bag appears in the middle this often while fewer than MAX_BAGS_ON_GROUND lie there.
	S.BAG_SPAWN_SECONDS = 4
	S.MAX_BAGS_ON_GROUND = 5
	-- Extra reach beyond the hero's radius to pick up a bag.
	S.BAG_PICKUP_REACH = 0.4
	S.BALL_RADIUS = 0.8
	-- Ball speed is multiplied by this every tick (rolling friction).
	S.BALL_FRICTION = 0.985
	S.BALL_MAX_SPEED = 20
	-- Fraction of speed kept when bouncing off walls and obstacles.
	S.BALL_RESTITUTION = 0.75
	S.KICKOFF_SECONDS = 1.5
	-- Spinning heroes (the Blender) bat the ball away at this speed.
	local SPIN_KICK_SPEED = 13

	local function copyCircle(c)
		return { pos = S.vec2(c.pos.x, c.pos.y), radius = c.radius }
	end

	local function otherTeam(team)
		return if team == "blue" then "red" else "blue"
	end

	-- Can hold the hill, carry bags and kick the ball: summoned units cannot.
	local function isActive(hero)
		return hero.alive and hero.form == "normal" and hero.ownerId == 0
	end

	local function random(world)
		local r = S.nextRandom(world.rngState)
		world.rngState = r.state
		return r.value
	end

	function S.createObjective(kind, layout)
		if kind == "hill" then
			return {
				kind = kind,
				zone = copyCircle(if layout.hill ~= nil then layout.hill else { pos = S.vec2(), radius = 3.2 }),
				progress = { blue = 0, red = 0 },
				holder = nil,
				contested = false,
			}
		elseif kind == "compost" then
			local halfH = layout.height / 2
			local bins = layout.bins
			return {
				kind = kind,
				bins = {
					blue = copyCircle(if bins and bins.blue ~= nil then bins.blue else { pos = S.vec2(0, halfH - 4), radius = 1.7 }),
					red = copyCircle(if bins and bins.red ~= nil then bins.red else { pos = S.vec2(0, -halfH + 4), radius = 1.7 }),
				},
				spawn = copyCircle(if layout.compostSpawn ~= nil then layout.compostSpawn else { pos = S.vec2(), radius = 3.6 }),
				bags = {},
				spawnTicks = 0,
			}
		elseif kind == "melon" then
			return {
				kind = kind,
				ball = { pos = S.vec2(), vel = S.vec2(), radius = S.BALL_RADIUS },
				goalHalfWidth = if layout.goalHalfWidth ~= nil then layout.goalHalfWidth else 3,
				kickoffTicks = 0,
				lastTouch = nil,
			}
		elseif kind == "potato" then
			return S.createPotato()
		elseif kind == "salad" then
			local plow = if layout.plow ~= nil then layout.plow else { center = S.vec2(), startRadius = 23, endRadius = 3.5 }
			return {
				kind = kind,
				plow = S.createPlow(plow.center, plow.startRadius, plow.endRadius, S.SALAD_PLOW_DELAY_SECONDS, S.SALAD_PLOW_SECONDS),
				alive = 0,
			}
		elseif kind == "harvest" then
			return S.createHarvest(layout)
		end
		return nil
	end

	-- Hill / compost / melon updates are defined below; forward-declared locals.
	local updateHill, updateCompost, updateMelon

	-- Runs once per tick, after movement and projectiles, before the match rules.
	function S.updateObjective(world)
		local objective = world.objective
		if not objective then
			return
		end
		local kind = objective.kind
		if kind == "hill" then
			updateHill(world, objective)
		elseif kind == "compost" then
			updateCompost(world, objective)
		elseif kind == "melon" then
			updateMelon(world, objective)
		elseif kind == "potato" then
			S.updatePotato(world, objective)
		elseif kind == "salad" then
			S.updateSalad(world, objective)
		elseif kind == "harvest" then
			S.updateHarvest(world, objective)
		end
	end

	-- Hooks called by combat and movement --------------------------------------

	local function objectiveKind(world)
		return world.objective and world.objective.kind
	end

	-- After `target` lost `dealt` HP to `sourceId` (0 = nobody). Runs before the knockout is handled.
	function S.onDamaged(world, target, dealt, sourceId)
		local kind = objectiveKind(world)
		if kind == "potato" then
			S.onPotatoDamaged(world, world.objective, target, sourceId)
		elseif kind == "harvest" then
			S.onHarvestDamaged(world, target, dealt, sourceId)
		end
	end

	-- When `hero` is knocked out by `sourceId` (0 = nobody).
	function S.onKnockout(world, hero, sourceId)
		if sourceId == nil then
			sourceId = 0
		end
		S.dropCarried(world, hero)
		local kind = objectiveKind(world)
		if kind == "potato" then
			S.onPotatoKnockout(world, world.objective, hero)
		elseif kind == "harvest" then
			S.onHarvestKnockout(world, world.objective, hero, sourceId)
		end
	end

	-- Damage multiplier for hits by `sourceId` (the Slug Queen's blessing in Colheita).
	function S.damageMultiplier(world, sourceId)
		return if objectiveKind(world) == "harvest" then S.harvestDamageMultiplier(world, world.objective, sourceId) else 1
	end

	-- True when the target cannot be damaged right now (a Horta Mãe behind standing scarecrows).
	function S.isShielded(world, target)
		return objectiveKind(world) == "harvest" and S.harvestShielded(world, target)
	end

	-- Speed multiplier from the objective (the potato holder runs a bit faster).
	function S.objectiveSpeed(world, hero)
		return if objectiveKind(world) == "potato" then S.potatoSpeed(world.objective, hero) else 1
	end

	-- Rei da Horta ----------------------------------------------------------------

	function S.heroOnHill(zone, hero)
		return isActive(hero) and S.hypot(hero.pos.x - zone.pos.x, hero.pos.y - zone.pos.y) <= zone.radius
	end

	function updateHill(world, hill)
		local blue = false
		local red = false
		for _, hero in world.heroes do
			if not S.heroOnHill(hill.zone, hero) then
				continue
			end
			if hero.team == "blue" then
				blue = true
			else
				red = true
			end
		end
		hill.contested = blue and red
		hill.holder = if hill.contested then nil elseif blue then "blue" elseif red then "red" else nil
		if not hill.holder then
			return
		end
		hill.progress[hill.holder] += 1
		if world.match then
			world.match.score[hill.holder] = math.floor(hill.progress[hill.holder] / S.TICK_RATE)
		end
	end

	-- Caça ao Adubo ---------------------------------------------------------------

	function updateCompost(world, compost)
		compost.spawnTicks -= 1
		if compost.spawnTicks <= 0 then
			compost.spawnTicks = S.round(S.BAG_SPAWN_SECONDS * S.TICK_RATE)
			if #compost.bags < S.MAX_BAGS_ON_GROUND then
				local angle = random(world) * math.pi * 2
				local dist = math.sqrt(random(world)) * compost.spawn.radius
				local pos = S.vec2(compost.spawn.pos.x + math.cos(angle) * dist, compost.spawn.pos.y + math.sin(angle) * dist)
				S.resolveObstacles(world.obstacles, pos, 0.4)
				local id = world.nextId
				world.nextId += 1
				table.insert(compost.bags, { id = id, pos = pos })
				table.insert(world.events, { type = "bag-spawn", pos = S.vec2(pos.x, pos.y) })
			end
		end

		for _, hero in world.heroes do
			if not isActive(hero) then
				continue
			end
			-- Pick up every bag in reach.
			local reach = hero.radius + S.BAG_PICKUP_REACH
			local before = #compost.bags
			compost.bags = S.filter(compost.bags, function(bag)
				return S.hypot(bag.pos.x - hero.pos.x, bag.pos.y - hero.pos.y) > reach
			end)
			local picked = before - #compost.bags
			if picked > 0 then
				hero.carrying += picked
				table.insert(world.events, { type = "pickup", heroId = hero.id, count = picked })
			end
			-- Deliver everything at your own bin.
			local bin = compost.bins[hero.team]
			if hero.carrying > 0 and S.hypot(bin.pos.x - hero.pos.x, bin.pos.y - hero.pos.y) <= bin.radius + hero.radius then
				local count = hero.carrying
				hero.carrying = 0
				if world.match then
					world.match.score[hero.team] += count
				end
				table.insert(world.events, {
					type = "deliver",
					heroId = hero.id,
					team = hero.team,
					count = count,
					pos = S.vec2(bin.pos.x, bin.pos.y),
				})
			end
		end
	end

	-- A knocked-out hero spills what they carried around where they fell.
	function S.dropCarried(world, hero)
		local objective = world.objective
		local count = hero.carrying or 0
		hero.carrying = 0
		if not objective or objective.kind ~= "compost" or count <= 0 then
			return
		end
		local halfW = world.arena.width / 2 - 0.5
		local halfH = world.arena.height / 2 - 0.5
		for i = 0, count - 1 do
			local angle = (i / count) * math.pi * 2 + hero.id
			local dist = if count == 1 then 0 else 0.9 + (i % 2) * 0.5
			local pos = S.vec2(
				math.max(-halfW, math.min(halfW, hero.pos.x + math.cos(angle) * dist)),
				math.max(-halfH, math.min(halfH, hero.pos.y + math.sin(angle) * dist))
			)
			S.resolveObstacles(world.obstacles, pos, 0.4)
			local id = world.nextId
			world.nextId += 1
			table.insert(objective.bags, { id = id, pos = pos })
		end
		table.insert(world.events, { type = "drop", heroId = hero.id, count = count, pos = S.vec2(hero.pos.x, hero.pos.y) })
	end

	-- Melancia de Futebol ----------------------------------------------------------

	-- The y of the goal line each team defends: blue at +y, red at -y.
	function S.goalLineY(world, team)
		return if team == "blue" then world.arena.height / 2 else -world.arena.height / 2
	end

	local function capBallSpeed(ball)
		local speed = S.hypot(ball.vel.x, ball.vel.y)
		if speed <= S.BALL_MAX_SPEED then
			return
		end
		ball.vel.x *= S.BALL_MAX_SPEED / speed
		ball.vel.y *= S.BALL_MAX_SPEED / speed
	end

	-- Adds velocity to the ball (shots, swings). Ignored during kickoff. `team` may be nil.
	function S.kickBall(world, nx, ny, impulse, team)
		local objective = world.objective
		if not objective or objective.kind ~= "melon" or objective.kickoffTicks > 0 then
			return
		end
		local ball = objective.ball
		ball.vel.x += nx * impulse
		ball.vel.y += ny * impulse
		capBallSpeed(ball)
		if team then
			objective.lastTouch = team
		end
	end

	-- Explosions shove the ball outward like they shove heroes.
	function S.pushBallFrom(world, at, radius, impulse, team)
		local ball = S.ballOf(world)
		if not ball then
			return
		end
		local dx = ball.pos.x - at.x
		local dy = ball.pos.y - at.y
		local d = S.hypot(dx, dy)
		if d > radius + ball.radius then
			return
		end
		if d < 1e-6 then
			S.kickBall(world, 0, if team == "red" then 1 else -1, impulse, team)
		else
			S.kickBall(world, dx / d, dy / d, impulse, team)
		end
	end

	function S.ballOf(world)
		local objective = world.objective
		return if objective and objective.kind == "melon" then objective.ball else nil
	end

	-- How hard a hero touching the ball sends it along `n` (unit vector from hero to ball).
	local function contactKick(hero, nx, ny)
		if hero.dash then
			local ability = S.KITS[hero.character][hero.dash.ability]
			return if ability.type == "dash" then ability.speed * 0.9 else 0
		end
		if hero.spinTicks > 0 then
			return SPIN_KICK_SPEED
		end
		local sign = if hero.dizzyTicks > 0 then -1 else 1
		local toward = sign * (hero.input.move.x * nx + hero.input.move.y * ny)
		-- Walking into the ball dribbles it a bit faster than you walk; standing still just blocks it.
		return if toward > 0 then toward * S.CHARACTERS[hero.character].speed * 1.4 + 1 else 0
	end

	local function scoreGoal(world, melon, team)
		table.insert(world.events, { type = "goal", team = team, pos = S.vec2(melon.ball.pos.x, melon.ball.pos.y) })
		if world.match then
			world.match.score[team] += 1
		end
		melon.ball.pos = S.vec2()
		melon.ball.vel = S.vec2()
		melon.kickoffTicks = S.round(S.KICKOFF_SECONDS * S.TICK_RATE)
		melon.lastTouch = nil
		-- Everyone back to their side for the kickoff.
		for _, hero in world.heroes do
			if not hero.alive then
				continue
			end
			hero.pos = S.vec2(hero.spawn.x, hero.spawn.y)
			hero.vel = S.vec2()
			hero.dash = nil
			hero.pull = nil
		end
	end

	function updateMelon(world, melon)
		local ball = melon.ball
		if melon.kickoffTicks > 0 then
			melon.kickoffTicks -= 1
			ball.pos = S.vec2()
			ball.vel = S.vec2()
			return
		end

		for _, hero in world.heroes do
			if not isActive(hero) then
				continue
			end
			local dx = ball.pos.x - hero.pos.x
			local dy = ball.pos.y - hero.pos.y
			local d = S.hypot(dx, dy)
			local minDist = ball.radius + hero.radius
			if d >= minDist then
				continue
			end
			local nx = if d > 1e-6 then dx / d else math.cos(hero.facing)
			local ny = if d > 1e-6 then dy / d else math.sin(hero.facing)
			ball.pos.x = hero.pos.x + nx * minDist
			ball.pos.y = hero.pos.y + ny * minDist
			local kick = contactKick(hero, nx, ny)
			local along = ball.vel.x * nx + ball.vel.y * ny
			-- Bounce off a hero standing still; never slow down a ball already rolling away faster.
			local target = math.max(kick, if along < 0 then -along * S.BALL_RESTITUTION else along)
			ball.vel.x += nx * (target - along)
			ball.vel.y += ny * (target - along)
			melon.lastTouch = hero.team
		end
		capBallSpeed(ball)

		ball.pos.x += ball.vel.x * S.DT
		ball.pos.y += ball.vel.y * S.DT
		ball.vel.x *= S.BALL_FRICTION
		ball.vel.y *= S.BALL_FRICTION
		if S.hypot(ball.vel.x, ball.vel.y) < 0.05 then
			ball.vel = S.vec2()
		end

		local blocked = S.resolveObstacles(world.obstacles, ball.pos, ball.radius)
		if blocked.x then
			ball.vel.x = -ball.vel.x * S.BALL_RESTITUTION
		end
		if blocked.y then
			ball.vel.y = -ball.vel.y * S.BALL_RESTITUTION
		end

		local halfW = world.arena.width / 2 - ball.radius
		local halfH = world.arena.height / 2 - ball.radius
		if math.abs(ball.pos.x) > halfW then
			ball.pos.x = S.sign(ball.pos.x) * halfW
			ball.vel.x = -ball.vel.x * S.BALL_RESTITUTION
		end
		local inMouth = math.abs(ball.pos.x) < melon.goalHalfWidth - ball.radius * 0.25
		if inMouth and math.abs(ball.pos.y) > world.arena.height / 2 then
			-- Crossed the end line between the posts: the team defending that line concedes.
			local conceding = if ball.pos.y > 0 then "blue" else "red"
			scoreGoal(world, melon, otherTeam(conceding))
			return
		end
		if not inMouth and math.abs(ball.pos.y) > halfH then
			ball.pos.y = S.sign(ball.pos.y) * halfH
			ball.vel.y = -ball.vel.y * S.BALL_RESTITUTION
		end

		-- Overtime about to run out with no golden goal: the team attacking wins, that is, whoever has the
		-- melon in the other team's half (blue defends +y). Dead on the center line it is a draw after all.
		local match = world.match
		if
			match
			and match.phase == "overtime"
			and match.ticksLeft <= 1
			and match.score.blue == match.score.red
			and ball.pos.y ~= 0
		then
			S.endMatch(world, if ball.pos.y < 0 then "blue" else "red", nil)
		end
	end
end
