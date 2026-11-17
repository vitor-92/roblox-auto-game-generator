-- Port of packages/sim/src/baler.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local kit = S.KITS["baler-bot"]
	local bale = H.asProjectile(kit.attack).projectile
	local roll = H.asProjectile(kit.super).projectile

	local function hits(events)
		return S.filter(events, function(e)
			return e.type == "hit"
		end)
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

	describe("Robô Enfardadeira", function()
		it("the hay bale is big and slow, hits the first enemy only and shoves it away", function()
			expect(bale.radius).toBeGreaterThan(0.4)
			expect(bale.speed).toBeLessThan(20)
			local world = S.createWorld()
			local baler = S.spawnHero(world, "baler-bot", "blue", { x = 0, y = 0 })
			local first = S.spawnHero(world, "carrot-sniper", "red", { x = 4, y = 0 })
			local second = S.spawnHero(world, "carrot-sniper", "red", { x = 6, y = 0 })
			local events = fire(world, baler, { aim = { x = 1, y = 0 }, attack = true }, TICK_RATE)
			expect(S.map(hits(events), function(h)
				return h.targetId
			end)).toEqual({ first.id })
			expect(first.hp).toBe(first.maxHp - bale.damage)
			expect(first.pos.x).toBeGreaterThan(4.5)
			expect(second.hp).toBe(second.maxHp)
		end)

		it("the giant roll runs over every enemy in the way and falls apart at the wall", function()
			local world = S.createWorld()
			local baler = S.spawnHero(world, "baler-bot", "blue", { x = 0, y = 0 })
			local enemies = S.map({ 3, 6, 9 }, function(x)
				return S.spawnHero(world, "broccoli-tank", "red", { x = x, y = 0.5 })
			end)
			baler.superCharge = 1
			local events =
				fire(world, baler, { aim = { x = 1, y = 0 }, super = true }, TICK_RATE * 2)
			for _, enemy in enemies do
				expect(enemy.hp).toBe(enemy.maxHp - roll.damage)
			end
			expect(hits(events)).toHaveLength(3)
			-- The arena is 30 wide: the roll ends at the wall at x = 15, short of its 12 u range.
			local wall = S.createWorld()
			local lone = S.spawnHero(wall, "baler-bot", "blue", { x = 8, y = 0 })
			lone.superCharge = 1
			local ends = S.filter(
				fire(wall, lone, { aim = { x = 1, y = 0 }, super = true }, TICK_RATE * 2),
				function(e)
					return e.type == "projectile-end"
				end
			)
			expect(ends).toHaveLength(1)
			expect(wall.projectiles).toHaveLength(0)
			if ends[1] then
				expect(ends[1].pos.x).toBeGreaterThan(13)
			end
		end)

		it(
			"the roll does not pick sides: it bowls teammates over too, without hurting them",
			function()
				local world = S.createWorld()
				local baler = S.spawnHero(world, "baler-bot", "blue", { x = 0, y = 0 })
				local friend = S.spawnHero(world, "carrot-sniper", "blue", { x = 4, y = 0 })
				baler.superCharge = 1
				local events =
					fire(world, baler, { aim = { x = 1, y = 0 }, super = true }, TICK_RATE)
				expect(friend.hp).toBe(friend.maxHp)
				expect(hits(events)).toHaveLength(0)
				expect(friend.pos.x).toBeGreaterThan(5)
				-- The baler itself is never run over by its own roll.
				expect(baler.hp).toBe(baler.maxHp)
			end
		)

		it("is deterministic", function()
			local function simulate()
				local world = S.createWorld({ seed = 5 })
				local baler = S.spawnHero(
					world,
					"baler-bot",
					"blue",
					{ x = 0, y = 6 },
					{ bot = true }
				)
				S.spawnHero(world, "corn-popper", "red", { x = 0, y = -6 }, { bot = true })
				baler.superCharge = 1
				run(world, TICK_RATE * 10)
				return H.stringify(world)
			end
			expect(simulate()).toBe(simulate())
		end)
	end)
end
