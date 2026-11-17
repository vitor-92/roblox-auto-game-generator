-- Port of packages/sim/src/combat.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)

	local carrot = S.KITS["carrot-sniper"]
	local carrotAttack = H.asProjectile(carrot.attack)
	local carrotSuper = H.asProjectile(carrot.super)

	-- Steps the world and returns every event produced (JS loop: `for (i = 0; i < ticks; i++)`).
	local function run(world, ticks)
		local events = {}
		local i = 0
		while i < ticks do
			S.step(world)
			for _, e in world.events do
				table.insert(events, e)
			end
			i += 1
		end
		return events
	end

	local function append(list, more)
		for _, e in more do
			table.insert(list, e)
		end
		return list
	end

	local function hits(events)
		return S.filter(events, function(e)
			return e.type == "hit"
		end)
	end
	local function fires(events, ability)
		return S.filter(events, function(e)
			return e.type == "fire" and e.ability == ability
		end)
	end

	-- One carrot at the origin aiming +x and a broccoli dummy `distance` units away.
	local function duel(distance)
		local world = S.createWorld()
		local shooter = S.spawnHero(world, "carrot-sniper", "blue", { x = -10, y = 0 })
		local target = S.spawnHero(world, "broccoli-tank", "red", { x = -10 + distance, y = 0 })
		return world, shooter, target
	end

	local function singleShotDamage(distance)
		local world, shooter = duel(distance)
		S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
		local events = run(world, 1)
		S.setHeroInput(world, shooter.id, {})
		append(events, run(world, S.TICK_RATE))
		local hit = hits(events)[1]
		if not hit or hit.type ~= "hit" then
			error("expected a hit")
		end
		return hit.amount
	end

	describe("carrot sniper basic attack", function()
		it("damages an enemy in range", function()
			local world, shooter, target = duel(5)
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			run(world, S.TICK_RATE)
			local damage = target.maxHp - target.hp
			expect(damage).toBeGreaterThan(carrotAttack.projectile.damage * 0.6)
			expect(damage).toBeLessThan(carrotAttack.projectile.damage * 1.4)
		end)

		it("deals more damage the farther the shot travels", function()
			expect(singleShotDamage(9)).toBeGreaterThan(singleShotDamage(2))
		end)

		it("does not reach targets beyond its range", function()
			local world, shooter, target = duel(carrotAttack.projectile.range + 2)
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			run(world, S.TICK_RATE * 2)
			expect(target.hp).toBe(target.maxHp)
			expect(world.projectiles).toHaveLength(0)
		end)

		it("pierces the first target and hits the one behind it", function()
			local world = S.createWorld()
			local shooter = S.spawnHero(world, "carrot-sniper", "blue", { x = -10, y = 0 })
			local first = S.spawnHero(world, "broccoli-tank", "red", { x = -6, y = 0 })
			local second = S.spawnHero(world, "broccoli-tank", "red", { x = -3, y = 0 })
			local third = S.spawnHero(world, "broccoli-tank", "red", { x = 0, y = 0 })
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			run(world, S.TICK_RATE)
			expect(first.hp).toBeLessThan(first.maxHp)
			expect(second.hp).toBeLessThan(second.maxHp)
			expect(third.hp).toBe(third.maxHp)
		end)

		it("never hits teammates", function()
			local world = S.createWorld()
			local shooter = S.spawnHero(world, "carrot-sniper", "blue", { x = -10, y = 0 })
			local ally = S.spawnHero(world, "broccoli-tank", "blue", { x = -6, y = 0 })
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			run(world, S.TICK_RATE)
			expect(ally.hp).toBe(ally.maxHp)
		end)

		it("pushes the shooter backwards with recoil", function()
			local world, shooter = duel(20)
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			run(world, 10)
			expect(shooter.pos.x).toBeLessThan(-10.1)
		end)

		it("knocks the target back along the shot", function()
			local world, shooter, target = duel(4)
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			run(world, 15)
			expect(target.pos.x).toBeGreaterThan(-6)
		end)
	end)

	describe("ammo and fire rate", function()
		it("fires at most maxAmmo shots in a burst, then reloads", function()
			local world, shooter = duel(30)
			S.setHeroInput(world, shooter.id, { aim = { x = 0, y = 1 }, attack = true })
			local burst = fires(run(world, S.TICK_RATE * 1.2), "attack")
			expect(burst).toHaveLength(carrot.maxAmmo)
			expect(shooter.ammo).toBeLessThan(1)

			local reload = fires(run(world, math.ceil(carrot.reloadSeconds * S.TICK_RATE) + 1), "attack")
			expect(#reload).toBeGreaterThanOrEqual(1)
		end)

		it("respects the minimum interval between shots", function()
			local world, shooter = duel(30)
			S.setHeroInput(world, shooter.id, { aim = { x = 0, y = 1 }, attack = true })
			local ticks = S.round(carrot.fireIntervalSeconds * S.TICK_RATE)
			expect(fires(run(world, ticks), "attack")).toHaveLength(1)
		end)
	end)

	describe("carrot sniper super", function()
		it("cannot fire before it is charged", function()
			local world, shooter = duel(5)
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, super = true })
			expect(fires(run(world, 5), "super")).toHaveLength(0)
		end)

		it("charges from basic attack damage only", function()
			local world, shooter = duel(5)
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			local dealt = S.sum(hits(run(world, S.TICK_RATE)), function(e)
				return if e.type == "hit" then e.amount else 0
			end)
			expect(shooter.superCharge).toBeCloseTo(dealt / carrot.superChargeDamage, 5)

			shooter.superCharge = 1
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, super = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			run(world, S.TICK_RATE)
			expect(shooter.superCharge).toBe(0)
		end)

		it("fires a fan of slices and resets the charge", function()
			local world, shooter = duel(30)
			shooter.superCharge = 1
			S.setHeroInput(world, shooter.id, { aim = { x = 0, y = 1 }, super = true })
			run(world, 1)
			expect(S.filter(world.projectiles, function(p)
				return p.kind == "carrot-slice"
			end)).toHaveLength(carrotSuper.count)
			expect(shooter.superCharge).toBe(0)
		end)

		it("slices ricochet off the arena walls", function()
			local world = S.createWorld()
			local shooter = S.spawnHero(world, "carrot-sniper", "blue", { x = 12, y = 0 })
			shooter.superCharge = 1
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, super = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			run(world, 10)
			local slices = S.filter(world.projectiles, function(p)
				return p.kind == "carrot-slice"
			end)
			expect(#slices).toBeGreaterThan(0)
			expect(S.every(slices, function(p)
				return p.vel.x < 0
			end)).toBe(true)
			expect(S.every(slices, function(p)
				return p.bouncesLeft < carrotSuper.projectile.bounces
			end)).toBe(true)
		end)
	end)

	describe("death, respawn and regen", function()
		it("kills, credits the killer and respawns at spawn with full HP", function()
			local world, shooter, target = duel(5)
			target.hp = 10
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			local events = run(world, S.TICK_RATE)
			expect(target.alive).toBe(false)
			expect(target.deaths).toBe(1)
			expect(shooter.kills).toBe(1)
			expect(S.some(events, function(e)
				return e.type == "death" and e.heroId == target.id
			end)).toBe(true)

			local respawnEvents = run(world, S.RESPAWN_SECONDS * S.TICK_RATE)
			expect(S.some(respawnEvents, function(e)
				return e.type == "respawn" and e.heroId == target.id
			end)).toBe(true)
			expect(target.alive).toBe(true)
			expect(target.hp).toBe(target.maxHp)
			expect(target.pos).toEqual(target.spawn)
		end)

		it("dead heroes are not hit by projectiles", function()
			local world, shooter, target = duel(5)
			target.alive = false
			target.respawnTicks = 999
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			expect(hits(run(world, S.TICK_RATE))).toHaveLength(0)
		end)

		it("regenerates HP only after the regen delay", function()
			local world = S.createWorld()
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			hero.hp = 1000
			hero.ticksSinceCombat = 0
			run(world, S.REGEN_DELAY_SECONDS * S.TICK_RATE - 1)
			expect(hero.hp).toBe(1000)
			run(world, S.TICK_RATE)
			expect(hero.hp).toBeGreaterThan(1000)
		end)
	end)

	describe("auto-aim", function()
		it("aims at the nearest enemy in range when no aim is given", function()
			local world = S.createWorld()
			local shooter = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			local target = S.spawnHero(world, "broccoli-tank", "red", { x = 3, y = 4 })
			S.setHeroInput(world, shooter.id, { attack = true })
			run(world, 1)
			S.setHeroInput(world, shooter.id, {})
			run(world, S.TICK_RATE)
			expect(target.hp).toBeLessThan(target.maxHp)
		end)
	end)

	describe("segmentCircleHit", function()
		it("finds the entry point", function()
			expect(S.segmentCircleHit({ x = 0, y = 0 }, { x = 10, y = 0 }, { x = 5, y = 0 }, 1)).toBeCloseTo(0.4, 5)
		end)
		it("misses when the circle is off the segment", function()
			expect(S.segmentCircleHit({ x = 0, y = 0 }, { x = 10, y = 0 }, { x = 5, y = 2 }, 1)).toBeNull()
			expect(S.segmentCircleHit({ x = 0, y = 0 }, { x = 1, y = 0 }, { x = 5, y = 0 }, 1)).toBeNull()
		end)
	end)
end
