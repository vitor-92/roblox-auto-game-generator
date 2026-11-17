-- Port of packages/sim/src/levels.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	-- Damage of the first hit a level-`level` carrot lands on a broccoli dummy, and the super it charged.
	local function firstHit(level)
		local world = S.createWorld()
		local shooter = S.spawnHero(world, "carrot-sniper", "blue", { x = -10, y = 0 }, { level = level })
		S.spawnHero(world, "broccoli-tank", "red", { x = -4, y = 0 })
		S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
		for _ = 1, S.TICK_RATE do
			S.step(world)
			local hit = S.find(world.events, function(e)
				return e.type == "hit"
			end)
			if hit and hit.type == "hit" then
				return { amount = hit.amount, superCharge = shooter.superCharge }
			end
			S.setHeroInput(world, shooter.id, {})
		end
		error("no hit")
	end

	describe("character levels", function()
		it("a hero spawns with +1% life per level above 1", function()
			local world = S.createWorld()
			local base = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 0 })
			local strong = S.spawnHero(world, "broccoli-tank", "blue", { x = 3, y = 0 }, { level = 21 })
			expect(base.level).toBe(1)
			expect(base.maxHp).toBe(S.CHARACTERS["broccoli-tank"].maxHp)
			expect(strong.maxHp).toBe(S.round(S.CHARACTERS["broccoli-tank"].maxHp * 1.2))
			expect(strong.hp).toBe(strong.maxHp)
		end)

		it("the mode life multiplier and the level stack", function()
			local salad = S.createWorld({ mode = "salad" })
			local hero = S.spawnHero(salad, "carrot-sniper", "blue", { x = 0, y = 0 }, { level = 11 })
			expect(hero.maxHp).toBe(S.round(S.CHARACTERS["carrot-sniper"].maxHp * 1.8 * 1.1))
			local harvest = S.createWorld({ mode = "harvest" })
			local unit = S.spawnHero(harvest, "sprout", "blue", { x = 2, y = 0 }, { level = 30 })
			expect(unit.level).toBe(1) -- Colheita units have no level
			expect(unit.maxHp).toBe(S.CHARACTERS.sprout.maxHp)
		end)

		it("+1% damage per level, but the super charges the same as at level 1", function()
			local base = firstHit(1)
			local strong = firstHit(30)
			expect(strong.amount).toBeCloseTo(base.amount * 1.29)
			expect(strong.superCharge).toBeCloseTo(base.superCharge)
		end)

		it("changing level mid-match keeps the share of life", function()
			local world = S.createWorld()
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			hero.hp = hero.maxHp / 2
			S.setHeroLevel(world, hero, 11)
			expect(hero.level).toBe(11)
			expect(hero.maxHp).toBe(S.round(S.CHARACTERS["carrot-sniper"].maxHp * 1.1))
			expect(hero.hp).toBe(S.round(hero.maxHp / 2))
		end)

		it("damage per second of the basic attack, for the character screen", function()
			local corn = S.KITS["corn-popper"]
			expect(S.sustainedDps(corn)).toBe(
				S.round(S.abilityDamage(corn.attack).total / math.max(corn.reloadSeconds, corn.fireIntervalSeconds))
			)
			expect(S.sustainedDps(corn)).toBeGreaterThan(S.sustainedDps(S.KITS["carrot-sniper"]))
		end)
	end)
end
