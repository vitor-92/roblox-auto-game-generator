-- Port of packages/sim/src/world.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	local function runTicks(world, ticks)
		local i = 0
		while i < ticks do
			S.step(world)
			i += 1
		end
	end

	describe("hero movement", function()
		it("moves at character speed for one second of ticks", function()
			local world = S.createWorld()
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			S.setHeroInput(world, hero.id, { move = { x = 1, y = 0 } })
			runTicks(world, S.TICK_RATE)
			expect(hero.pos.x).toBeCloseTo(S.CHARACTERS["carrot-sniper"].speed, 5)
			expect(hero.pos.y).toBe(0)
			expect(world.tick).toBe(S.TICK_RATE)
		end)

		it("clamps diagonal input so diagonal movement is not faster", function()
			local world = S.createWorld()
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			S.setHeroInput(world, hero.id, { move = { x = 1, y = 1 } })
			runTicks(world, S.TICK_RATE)
			expect(S.hypot(hero.pos.x, hero.pos.y)).toBeCloseTo(S.CHARACTERS["carrot-sniper"].speed, 5)
		end)

		it("updates facing toward movement direction", function()
			local world = S.createWorld()
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			S.setHeroInput(world, hero.id, { move = { x = 0, y = 1 } })
			S.step(world)
			expect(hero.facing).toBeCloseTo(math.pi / 2, 5)
		end)

		it("keeps heroes inside the arena", function()
			local world = S.createWorld({ arena = { width = 10, height = 10 } })
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			S.setHeroInput(world, hero.id, { move = { x = 1, y = -1 } })
			runTicks(world, S.TICK_RATE * 10)
			expect(hero.pos.x).toBeCloseTo(5 - hero.radius, 5)
			expect(hero.pos.y).toBeCloseTo(-5 + hero.radius, 5)
		end)
	end)

	describe("hero collision", function()
		it("separates overlapping heroes", function()
			local world = S.createWorld()
			local a = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			local b = S.spawnHero(world, "broccoli-tank", "red", { x = 0.1, y = 0 })
			S.step(world)
			local dist = S.hypot(b.pos.x - a.pos.x, b.pos.y - a.pos.y)
			expect(dist).toBeCloseTo(a.radius + b.radius, 5)
		end)

		it("separates exactly stacked heroes", function()
			local world = S.createWorld()
			local a = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			local b = S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = 0 })
			S.step(world)
			expect(b.pos.x - a.pos.x).toBeCloseTo(a.radius + b.radius, 5)
		end)
	end)

	describe("determinism", function()
		it("produces identical worlds for identical inputs", function()
			local function simulate()
				local world = S.createWorld({ seed = 42 })
				local a = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 10 })
				local b = S.spawnHero(world, "blender-bot", "red", { x = 0, y = -10 })
				for tick = 0, 299 do
					S.setHeroInput(world, a.id, { move = { x = math.sin(tick * 0.1), y = -1 } })
					S.setHeroInput(world, b.id, { move = { x = math.cos(tick * 0.07), y = 1 } })
					S.step(world)
				end
				-- JSON.stringify(world) in TS: a deep copy compared with toEqual here.
				return S.deepCopy(world)
			end
			expect(simulate()).toEqual(simulate())
		end)

		it("rng is deterministic and in [0, 1)", function()
			local state = 123
			local values = {}
			for _ = 1, 100 do
				local r = S.nextRandom(state)
				state = r.state
				table.insert(values, r.value)
			end
			expect(S.every(values, function(v)
				return v >= 0 and v < 1
			end)).toBe(true)
			local state2 = 123
			expect(S.nextRandom(state2).value).toBe(values[1])
			state2 = S.nextRandom(state2).state
			expect(S.nextRandom(state2).value).toBe(values[2])
		end)
	end)
end
