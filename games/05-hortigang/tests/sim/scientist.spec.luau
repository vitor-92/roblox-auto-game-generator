-- Port of packages/sim/src/scientist.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local kit = S.KITS["et-scientist"]
	local ray = H.asProjectile(kit.attack)
	local beam = H.asProjectile(kit.super)
	local shrink = beam.projectile.status

	local function hits(events)
		return S.filter(events, function(e)
			return e.type == "hit"
		end)
	end

	-- Fires the super toward +x and lets the beam fly its whole range.
	local function fireBeam(world, scientist)
		scientist.superCharge = 1
		S.setHeroInput(world, scientist.id, { aim = { x = 1, y = 0 }, super = true })
		local events = run(world, 1)
		S.setHeroInput(world, scientist.id, {})
		for _, e in run(world, math.ceil((beam.projectile.range / beam.projectile.speed) * TICK_RATE) + 2) do
			table.insert(events, e)
		end
		return events
	end

	describe("ET Cientista", function()
		it("the ray goes through the first enemy and stops at the second", function()
			local world = S.createWorld()
			local scientist = S.spawnHero(world, "et-scientist", "blue", { x = 0, y = 0 })
			local first = S.spawnHero(world, "broccoli-tank", "red", { x = 2, y = 0 })
			local second = S.spawnHero(world, "broccoli-tank", "red", { x = 4, y = 0 })
			local third = S.spawnHero(world, "broccoli-tank", "red", { x = 6, y = 0 })
			S.setHeroInput(world, scientist.id, { aim = { x = 1, y = 0 }, attack = true })
			local events = run(world, 1)
			S.setHeroInput(world, scientist.id, {})
			for _, e in run(world, TICK_RATE) do
				table.insert(events, e)
			end
			expect(S.map(hits(events), function(h)
				return h.targetId
			end)).toEqual({ first.id, second.id })
			expect(first.hp).toBe(first.maxHp - ray.projectile.damage)
			expect(third.hp).toBe(third.maxHp)
			-- The plain ray shrinks nobody.
			expect(first.status).toBeNull()
		end)

		it("the super shrinks every enemy in its way, not allies", function()
			local world = S.createWorld()
			local scientist = S.spawnHero(world, "et-scientist", "blue", { x = -4, y = 0 })
			local near = S.spawnHero(world, "broccoli-tank", "red", { x = -1, y = 0 })
			local far = S.spawnHero(world, "carrot-sniper", "red", { x = 2, y = 0.3 })
			local aside = S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = 5 })
			local ally = S.spawnHero(world, "carrot-sniper", "blue", { x = 0.5, y = -0.2 })
			fireBeam(world, scientist)
			for _, enemy in { near, far } do
				expect(enemy.status and enemy.status.kind).toBe("shrink")
				expect(enemy.radius).toBeCloseTo(S.CHARACTERS[enemy.character].radius * shrink.scale)
				expect(enemy.hp).toBe(enemy.maxHp - beam.projectile.damage)
			end
			expect(aside.status).toBeNull()
			expect(ally.status).toBeNull()
			expect(ally.radius).toBe(S.CHARACTERS[ally.character].radius)
			expect(scientist.status).toBeNull()
		end)

		it("a shrunk hero hits softer and charges its super slower", function()
			local tomato = H.asMelee(S.KITS["tomato-kamikaze"].attack)
			local function swing(shrunk)
				local world = S.createWorld()
				local scientist = S.spawnHero(world, "et-scientist", "blue", { x = -4, y = 0 })
				local enemy = S.spawnHero(world, "tomato-kamikaze", "red", { x = 0, y = 0 })
				if shrunk then
					fireBeam(world, scientist)
				end
				local victim = S.spawnHero(world, "broccoli-tank", "blue", { x = enemy.pos.x + 1.4, y = enemy.pos.y })
				S.setHeroInput(world, enemy.id, { aim = { x = 1, y = 0 }, attack = true })
				run(world, 1)
				return { dealt = victim.maxHp - victim.hp, charge = enemy.superCharge }
			end
			local normal = swing(false)
			local small = swing(true)
			expect(normal.dealt).toBe(tomato.damage)
			expect(small.dealt).toBeCloseTo(tomato.damage * shrink.damageFactor)
			expect(small.charge).toBeCloseTo(normal.charge * shrink.damageFactor)
		end)

		it("shrunk heroes run faster on their little legs", function()
			local function walk(shrunk)
				local world = S.createWorld()
				local scientist = S.spawnHero(world, "et-scientist", "blue", { x = -4, y = 0 })
				local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 0, y = 0 })
				if shrunk then
					fireBeam(world, scientist)
				else
					run(world, math.ceil((beam.projectile.range / beam.projectile.speed) * TICK_RATE) + 3)
				end
				local from = enemy.pos.y
				S.setHeroInput(world, enemy.id, { move = { x = 0, y = 1 } })
				run(world, TICK_RATE)
				return enemy.pos.y - from
			end
			expect(walk(true)).toBeCloseTo(walk(false) * shrink.speedFactor, 1)
		end)

		it("the shrinking wears off, and does not stack", function()
			local world = S.createWorld()
			local scientist = S.spawnHero(world, "et-scientist", "blue", { x = -4, y = 0 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 0, y = 0 })
			fireBeam(world, scientist)
			local small = enemy.radius
			fireBeam(world, scientist)
			expect(enemy.radius).toBe(small)
			run(world, S.round(shrink.seconds * TICK_RATE))
			expect(enemy.status).toBeNull()
			expect(enemy.radius).toBe(S.CHARACTERS["broccoli-tank"].radius)
		end)

		it("a knocked out hero comes back at full size", function()
			local world = S.createWorld()
			local scientist = S.spawnHero(world, "et-scientist", "blue", { x = -4, y = 0 })
			local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = 0 })
			enemy.hp = beam.projectile.damage + 1
			fireBeam(world, scientist)
			expect(enemy.status)["not"].toBeNull()
			enemy.hp = 1
			S.setHeroInput(world, scientist.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, TICK_RATE)
			S.setHeroInput(world, scientist.id, {})
			expect(enemy.alive).toBe(false)
			run(world, 10 * TICK_RATE)
			expect(enemy.alive).toBe(true)
			expect(enemy.status).toBeNull()
			expect(enemy.radius).toBe(S.CHARACTERS["carrot-sniper"].radius)
		end)

		it("structures cannot be shrunk", function()
			local world = S.createWorld()
			local scientist = S.spawnHero(world, "et-scientist", "blue", { x = -4, y = 0 })
			local tower = S.spawnHero(world, "scarecrow", "red", { x = 0, y = 0 })
			fireBeam(world, scientist)
			expect(tower.hp).toBeLessThan(tower.maxHp)
			expect(tower.status).toBeNull()
			expect(tower.radius).toBe(S.CHARACTERS.scarecrow.radius)
		end)
	end)
end
