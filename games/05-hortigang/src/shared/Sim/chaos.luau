--!nocheck
-- Port of packages/sim/src/chaos.ts
-- Chaos events (game design section 7): every 60–90 s something falls from
-- the sky. Each event is announced 3 s before the first impact with marks on
-- the ground (the `strikes`), so it is dangerous but avoidable. Damage is
-- neutral: it hits every team, and knockouts count like any other.
--
--  - Chuva de abóboras: pumpkins land one after another, some near heroes,
--    some anywhere.
--  - Pisada do Fazendeiro: one giant boot stomps a big area around a hero.
--
-- ChaosState = { nextAt, kind (nil when no event is under way), strikes = {{pos, radius, at}}, rngState }
return function(S)
	S.CHAOS_MIN_SECONDS = 60
	S.CHAOS_MAX_SECONDS = 90
	-- Time between the announcement (marks appear) and the first impact.
	S.CHAOS_WARNING_SECONDS = 3

	S.PUMPKIN_COUNT = 7
	-- Pumpkins aimed near a hero; the rest land anywhere.
	local PUMPKINS_NEAR_HEROES = 4
	local PUMPKIN_GAP_SECONDS = 0.3
	S.PUMPKIN = { radius = 2.2, damage = 1100, knockback = 6 }
	S.STOMP = { radius = 3.6, damage = 2200, knockback = 12 }
	-- Strikes stay this far inside the fence.
	local EDGE_MARGIN = 2

	local U32 = 4294967296

	-- Chaos is on in every mode except Colheita (a long MOBA with its own threats).
	function S.chaosEnabled(mode)
		return S.MODES[mode].chaos ~= false
	end

	local function random(chaos)
		local r = S.nextRandom(chaos.rngState)
		chaos.rngState = r.state
		return r.value
	end

	local function nextDelay(chaos)
		return S.round((S.CHAOS_MIN_SECONDS + random(chaos) * (S.CHAOS_MAX_SECONDS - S.CHAOS_MIN_SECONDS)) * S.TICK_RATE)
	end

	function S.createChaos(seed)
		-- `(seed ^ 0x5bd1e995) >>> 0 || 1`: JS ToInt32 truncates and wraps the seed mod 2^32.
		local s = S.trunc(seed) % U32
		local state = bit32.bxor(s, 0x5bd1e995)
		if state == 0 then
			state = 1
		end
		local chaos = { nextAt = 0, kind = nil, strikes = {}, rngState = state }
		chaos.nextAt = nextDelay(chaos)
		return chaos
	end

	local function inside(world, pos)
		local hw = world.arena.width / 2 - EDGE_MARGIN
		local hh = world.arena.height / 2 - EDGE_MARGIN
		return S.vec2(math.max(-hw, math.min(hw, pos.x)), math.max(-hh, math.min(hh, pos.y)))
	end

	local function announce(world, chaos)
		local function rand()
			return random(chaos)
		end
		local kind = if rand() < 0.5 then "pumpkin-rain" else "farmer-stomp"
		local first = world.tick + S.round(S.CHAOS_WARNING_SECONDS * S.TICK_RATE)
		local targets = S.filter(world.heroes, function(h)
			return h.alive and not S.CHARACTERS[h.character].unit
		end)
		local function pick()
			-- Always draws, even with no targets (then it is nil, like JS undefined). +1: 1-based.
			return targets[math.floor(rand() * #targets) + 1]
		end
		-- Random draws in the same order as the JS argument evaluation (x first, then y).
		local function near(pos, spread)
			local x = pos.x + (rand() * 2 - 1) * spread
			local y = pos.y + (rand() * 2 - 1) * spread
			return inside(world, S.vec2(x, y))
		end
		local function anywhere()
			local x = (rand() - 0.5) * world.arena.width
			local y = (rand() - 0.5) * world.arena.height
			return inside(world, S.vec2(x, y))
		end

		if kind == "farmer-stomp" then
			local target = pick()
			chaos.strikes = { { pos = if target then near(target.pos, 1.5) else anywhere(), radius = S.STOMP.radius, at = first } }
		else
			local strikes = {}
			for i = 0, S.PUMPKIN_COUNT - 1 do
				local target = if i < PUMPKINS_NEAR_HEROES then pick() else nil
				table.insert(strikes, {
					pos = if target then near(target.pos, 2.5) else anywhere(),
					radius = S.PUMPKIN.radius,
					at = first + S.round(i * PUMPKIN_GAP_SECONDS * S.TICK_RATE),
				})
			end
			chaos.strikes = strikes
		end
		chaos.kind = kind
		table.insert(world.events, {
			type = "chaos-warning",
			kind = kind,
			strikes = S.map(chaos.strikes, function(s)
				local c = table.clone(s)
				c.pos = S.vec2(s.pos.x, s.pos.y)
				return c
			end),
		})
	end

	-- Announces events when due and lands their strikes. Runs every tick of a match in progress.
	function S.updateChaos(world)
		local chaos = world.chaos
		if not chaos or not world.match or world.match.phase == "ended" then
			return
		end

		if world.tick >= chaos.nextAt and chaos.kind == nil then
			announce(world, chaos)
		end

		while #chaos.strikes > 0 and chaos.strikes[1].at <= world.tick do
			local strike = table.remove(chaos.strikes, 1)
			local spec = if chaos.kind == "farmer-stomp" then S.STOMP else S.PUMPKIN
			local kind = if chaos.kind == "farmer-stomp" then "farmer-stomp" else "pumpkin-smash"
			-- Side -1 and no owner: hits everybody, credits nobody.
			local s = table.clone(spec)
			s.radius = strike.radius
			S.explodeAt(world, strike.pos, s, -1, 0, false, kind)
		end
		if chaos.kind ~= nil and #chaos.strikes == 0 then
			chaos.kind = nil
			chaos.nextAt = world.tick + nextDelay(chaos)
		end
	end

	-- The marked strike `pos` is inside (with `margin`) that lands within `withinTicks`, if any.
	-- Bots use it to step out of the way.
	function S.chaosStrikeAt(world, pos, margin, withinTicks)
		if withinTicks == nil then
			withinTicks = math.huge
		end
		local strikes = if world.chaos then world.chaos.strikes else {}
		for _, strike in strikes do
			if strike.at - world.tick > withinTicks then
				continue
			end
			if S.hypot(pos.x - strike.pos.x, pos.y - strike.pos.y) <= strike.radius + margin then
				return strike
			end
		end
		return nil
	end
end
