--!nocheck
-- Port of packages/sim/src/world.ts
-- World state, hero spawning and the fixed-tick `step`.
--
-- Hero fields (same names as the TS `Hero`): id, character, team, side, bot, botLevel, pos, spawn,
-- vel, facing, faceLockTicks, radius, hp, maxHp, alive, respawnTicks, ammo, attackCooldownTicks,
-- superCharge, ticksSinceCombat, ticksSinceFire, kills, deaths, input, dash?, pull?, spinTicks,
-- spinElapsed, dizzyTicks, form, formTicks, heat, jamTicks, revealTicks, status?, ownerId,
-- lifeTicks, cloakTicks, carrying, lane (0-based, -1 = none), waypoint (0-based), aggroId, level.
-- `dash`, `pull` and `status` are nil when the TS value is null.
--
-- World fields: tick, arena, heroes, projectiles, zones, obstacles, bushes, match?, objective?,
-- chaos?, events, nextId, rngState.
--
-- Projectiles also carry `allyHeal` (life given to each ally it passes through, 0: none), `mine`
-- (the MineSpec of a lobbed mine, nil otherwise), `parked` (sitting on the ground as a mine) and
-- `mineTicks` (ticks since it parked). Zones carry `healPerSecond` (0: does not heal) and
-- `slowsAllies`. Statuses: "shrink" (ET Cientista) or "soaked" (Robô Irrigador).
-- Event `{ type = "mine-planted", kind, pos }`: a lobbed mine landed and buried itself.
return function(S)
	-- Arena is a rectangle centered on the origin. Blue base sits at +y, red at -y.
	S.DEFAULT_ARENA = { width = 30, height = 50 }

	function S.emptyInput()
		return { move = S.vec2(), aim = S.vec2(), attack = false, super = false }
	end

	-- Side number of a team (see `Hero.side`).
	function S.teamSide(team)
		return if team == "blue" then 0 else 1
	end
	-- Free-for-all sides start here so they never collide with team sides.
	S.FREE_FOR_ALL_SIDE = 100
	-- Side of the Colheita jungle creatures: nobody's team.
	S.NEUTRAL_SIDE = 2

	function S.createWorld(options)
		options = options or {}
		local layout, mode = options.layout, options.mode
		local objectiveKind = if mode then S.MODES[mode].objective else nil
		local seed = if options.seed ~= nil then options.seed else 1

		local arena
		if layout then
			arena = { width = layout.width, height = layout.height }
		elseif options.arena ~= nil then
			arena = options.arena
		else
			arena = S.DEFAULT_ARENA
		end

		local obstacles = {}
		local bushes = {}
		if layout then
			for i, o in layout.obstacles do
				obstacles[i] = table.clone(o)
			end
			for i, b in layout.bushes do
				bushes[i] = { pos = S.vec2(b.pos.x, b.pos.y), radius = b.radius }
			end
		end

		-- Same evaluation order as the TS object literal: match, objective, chaos.
		local match = if mode then S.createMatch(mode) else nil
		local objective = nil
		if mode and objectiveKind then
			objective = S.createObjective(objectiveKind, if layout ~= nil then layout else S.layoutFor(mode))
		end
		local chaos = nil
		if mode and S.chaosEnabled(mode) then
			chaos = S.createChaos(seed)
		end

		local world = {
			tick = 0,
			arena = arena,
			heroes = {},
			projectiles = {},
			zones = {},
			obstacles = obstacles,
			bushes = bushes,
			match = match,
			objective = objective,
			chaos = chaos,
			events = {},
			nextId = 1,
			rngState = seed,
		}
		if world.objective and world.objective.kind == "harvest" then
			S.spawnStructures(world, world.objective)
		end
		return world
	end

	-- Life of a hero at full health: its character's, times the mode's multiplier and its level's power.
	local function fullHp(world, hero)
		local stats = S.CHARACTERS[hero.character]
		local modeMultiplier = 1
		if world.match and not stats.unit then
			local m = S.MODES[world.match.mode].hpMultiplier
			modeMultiplier = if m ~= nil then m else 1
		end
		return S.round(stats.maxHp * modeMultiplier * S.levelPower(hero.level))
	end

	function S.spawnHero(world, character, team, pos, options)
		options = options or {}
		local stats = S.CHARACTERS[character]
		local id = world.nextId
		world.nextId += 1

		-- A summoned unit fights for whoever summoned it (in free-for-all too).
		local side
		if options.owner then
			side = options.owner.side
		elseif stats.unit and stats.unit.neutral then
			side = S.NEUTRAL_SIDE
		elseif world.match and S.MODES[world.match.mode].freeForAll then
			side = S.FREE_FOR_ALL_SIDE + id
		else
			side = S.teamSide(team)
		end

		local hero = {
			id = id,
			character = character,
			team = team,
			side = side,
			bot = if options.bot ~= nil then options.bot else false,
			botLevel = if options.botLevel ~= nil then options.botLevel else "medium",
			pos = S.vec2(pos.x, pos.y),
			spawn = S.vec2(pos.x, pos.y),
			vel = S.vec2(),
			facing = if team == "blue" then -math.pi / 2 else math.pi / 2,
			faceLockTicks = 0,
			radius = stats.radius,
			hp = stats.maxHp,
			maxHp = stats.maxHp,
			alive = true,
			respawnTicks = 0,
			ammo = S.KITS[character].maxAmmo,
			attackCooldownTicks = 0,
			superCharge = 0,
			ticksSinceCombat = 0,
			ticksSinceFire = 0,
			kills = 0,
			deaths = 0,
			input = S.emptyInput(),
			dash = nil,
			pull = nil,
			spinTicks = 0,
			spinElapsed = 0,
			dizzyTicks = 0,
			form = "normal",
			formTicks = 0,
			heat = 0,
			jamTicks = 0,
			revealTicks = 0,
			cloakTicks = 0,
			status = nil,
			ownerId = if options.owner then options.owner.id else 0,
			lifeTicks = if options.lifeTicks ~= nil then options.lifeTicks else 0,
			carrying = 0,
			lane = -1,
			waypoint = 0,
			aggroId = 0,
			level = if stats.unit then 1 else S.clampLevel(if options.level ~= nil then options.level else 1),
		}
		local hp = fullHp(world, hero)
		hero.maxHp = hp
		hero.hp = hp
		table.insert(world.heroes, hero)
		return hero
	end

	-- Changes a hero's level mid-match (a player taking a bot's seat): its life keeps the same share.
	function S.setHeroLevel(world, hero, level)
		if S.CHARACTERS[hero.character].unit then
			return
		end
		local nextLevel = S.clampLevel(level)
		if nextLevel == hero.level then
			return
		end
		local share = if hero.maxHp > 0 then hero.hp / hero.maxHp else 1
		hero.level = nextLevel
		hero.maxHp = fullHp(world, hero)
		if hero.alive then
			hero.hp = math.max(1, S.round(hero.maxHp * share))
		end
	end

	function S.findHero(world, id)
		for _, h in world.heroes do
			if h.id == id then
				return h
			end
		end
		return nil
	end

	function S.setHeroInput(world, id, input)
		local hero = S.findHero(world, id)
		if not hero then
			return
		end
		local merged = S.emptyInput()
		for k, v in input or {} do
			merged[k] = v
		end
		merged.move = S.clampLength(merged.move, 1)
		hero.input = merged
	end

	local function applyKnockback(hero)
		if hero.vel.x == 0 and hero.vel.y == 0 then
			return
		end
		hero.pos.x += hero.vel.x * S.DT
		hero.pos.y += hero.vel.y * S.DT
		hero.vel.x *= S.KNOCKBACK_DAMPING
		hero.vel.y *= S.KNOCKBACK_DAMPING
		if S.length(hero.vel) < 0.05 then
			hero.vel = S.vec2()
		end
	end

	local function solid(h)
		return h.alive and h.form == "normal"
	end

	local function isStatic(h)
		local unit = S.CHARACTERS[h.character].unit
		return unit ~= nil and not not unit.static
	end

	-- Pushes overlapping solid heroes apart equally. Fixed iteration order keeps it deterministic.
	local function separateHeroes(world)
		local heroes = world.heroes
		local i = 1
		while i <= #heroes do
			local j = i + 1
			while j <= #heroes do
				local a = heroes[i]
				local b = heroes[j]
				j += 1
				if not solid(a) or not solid(b) then
					continue
				end
				-- Structures do not budge: the other one takes the whole push.
				local aStatic = isStatic(a)
				local bStatic = isStatic(b)
				if aStatic and bStatic then
					continue
				end
				local dx = b.pos.x - a.pos.x
				local dy = b.pos.y - a.pos.y
				local minDist = a.radius + b.radius
				local distSq = dx * dx + dy * dy
				if distSq >= minDist * minDist then
					continue
				end
				local dist = math.sqrt(distSq)
				-- Exactly stacked heroes: push along x so the result is deterministic.
				local nx = if dist > 0 then dx / dist else 1
				local ny = if dist > 0 then dy / dist else 0
				local overlap = minDist - dist
				local pushA = if aStatic then 0 elseif bStatic then overlap else overlap / 2
				local pushB = overlap - pushA
				a.pos.x -= nx * pushA
				a.pos.y -= ny * pushA
				b.pos.x += nx * pushB
				b.pos.y += ny * pushB
			end
			i += 1
		end
	end

	-- Iterates `list` like a JS for-of: by index, re-reading the length every time, so elements
	-- pushed during the loop are visited too.
	local function forOf(list, fn)
		local i = 1
		while i <= #list do
			fn(list[i])
			i += 1
		end
	end

	-- Advances the world by exactly one fixed tick (DT seconds).
	function S.step(world)
		world.events = {}
		if world.match and world.match.phase == "ended" then
			world.tick += 1
			return
		end
		forOf(world.heroes, function(hero)
			S.updateHeroTimers(world, hero)
			if hero.bot and hero.alive then
				hero.input = S.computeBotInput(world, hero)
			end
		end)
		forOf(world.heroes, function(hero)
			if not hero.alive then
				return
			end
			S.updateHeroMovement(world, hero)
			S.handleAttacks(world, hero)
			S.updateSpin(world, hero)
		end)
		forOf(world.heroes, function(hero)
			if hero.alive then
				applyKnockback(hero)
			end
		end)
		separateHeroes(world)
		forOf(world.heroes, function(hero)
			if hero.alive and hero.form == "normal" then
				S.resolveObstacles(world.obstacles, hero.pos, hero.radius)
			end
			S.clampToArena(world.arena, hero)
		end)
		S.updateZones(world)
		S.updateProjectiles(world)
		S.updateSummons(world)
		S.updateObjective(world)
		S.updateChaos(world)
		S.updateMatch(world)
		world.tick += 1
	end

	function S.clampToArena(arena, hero)
		local halfW = arena.width / 2 - hero.radius
		local halfH = arena.height / 2 - hero.radius
		hero.pos.x = S.clamp(hero.pos.x, -halfW, halfW)
		hero.pos.y = S.clamp(hero.pos.y, -halfH, halfH)
	end
end
