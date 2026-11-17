-- Port of packages/sim/src/corn.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local corn = S.KITS["corn-popper"]
	local popcorn = H.asProjectile(corn.attack)
	local ball = H.asDash(corn.super)
	local heat = corn.heat

	local function fires(events)
		return S.filter(events, function(e)
			return e.type == "fire"
		end)
	end

	describe("corn popper popcorn burst", function()
		it("fires a cone of kernels with random spread", function()
			local world = S.createWorld({ seed = 5 })
			local c = S.spawnHero(world, "corn-popper", "blue", { x = 0, y = 0 })
			S.setHeroInput(world, c.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			local kernels = S.filter(world.projectiles, function(p)
				return p.kind == "popcorn"
			end)
			expect(kernels).toHaveLength(popcorn.count)
			local angles = S.map(kernels, function(p)
				return math.atan2(p.vel.y, p.vel.x)
			end)
			table.sort(angles)
			-- Evenly spaced fan plus jitter: spacing is not perfectly uniform.
			local gaps = {}
			for i = 2, #angles do
				table.insert(gaps, angles[i] - angles[i - 1])
			end
			expect(math.max(table.unpack(gaps)) - math.min(table.unpack(gaps))).toBeGreaterThan(0.001)
		end)

		it("a point-blank burst lands most kernels", function()
			local world = S.createWorld({ seed = 5 })
			local c = S.spawnHero(world, "corn-popper", "blue", { x = 0, y = 0 })
			local target = S.spawnHero(world, "broccoli-tank", "red", { x = 2, y = 0 })
			S.setHeroInput(world, c.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, c.id, {})
			run(world, TICK_RATE)
			expect(target.maxHp - target.hp).toBeGreaterThanOrEqual(popcorn.projectile.damage * 3)
		end)
	end)

	describe("corn popper overheating", function()
		it("heats up with each burst and cools down when idle", function()
			local world = S.createWorld()
			local c = S.spawnHero(world, "corn-popper", "blue", { x = 0, y = 0 })
			S.setHeroInput(world, c.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, c.id, {})
			expect(c.heat).toBeCloseTo(heat.perShot, 5)
			run(world, TICK_RATE * 3)
			expect(c.heat).toBe(0)
		end)

		it("blows up when it overheats: hurts nearby enemies, itself, and jams", function()
			local world = S.createWorld()
			local c = S.spawnHero(world, "corn-popper", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 0, y = 1.8 })
			c.heat = 1 - heat.perShot / 2
			S.setHeroInput(world, c.id, { aim = { x = -1, y = 0 }, attack = true })
			local events = run(world, 1)
			expect(S.some(events, function(e)
				return e.type == "overheat"
			end)).toBe(true)
			expect(c.hp).toBe(c.maxHp - heat.selfDamage)
			expect(enemy.maxHp - enemy.hp).toBe(heat.explosion.damage)
			expect(c.jamTicks).toBeGreaterThan(0)

			-- Jammed: holding attack does nothing until the jam clears.
			local jammedFires = fires(run(world, S.round(heat.jamSeconds * TICK_RATE) - 2))
			expect(jammedFires).toHaveLength(0)
			local afterJam = fires(run(world, TICK_RATE))
			expect(#afterJam).toBeGreaterThan(0)
		end)
	end)

	describe("corn popper super (pressure cooker ball)", function()
		it("rolls through enemies, hitting each once, and bounces off walls", function()
			local world = S.createWorld()
			local c = S.spawnHero(world, "corn-popper", "blue", { x = 8, y = 0 })
			local a = S.spawnHero(world, "carrot-sniper", "red", { x = 11, y = 0.2 })
			c.superCharge = 1
			S.setHeroInput(world, c.id, { aim = { x = 1, y = 0 }, super = true })
			run(world, 1)
			S.setHeroInput(world, c.id, {})
			run(world, 6)
			expect(a.maxHp - a.hp).toBe(ball.contactDamage)
			run(world, 20)
			-- After hitting the right wall (x = 15) it rolls back to the left.
			expect(c.dash)["not"].toBeNull()
			expect(c.dash.dir.x).toBeLessThan(0)
		end)

		it("ignores input while rolling and stops after its distance", function()
			local world = S.createWorld()
			local c = S.spawnHero(world, "corn-popper", "blue", { x = 0, y = 10 })
			c.superCharge = 1
			S.setHeroInput(world, c.id, { aim = { x = 0, y = -1 }, super = true })
			run(world, 1)
			S.setHeroInput(world, c.id, { move = { x = 1, y = 0 } })
			run(world, 10)
			expect(math.abs(c.pos.x)).toBeLessThan(0.01)
			run(world, math.ceil((ball.distance / ball.speed) * TICK_RATE))
			expect(c.dash).toBeNull()
		end)
	end)
end
