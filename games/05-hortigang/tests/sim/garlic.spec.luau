-- Port of packages/sim/src/garlic.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local kit = S.KITS["garlic-healer"]
	local clove = H.asProjectile(kit.attack).projectile

	local function heals(events)
		return S.filter(events, function(e)
			return e.type == "heal"
		end)
	end

	-- Garlic at the origin throws one clove at (x, 0) and waits for it to land.
	local function throwAt(world, garlicId, x)
		S.setHeroInput(world, garlicId, { aim = { x = x, y = 0 }, attack = true })
		local events = run(world, 1)
		S.setHeroInput(world, garlicId, {})
		for _, e in run(world, TICK_RATE) do
			table.insert(events, e)
		end
		return events
	end

	-- Stand-in for JSON.stringify of numbers (full precision).
	local function num(x)
		return string.format("%.17g", x)
	end

	describe("Alho Curandeiro", function()
		it("a clove hurts enemies and heals allies where it lands, but not the thrower", function()
			local world = S.createWorld()
			local garlic = S.spawnHero(world, "garlic-healer", "blue", { x = 0, y = 0 })
			local ally = S.spawnHero(world, "broccoli-tank", "blue", { x = 5, y = 0.6 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 5, y = -0.6 })
			ally.hp = 3000
			garlic.hp = 1000
			local events = throwAt(world, garlic.id, 5)
			expect(ally.hp).toBe(3000 + clove.explosion.heal)
			expect(enemy.hp).toBe(enemy.maxHp - clove.explosion.damage)
			-- toEqual([expect.objectContaining({...})])
			local h = heals(events)
			expect(h).toHaveLength(1)
			expect(h[1]).toMatchObject({ targetId = ally.id, sourceId = garlic.id, amount = clove.explosion.heal })

			-- At his own feet: no self-heal from the clove (regeneration aside, he only got hurt… by nobody).
			local hp = garlic.hp
			local again = throwAt(world, garlic.id, 0.1)
			expect(S.some(heals(again), function(e)
				return e.targetId == garlic.id
			end)).toBe(false)
			expect(garlic.hp).toBe(hp)
		end)

		it("never heals above the maximum, and healing fills the super like damage does", function()
			local world = S.createWorld()
			local garlic = S.spawnHero(world, "garlic-healer", "blue", { x = 0, y = 0 })
			local ally = S.spawnHero(world, "carrot-sniper", "blue", { x = 5, y = 0 })
			ally.hp = ally.maxHp - 100
			local events = throwAt(world, garlic.id, 5)
			expect(ally.hp).toBe(ally.maxHp)
			expect(heals(events)[1].amount).toBe(100)
			expect(garlic.superCharge).toBeCloseTo(100 / kit.superChargeDamage)
			-- A full-life ally gives nothing.
			local before = garlic.superCharge
			expect(heals(throwAt(world, garlic.id, 5))).toHaveLength(0)
			expect(garlic.superCharge).toBe(before)
		end)

		it("the super pushes enemies away and heals him and allies around", function()
			local world = S.createWorld()
			local garlic = S.spawnHero(world, "garlic-healer", "blue", { x = 0, y = 0 })
			local ally = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 2 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 1.6, y = 0 })
			local far = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 12 })
			garlic.hp = 1500
			ally.hp = 1000
			far.hp = 1000
			garlic.superCharge = 1
			S.setHeroInput(world, garlic.id, { super = true })
			run(world, 1)
			S.setHeroInput(world, garlic.id, {})
			local events = run(world, S.round(1.5 * TICK_RATE))
			expect(enemy.pos.x).toBeGreaterThan(2.8)
			expect(enemy.hp).toBeLessThan(enemy.maxHp)
			expect(garlic.hp).toBeGreaterThan(1500)
			expect(ally.hp).toBeGreaterThan(1000)
			local healed = {}
			for _, e in heals(events) do
				healed[e.targetId] = true
			end
			expect(healed[far.id] == true).toBe(false)
			-- His own aura does not refill his super.
			expect(garlic.superCharge).toBe(0)
		end)

		it("a bot healer throws at a badly hurt ally in reach", function()
			local world = S.createWorld()
			local garlic = S.spawnHero(world, "garlic-healer", "blue", { x = 0, y = 0 }, { bot = true })
			local ally = S.spawnHero(world, "broccoli-tank", "blue", { x = 4, y = 0 })
			S.spawnHero(world, "carrot-sniper", "red", { x = -20, y = 0 })
			ally.hp = ally.maxHp * 0.2
			local input = S.computeBotInput(world, garlic)
			expect(input.attack).toBe(true)
			expect(input.aim.x).toBeCloseTo(4)
			expect(input.aim.y).toBeCloseTo(0)
			-- Nobody hurt: no throw at friends.
			ally.hp = ally.maxHp
			local calm = S.computeBotInput(world, garlic)
			expect(calm.attack == true and calm.aim.x > 3).toBe(false)
		end)

		it("is deterministic", function()
			local function play()
				local world = S.createWorld({ seed = 11 })
				local a = S.spawnHero(world, "garlic-healer", "blue", { x = -4, y = 0 }, { bot = true })
				S.spawnHero(world, "broccoli-tank", "blue", { x = -5, y = 2 }, { bot = true })
				S.spawnHero(world, "corn-popper", "red", { x = 4, y = 0 }, { bot = true })
				run(world, 12 * TICK_RATE)
				local hps = S.map(world.heroes, function(h)
					return num(h.hp)
				end)
				return table.concat({ num(a.pos.x), num(a.pos.y), num(a.hp), table.concat(hps, ","), num(world.rngState) }, "|")
			end
			expect(play()).toBe(play())
		end)
	end)
end
