-- Port of packages/sim/src/sprinkler.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local kit = S.KITS["sprinkler-bot"]
	local jet = H.asProjectile(kit.attack)
	local rain = H.asProjectile(kit.super).projectile
	local zone = rain.zone

	local function ofType(events, kind)
		return S.filter(events, function(e)
			return e.type == kind
		end)
	end
	local function hits(events)
		return ofType(events, "hit")
	end
	local function heals(events)
		return ofType(events, "heal")
	end

	local function fire(world, hero, input, ticks)
		S.setHeroInput(world, hero.id, input)
		local events = run(world, 1)
		S.setHeroInput(world, hero.id, {})
		for _, e in run(world, ticks) do
			table.insert(events, e)
		end
		return events
	end

	describe("Robô Irrigador", function()
		it("the jets soak enemies: a little damage, and slower for a moment", function()
			local world = S.createWorld()
			local sprinkler = S.spawnHero(world, "sprinkler-bot", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 3, y = 0 })
			fire(world, sprinkler, { aim = { x = 1, y = 0 }, attack = true }, 8)
			-- At 3 u the three jets of the fan all hit a big target.
			expect(enemy.hp).toBe(enemy.maxHp - jet.projectile.damage * jet.count)
			expect(enemy.status and enemy.status.kind).toBe("soaked")
			expect(enemy.status and enemy.status.speedFactor).toBe(0.75)
			-- Wet, not shrunk: same size.
			expect(enemy.radius).toBe(S.CHARACTERS["broccoli-tank"].radius)
			run(world, S.round(1.5 * TICK_RATE))
			expect(enemy.status).toBeNull()
		end)

		it(
			"the jets go through allies and heal them on the way, which charges the super",
			function()
				local world = S.createWorld()
				local sprinkler = S.spawnHero(world, "sprinkler-bot", "blue", { x = 0, y = 0 })
				local friend = S.spawnHero(world, "carrot-sniper", "blue", { x = 2, y = 0 })
				local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = 4.5, y = 0 })
				friend.hp = friend.maxHp - 1000
				local events = fire(world, sprinkler, { aim = { x = 1, y = 0 }, attack = true }, 10)
				local healed = S.filter(heals(events), function(h)
					return h.targetId == friend.id
				end)
				expect(#healed).toBeGreaterThanOrEqual(1)
				expect(friend.hp).toBe(friend.maxHp - 1000 + #healed * jet.projectile.allyHeal)
				-- The jet that went through the friend still reached the enemy behind.
				expect(S.some(hits(events), function(h)
					return h.targetId == enemy.id
				end)).toBe(true)
				expect(sprinkler.superCharge).toBeGreaterThan(0)
			end
		)

		it("never heals the sprinkler itself with the jet", function()
			local world = S.createWorld()
			local sprinkler = S.spawnHero(world, "sprinkler-bot", "blue", { x = 0, y = 0 })
			sprinkler.hp = 1000
			local events = fire(world, sprinkler, { aim = { x = 1, y = 0 }, attack = true }, 10)
			expect(heals(events)).toHaveLength(0)
		end)

		it("a quick soak does not wash away a longer shrink", function()
			local world = S.createWorld()
			local target = S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = 0 })
			local shrink = H.asProjectile(S.KITS["et-scientist"].super).projectile.status
			S.applyStatus(target, shrink)
			S.applyStatus(target, jet.projectile.status)
			expect(target.status and target.status.kind).toBe("shrink")
			-- Once the shrink is about to end, a soak takes over.
			target.status.ticksLeft = 5
			S.applyStatus(target, jet.projectile.status)
			expect(target.status and target.status.kind).toBe("soaked")
		end)

		it(
			"Chuva Boa heals its side inside the rain and turns the ground to mud for everyone",
			function()
				local world = S.createWorld()
				local sprinkler = S.spawnHero(world, "sprinkler-bot", "blue", { x = 0, y = 0 })
				local friend = S.spawnHero(world, "broccoli-tank", "blue", { x = 5, y = 1 })
				local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 5, y = -1 })
				friend.hp = friend.maxHp - 2000
				sprinkler.superCharge = 1
				fire(world, sprinkler, { aim = { x = 5, y = 0 }, super = true }, TICK_RATE)
				local rainZone = S.find(world.zones, function(z)
					return z.kind == "sprinkler-rain"
				end)
				expect(rainZone).toBeDefined()
				expect(rainZone.pos.x).toBeCloseTo(5, 1)
				-- Heals (in pulses), never above the maximum, and does not hurt enemies.
				local before = friend.hp
				run(world, TICK_RATE)
				expect(friend.hp).toBeGreaterThan(before + zone.healPerSecond * 0.9)
				expect(enemy.hp).toBe(enemy.maxHp)
				-- "Broken on purpose": the mud slows the friend as much as the enemy.
				expect(S.speedMultiplier(world, enemy)).toBeCloseTo(1 - zone.slow)
				expect(S.speedMultiplier(world, friend)).toBeCloseTo(1 - zone.slow)
				-- Healing from the rain does not charge the super.
				expect(sprinkler.superCharge).toBe(0)
				run(world, zone.durationSeconds * TICK_RATE)
				expect(world.zones).toHaveLength(0)
				expect(friend.hp).toBeLessThanOrEqual(friend.maxHp)
			end
		)

		it("other zones still slow only enemies", function()
			local world = S.createWorld()
			local tank = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 0 })
			local friend = S.spawnHero(world, "carrot-sniper", "blue", { x = 3, y = 0 })
			tank.superCharge = 1
			fire(world, tank, { aim = { x = 3, y = 0 }, super = true }, TICK_RATE)
			expect(world.zones[1] and world.zones[1].kind).toBe("broccoli-forest")
			expect(S.speedMultiplier(world, friend)).toBe(1)
		end)

		it("is deterministic", function()
			local function simulate()
				local world = S.createWorld({ seed = 9 })
				local sprinkler = S.spawnHero(
					world,
					"sprinkler-bot",
					"blue",
					{ x = 0, y = 6 },
					{ bot = true }
				)
				S.spawnHero(world, "blender-bot", "blue", { x = 2, y = 5 }, { bot = true })
				S.spawnHero(world, "corn-popper", "red", { x = 0, y = -6 }, { bot = true })
				sprinkler.superCharge = 1
				run(world, TICK_RATE * 10)
				return H.stringify(world)
			end
			expect(simulate()).toBe(simulate())
		end)
	end)
end
