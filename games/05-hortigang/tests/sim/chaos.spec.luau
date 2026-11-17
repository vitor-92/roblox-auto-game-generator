-- Port of packages/sim/src/chaos.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	local TICK_RATE = S.TICK_RATE

	local function still()
		return { move = { x = 0, y = 0 }, aim = { x = 0, y = 0 }, attack = false, super = false }
	end

	local BLUE = { "carrot-sniper", "broccoli-tank", "corn-popper" }
	local RED = { "et-abductor", "blender-bot", "tomato-kamikaze" }

	local function matchWorld(mode, seed)
		mode = mode or "food-fight"
		seed = seed or 5
		local world = S.createWorld({ seed = seed, layout = S.layoutFor(mode), mode = mode })
		local layout = S.layoutFor(mode)
		for i, p in layout.spawns.blue do
			S.spawnHero(world, BLUE[i], "blue", p)
		end
		for i, p in layout.spawns.red do
			S.spawnHero(world, RED[i], "red", p)
		end
		return world
	end

	-- Steps until the next chaos warning (players stand still, so nothing else happens).
	local function untilWarning(world, limitSeconds)
		limitSeconds = limitSeconds or 200
		for _ = 1, limitSeconds * TICK_RATE do
			for _, h in world.heroes do
				S.setHeroInput(world, h.id, still())
			end
			S.step(world)
			local warning = S.find(world.events, function(e)
				return e.type == "chaos-warning"
			end)
			if warning then
				return warning
			end
		end
		return nil
	end

	describe("chaos events", function()
		it("the first event is announced 60–90 s in, with marks inside the arena 3 s before impact", function()
			for _, seed in { 1, 2, 3, 4, 5, 6 } do
				local world = matchWorld("food-fight", seed)
				local warning = untilWarning(world)
				local seconds = world.tick / TICK_RATE
				expect(seconds).toBeGreaterThanOrEqual(S.CHAOS_MIN_SECONDS)
				expect(seconds).toBeLessThanOrEqual(S.CHAOS_MAX_SECONDS + 0.1)
				expect(warning.strikes[1].at - world.tick).toBeCloseTo(S.CHAOS_WARNING_SECONDS * TICK_RATE, -1)
				for _, s in warning.strikes do
					expect(math.abs(s.pos.x)).toBeLessThan(world.arena.width / 2)
					expect(math.abs(s.pos.y)).toBeLessThan(world.arena.height / 2)
				end
				expect(if warning.kind == "pumpkin-rain" then #warning.strikes else 1).toBe(#warning.strikes)
			end
		end)

		it("both kinds show up, and the same seed gives the same events", function()
			local kinds = {}
			for seed = 1, 12 do
				kinds[untilWarning(matchWorld("food-fight", seed)).kind] = true
			end
			expect(kinds).toEqual({ ["pumpkin-rain"] = true, ["farmer-stomp"] = true })
			local a = untilWarning(matchWorld("hill", 7))
			local b = untilWarning(matchWorld("hill", 7))
			expect(a).toEqual(b)
		end)

		it("pumpkins rain one after another; the boot is one big stomp near a hero", function()
			for seed = 1, 12 do
				local world = matchWorld("food-fight", seed)
				local warning = untilWarning(world)
				if warning.kind == "pumpkin-rain" then
					expect(warning.strikes).toHaveLength(S.PUMPKIN_COUNT)
					expect(S.every(warning.strikes, function(s)
						return s.radius == S.PUMPKIN.radius
					end)).toBe(true)
					local times = S.map(warning.strikes, function(s)
						return s.at
					end)
					local sorted = S.stableSort(table.clone(times), function(x, y)
						return x < y
					end)
					expect(sorted).toEqual(times)
					expect(times[#times]).toBeGreaterThan(times[1])
				else
					expect(warning.strikes).toHaveLength(1)
					local stomp = warning.strikes[1]
					expect(stomp.radius).toBe(S.STOMP.radius)
					local nearest = math.huge
					for _, h in world.heroes do
						nearest = math.min(nearest, S.hypot(h.pos.x - stomp.pos.x, h.pos.y - stomp.pos.y))
					end
					expect(nearest).toBeLessThan(3)
				end
			end
		end)

		it("a strike hurts and knocks back everyone under it, of any team, and nobody outside", function()
			local world = matchWorld("food-fight", 3)
			local warning = untilWarning(world)
			local strike = warning.strikes[1]
			-- One blue and one red hero right under the first strike, everyone else far away.
			local blue = S.find(world.heroes, function(h)
				return h.team == "blue"
			end)
			local red = S.find(world.heroes, function(h)
				return h.team == "red"
			end)
			blue.pos = { x = strike.pos.x + 0.5, y = strike.pos.y }
			red.pos = { x = strike.pos.x - 0.5, y = strike.pos.y }
			local others = S.filter(world.heroes, function(h)
				return h ~= blue and h ~= red
			end)
			for _, h in others do
				h.pos = { x = if strike.pos.x > 0 then -world.arena.width / 2 + 1 else world.arena.width / 2 - 1, y = 0 }
			end
			local hp = {}
			for _, h in world.heroes do
				hp[h.id] = h.hp
			end
			while world.tick < strike.at + 1 do
				for _, h in world.heroes do
					S.setHeroInput(world, h.id, still())
				end
				S.step(world)
			end
			expect(blue.hp).toBeLessThan(hp[blue.id])
			expect(red.hp).toBeLessThan(hp[red.id])
			for _, h in others do
				if S.hypot(h.pos.x - strike.pos.x, h.pos.y - strike.pos.y) > 6 then
					expect(h.hp).toBe(hp[h.id])
				end
			end
		end)

		it("after an event, the next one comes 60–90 s later", function()
			local world = matchWorld("food-fight", 2)
			untilWarning(world)
			local first = world.tick
			untilWarning(world)
			local gap = (world.tick - first) / TICK_RATE
			expect(gap).toBeGreaterThanOrEqual(S.CHAOS_MIN_SECONDS)
			expect(gap).toBeLessThanOrEqual(S.CHAOS_MAX_SECONDS + 5)
		end)

		it("is on in every mode but Colheita, and never in free play", function()
			for _, mode in S.MODE_IDS do
				expect(S.chaosEnabled(mode)).toBe(mode ~= "harvest")
				expect(S.createWorld({ mode = mode, layout = S.layoutFor(mode) }).chaos == nil).toBe(mode == "harvest")
			end
			expect(S.createWorld({}).chaos).toBeNull()
		end)

		it("bots step out of the marks before they land", function()
			local dodged = 0
			local tried = 0
			for seed = 1, 6 do
				local world = matchWorld("food-fight", seed)
				for _, h in world.heroes do
					h.bot = true
				end
				-- Bring the event forward, then put a bot in the middle of the first mark.
				world.chaos.nextAt = 2 * TICK_RATE
				local i = 0
				while i < 10 * TICK_RATE and #world.chaos.strikes == 0 do
					S.step(world)
					i += 1
				end
				local strike = world.chaos.strikes[1]
				local bot = S.find(world.heroes, function(h)
					return h.alive
				end)
				bot.pos = { x = strike.pos.x + 0.3, y = strike.pos.y + 0.3 }
				while world.tick < strike.at - 1 do
					S.step(world)
				end
				tried += 1
				if S.hypot(bot.pos.x - strike.pos.x, bot.pos.y - strike.pos.y) > strike.radius + bot.radius then
					dodged += 1
				end
			end
			expect(dodged).toBe(tried)
		end)
	end)
end
