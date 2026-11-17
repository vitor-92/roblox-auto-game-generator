-- Port of packages/sim/src/harvester.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local kit = S.KITS["harvester-bot"]
	local reel = H.asMelee(kit.attack)
	local sweep = H.asDash(kit.super)

	local function hits(events)
		return S.filter(events, function(e)
			return e.type == "hit"
		end)
	end
	local function distance(a, b)
		return S.hypot(a.pos.x - b.pos.x, a.pos.y - b.pos.y)
	end

	local function act(world, hero, input, ticks)
		S.setHeroInput(world, hero.id, input)
		local events = run(world, 1)
		S.setHeroInput(world, hero.id, {})
		for _, e in run(world, ticks) do
			table.insert(events, e)
		end
		return events
	end

	describe("Robô Colheitadeira", function()
		it("is the biggest and heaviest machine", function()
			local stats = S.CHARACTERS["harvester-bot"]
			expect(stats.radius).toBeGreaterThan(S.CHARACTERS["vacuum-bot"].radius)
			expect(stats.knockbackTaken).toBeLessThan(S.CHARACTERS["vacuum-bot"].knockbackTaken)
		end)

		it("the reel sweeps a wide arc in front and drags who it hits closer", function()
			local world = S.createWorld()
			local harvester = S.spawnHero(world, "harvester-bot", "blue", { x = 0, y = 0 })
			-- Two enemies 50° to each side: inside the ~120° arc. One behind: not.
			local left = S.spawnHero(
				world,
				"carrot-sniper",
				"red",
				{ x = 2.3 * math.cos(0.87), y = 2.3 * math.sin(0.87) }
			)
			local right = S.spawnHero(
				world,
				"carrot-sniper",
				"red",
				{ x = 2.3 * math.cos(-0.87), y = 2.3 * math.sin(-0.87) }
			)
			local behind = S.spawnHero(world, "carrot-sniper", "red", { x = -2.3, y = 0 })
			local before = distance(harvester, left)
			local events = act(world, harvester, { aim = { x = 1, y = 0 }, attack = true }, 8)
			local ids = S.map(hits(events), function(h)
				return h.targetId
			end)
			table.sort(ids)
			local expected = { left.id, right.id }
			table.sort(expected)
			expect(ids).toEqual(expected)
			expect(left.hp).toBe(left.maxHp - reel.damage)
			expect(distance(harvester, left)).toBeLessThan(before - 0.2)
			expect(behind.hp).toBe(behind.maxHp)
		end)

		it(
			"Colheita Total carries the enemies it meets and spits them out in a blast of straw",
			function()
				local world = S.createWorld()
				local harvester = S.spawnHero(world, "harvester-bot", "blue", { x = 0, y = 0 })
				local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = 2.5, y = 0 })
				local start = enemy.pos.x
				harvester.superCharge = 1
				local events = act(
					world,
					harvester,
					{ aim = { x = sweep.distance, y = 0 }, super = true },
					TICK_RATE * 2
				)
				-- Contact damage plus the straw blast.
				expect(enemy.maxHp - enemy.hp).toBe(sweep.contactDamage + sweep.endExplosion.damage)
				expect(S.filter(hits(events), function(h)
					return h.targetId == enemy.id
				end)).toHaveLength(2)
				-- Carried along most of the way, then thrown further by the blast.
				expect(enemy.pos.x).toBeGreaterThan(start + 4.5)
				expect(enemy.pos.x).toBeGreaterThan(harvester.pos.x + 1)
			end
		)

		it("the carried enemy stays right in front of the harvester during the dash", function()
			local world = S.createWorld()
			local harvester = S.spawnHero(world, "harvester-bot", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = 2.5, y = 0 })
			harvester.superCharge = 1
			S.setHeroInput(
				world,
				harvester.id,
				{ aim = { x = sweep.distance, y = 0 }, super = true }
			)
			run(world, 1)
			S.setHeroInput(world, harvester.id, {})
			-- Halfway through the dash the enemy is still right in front of the harvester.
			run(world, S.round(TICK_RATE * 0.35))
			expect(harvester.dash)["not"].toBeNull()
			expect(enemy.pos.x - harvester.pos.x).toBeGreaterThan(0)
			expect(distance(harvester, enemy)).toBeLessThan(
				harvester.radius + enemy.radius + sweep.contactRadius + 0.6
			)
		end)

		it("the straw shoves teammates too, without hurting them", function()
			local world = S.createWorld()
			local harvester = S.spawnHero(world, "harvester-bot", "blue", { x = 0, y = 0 })
			local friend = S.spawnHero(world, "carrot-sniper", "blue", { x = 4, y = 1.4 })
			harvester.superCharge = 1
			local events =
				act(world, harvester, { aim = { x = 3, y = 0 }, super = true }, TICK_RATE)
			expect(friend.hp).toBe(friend.maxHp)
			expect(hits(events)).toHaveLength(0)
			expect(friend.pos.y).toBeGreaterThan(1.8)
		end)

		it("is deterministic", function()
			local function simulate()
				local world = S.createWorld({ seed = 2 })
				local harvester = S.spawnHero(
					world,
					"harvester-bot",
					"blue",
					{ x = 0, y = 4 },
					{ bot = true }
				)
				S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = -4 }, { bot = true })
				S.spawnHero(world, "tomato-kamikaze", "red", { x = 1, y = -4 }, { bot = true })
				harvester.superCharge = 1
				run(world, TICK_RATE * 10)
				return H.stringify(world)
			end
			expect(simulate()).toBe(simulate())
		end)
	end)
end
