-- Port of packages/sim/src/et.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local et = S.KITS["et-abductor"]
	local zap = H.asProjectile(et.attack).projectile
	local beam = H.asProjectile(et.super).projectile

	local function append(list, more)
		for _, e in more do
			table.insert(list, e)
		end
	end

	describe("et abductor chain zap", function()
		it("jumps from the first target to nearby enemies, weaker each jump", function()
			local world = S.createWorld()
			local shooter = S.spawnHero(world, "et-abductor", "blue", { x = 0, y = 0 })
			local first = S.spawnHero(world, "broccoli-tank", "red", { x = 5, y = 0 })
			local second = S.spawnHero(world, "broccoli-tank", "red", { x = 5, y = 3 })
			local third = S.spawnHero(world, "broccoli-tank", "red", { x = 8, y = 3 })
			local tooFar = S.spawnHero(world, "broccoli-tank", "red", { x = 8, y = 12 })
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			run(world, TICK_RATE)
			local f = zap.chain.damageFactor
			expect(first.maxHp - first.hp).toBe(zap.damage)
			expect(second.maxHp - second.hp).toBe(S.round(zap.damage * f))
			expect(third.maxHp - third.hp).toBe(S.round(S.round(zap.damage * f) * f))
			expect(tooFar.hp).toBe(tooFar.maxHp)
		end)

		it("never hits the same target twice in one chain", function()
			local world = S.createWorld()
			local shooter = S.spawnHero(world, "et-abductor", "blue", { x = 0, y = 0 })
			local a = S.spawnHero(world, "broccoli-tank", "red", { x = 5, y = 0 })
			local b = S.spawnHero(world, "broccoli-tank", "red", { x = 5, y = 2.5 })
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			local events = run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			append(events, run(world, TICK_RATE))
			local function hitCount(id)
				return #S.filter(events, function(e)
					return e.type == "hit" and e.targetId == id
				end)
			end
			expect(hitCount(a.id)).toBe(1)
			expect(hitCount(b.id)).toBe(1)
		end)
	end)

	describe("et abductor tractor beam", function()
		-- Finds a seed whose RNG roll does not trigger the ally-hit chance.
		local function seedWhere(allyHit)
			for seed = 1, 499 do
				local world = S.createWorld({ seed = seed })
				local shooter = S.spawnHero(world, "et-abductor", "blue", { x = 0, y = 0 })
				shooter.superCharge = 1
				S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, super = true })
				run(world, 1)
				local p = world.projectiles[1]
				if p and p.hitsAllies == allyHit then
					return seed
				end
			end
			error("no seed found")
		end

		it("pulls the first enemy hit all the way to the ET", function()
			local world = S.createWorld({ seed = seedWhere(false) })
			local shooter = S.spawnHero(world, "et-abductor", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = 7, y = 0 })
			shooter.superCharge = 1
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, super = true })
			local events = run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			append(events, run(world, TICK_RATE * 2))
			expect(S.some(events, function(e)
				return e.type == "pulled" and e.targetId == enemy.id
			end)).toBe(true)
			expect(enemy.maxHp - enemy.hp).toBe(beam.damage)
			expect(enemy.pos.x).toBeLessThan(shooter.pos.x + shooter.radius + enemy.radius + 0.5)
		end)

		it("sometimes grabs a teammate instead (no damage)", function()
			local world = S.createWorld({ seed = seedWhere(true) })
			local shooter = S.spawnHero(world, "et-abductor", "blue", { x = 0, y = 0 })
			local ally = S.spawnHero(world, "broccoli-tank", "blue", { x = 4, y = 0 })
			S.spawnHero(world, "carrot-sniper", "red", { x = 7, y = 0 })
			shooter.superCharge = 1
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, super = true })
			local events = run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			append(events, run(world, TICK_RATE * 2))
			expect(S.some(events, function(e)
				return e.type == "pulled" and e.targetId == ally.id
			end)).toBe(true)
			expect(ally.hp).toBe(ally.maxHp)
			expect(ally.pos.x).toBeLessThan(3)
		end)

		it("a pulled hero cannot move on its own", function()
			local world = S.createWorld({ seed = seedWhere(false) })
			local shooter = S.spawnHero(world, "et-abductor", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = 7, y = 0 })
			shooter.superCharge = 1
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, super = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			-- Wait for the beam to connect, then try to run away.
			local i = 0
			while i < TICK_RATE and not enemy.pull do
				run(world, 1)
				i += 1
			end
			expect(enemy.pull)["not"].toBeNull()
			local x = enemy.pos.x
			S.setHeroInput(world, enemy.id, { move = { x = 1, y = 0 } })
			run(world, 3)
			expect(enemy.pos.x).toBeLessThan(x)
		end)
	end)
end
