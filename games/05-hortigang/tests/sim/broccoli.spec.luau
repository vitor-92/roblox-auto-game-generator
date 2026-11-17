-- Port of packages/sim/src/broccoli.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local broccoli = S.KITS["broccoli-tank"]
	local floret = H.asProjectile(broccoli.attack).projectile
	local seed = H.asProjectile(broccoli.super).projectile

	-- Fires once with the given input and lets the shot resolve.
	local function throwOnce(world, heroId, input)
		S.setHeroInput(world, heroId, input)
		local events = run(world, 1)
		S.setHeroInput(world, heroId, {})
		for _, e in run(world, TICK_RATE * 2) do
			table.insert(events, e)
		end
		return events
	end

	describe("broccoli tank basic attack (lobbed floret)", function()
		it("flies over enemies in the way: no damage until it lands", function()
			local world = S.createWorld()
			local tank = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 0 })
			local inTheWay = S.spawnHero(world, "carrot-sniper", "red", { x = 2, y = 0 })
			S.setHeroInput(world, tank.id, { aim = { x = 3.5, y = 0 }, attack = true })
			local firstHitTick = -1
			local explosionTick = -1
			for _ = 1, TICK_RATE * 2 do
				S.step(world)
				S.setHeroInput(world, tank.id, {})
				for _, e in world.events do
					if e.type == "hit" and firstHitTick < 0 then
						firstHitTick = world.tick
					end
					if e.type == "explosion" and explosionTick < 0 then
						explosionTick = world.tick
					end
				end
			end
			expect(explosionTick).toBeGreaterThan(1)
			expect(firstHitTick).toBe(explosionTick)
			expect(inTheWay.hp).toBe(inTheWay.maxHp - floret.explosion.damage)
		end)

		it("damages every enemy inside the blast radius", function()
			local world = S.createWorld()
			local tank = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 0 })
			local atLanding = S.spawnHero(world, "carrot-sniper", "red", { x = 3, y = 0.3 })
			local besideLanding = S.spawnHero(world, "carrot-sniper", "red", { x = 3, y = -1.2 })
			local outside = S.spawnHero(world, "carrot-sniper", "red", { x = 3, y = 4 })
			throwOnce(world, tank.id, { aim = { x = 3, y = 0 }, attack = true })
			expect(atLanding.hp).toBe(atLanding.maxHp - floret.explosion.damage)
			expect(besideLanding.hp).toBe(besideLanding.maxHp - floret.explosion.damage)
			expect(outside.hp).toBe(outside.maxHp)
		end)

		it("lands at the aimed distance, capped at its range", function()
			local function landing(aimX)
				local world = S.createWorld()
				local tank = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 0 })
				local events = throwOnce(world, tank.id, { aim = { x = aimX, y = 0 }, attack = true })
				local boom = S.find(events, function(e)
					return e.type == "explosion"
				end)
				if not boom then
					error("no explosion")
				end
				return boom.pos.x
			end
			expect(landing(2)).toBeCloseTo(2, 5)
			expect(landing(50)).toBeCloseTo(floret.range, 5)
		end)

		it("does not hurt teammates", function()
			local world = S.createWorld()
			local tank = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 0 })
			local ally = S.spawnHero(world, "carrot-sniper", "blue", { x = 3, y = 0 })
			throwOnce(world, tank.id, { aim = { x = 3, y = 0 }, attack = true })
			expect(ally.hp).toBe(ally.maxHp)
		end)

		it("charges the super with explosion damage", function()
			local world = S.createWorld()
			local tank = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 0 })
			S.spawnHero(world, "blender-bot", "red", { x = 3, y = 0 })
			throwOnce(world, tank.id, { aim = { x = 3, y = 0 }, attack = true })
			expect(tank.superCharge).toBeCloseTo(floret.explosion.damage / broccoli.superChargeDamage, 5)
		end)
	end)

	describe("broccoli tank super (instant forest)", function()
		local function plantForest()
			local world = S.createWorld()
			local tank = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 0 })
			tank.superCharge = 1
			S.setHeroInput(world, tank.id, { aim = { x = 5, y = 0 }, super = true })
			run(world, 1)
			S.setHeroInput(world, tank.id, {})
			run(world, TICK_RATE) -- Let the seed land.
			return world, tank
		end

		it("plants a slowing zone where the seed lands", function()
			local world = plantForest()
			expect(world.zones).toHaveLength(1)
			expect(world.zones[1].pos.x).toBeCloseTo(5, 5)
			expect(world.zones[1].radius).toBe(seed.zone.radius)
		end)

		it("slows enemies inside it but not allies", function()
			local world = plantForest()
			local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = 5, y = 1 })
			local ally = S.spawnHero(world, "carrot-sniper", "blue", { x = 5, y = -1 })
			S.setHeroInput(world, enemy.id, { move = { x = 0, y = 0.0001 } })
			S.setHeroInput(world, ally.id, { move = { x = 0, y = -0.0001 } })
			-- Unit-length moves: clampLength keeps tiny vectors tiny, so set exact ones.
			enemy.input.move = { x = 0, y = 1 }
			ally.input.move = { x = 0, y = -1 }
			S.step(world)
			local speed = S.CHARACTERS["carrot-sniper"].speed / TICK_RATE
			expect(enemy.pos.y - 1).toBeCloseTo(speed * (1 - seed.zone.slow), 5)
			expect(-1 - ally.pos.y).toBeCloseTo(speed, 5)
		end)

		it("disappears after its duration", function()
			local world = plantForest()
			run(world, S.round(seed.zone.durationSeconds * TICK_RATE))
			expect(world.zones).toHaveLength(0)
		end)

		it("damages and pushes enemies when the seed lands", function()
			local world = S.createWorld()
			local tank = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = 5, y = 1 })
			tank.superCharge = 1
			throwOnce(world, tank.id, { aim = { x = 5, y = 0 }, super = true })
			expect(enemy.hp).toBeLessThan(enemy.maxHp)
			expect(enemy.pos.y).toBeGreaterThan(1.5)
			expect(tank.superCharge).toBe(0)
		end)
	end)

	describe("broccoli tank is heavy", function()
		it("takes much less knockback than the carrot from the same blast", function()
			local function pushed(character)
				local world = S.createWorld()
				local thrower = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 0 })
				local target = S.spawnHero(world, character, "red", { x = 3, y = 1 })
				throwOnce(world, thrower.id, { aim = { x = 3, y = 0 }, attack = true })
				return target.pos.y - 1
			end
			expect(pushed("broccoli-tank")).toBeLessThan(pushed("carrot-sniper") * 0.5)
		end)
	end)
end
