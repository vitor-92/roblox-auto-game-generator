-- Port of packages/sim/src/tomato.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local tomato = S.KITS["tomato-kamikaze"]
	local headbutt = H.asMelee(tomato.attack)
	local burst = H.asDash(tomato.super)

	describe("tomato kamikaze headbutt (melee)", function()
		it("hits an enemy right in front and lunges forward", function()
			local world = S.createWorld()
			local tom = S.spawnHero(world, "tomato-kamikaze", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = 1.5, y = 0 })
			S.setHeroInput(world, tom.id, { aim = { x = 1, y = 0 }, attack = true })
			local events = run(world, 1)
			expect(enemy.hp).toBe(enemy.maxHp - headbutt.damage)
			expect(S.some(events, function(e)
				return e.type == "melee"
			end)).toBe(true)
			S.setHeroInput(world, tom.id, {})
			run(world, 5)
			expect(tom.pos.x).toBeGreaterThan(0.3)
		end)

		it("misses enemies behind it or out of reach", function()
			local world = S.createWorld()
			local tom = S.spawnHero(world, "tomato-kamikaze", "blue", { x = 0, y = 0 })
			local behind = S.spawnHero(world, "carrot-sniper", "red", { x = -1.8, y = 0 })
			local far = S.spawnHero(world, "carrot-sniper", "red", { x = 4, y = 0 })
			S.setHeroInput(world, tom.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			expect(behind.hp).toBe(behind.maxHp)
			expect(far.hp).toBe(far.maxHp)
		end)
	end)

	describe("tomato kamikaze super (juicy burst)", function()
		local function burstInto(enemyX)
			local world = S.createWorld()
			local tom = S.spawnHero(world, "tomato-kamikaze", "blue", { x = 0, y = 0 })
			local ally = S.spawnHero(world, "broccoli-tank", "blue", { x = 1, y = 2.5 })
			local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = enemyX, y = 0 })
			tom.superCharge = 1
			S.setHeroInput(world, tom.id, { aim = { x = enemyX, y = 0 }, super = true })
			run(world, 1)
			S.setHeroInput(world, tom.id, {})
			local events = run(world, math.ceil((burst.distance / burst.speed) * TICK_RATE) + 2)
			return { world = world, t = tom, ally = ally, enemy = enemy, events = events }
		end

		it("dashes into the enemy and explodes for big damage", function()
			local r = burstInto(4)
			expect(S.some(r.events, function(e)
				return e.type == "explosion" and e.kind == "tomato-burst"
			end)).toBe(true)
			expect(r.enemy.hp).toBe(r.enemy.maxHp - burst.endExplosion.damage)
		end)

		it("turns into untargetable sauce instead of dying, then comes back", function()
			local r = burstInto(4)
			local world, tom = r.world, r.t
			expect(tom.alive).toBe(true)
			expect(tom.form).toBe("sauce")
			expect(tom.deaths).toBe(0)
			expect(S.some(r.events, function(e)
				return e.type == "form" and e.form == "sauce"
			end)).toBe(true)

			-- Sauce cannot be hurt.
			local shooter = S.spawnHero(world, "carrot-sniper", "red", { x = tom.pos.x - 4, y = tom.pos.y })
			S.setHeroInput(world, shooter.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, TICK_RATE)
			S.setHeroInput(world, shooter.id, {})
			expect(tom.hp).toBeGreaterThan(0)

			local ticks = 0
			while tom.form == "sauce" do
				-- `ticks++ < limit`: compares the old value, then increments.
				local old = ticks
				ticks += 1
				if not (old < burst.transform.seconds * TICK_RATE + 5) then
					break
				end
				run(world, 1)
			end
			expect(tom.form).toBe("normal")
			expect(tom.hp).toBe(S.round(tom.maxHp * burst.transform.hpOnReturn))
		end)

		it("shoves teammates in the blast without hurting them", function()
			local r = burstInto(4)
			expect(r.ally.hp).toBe(r.ally.maxHp)
			expect(r.ally.pos.y).toBeGreaterThan(2.5)
		end)

		it("sauce slows nearby enemies", function()
			local r = burstInto(4)
			local world, tom = r.world, r.t
			local victim = S.spawnHero(world, "carrot-sniper", "red", { x = tom.pos.x, y = tom.pos.y + 1 })
			victim.input.move = { x = 0, y = 1 }
			local before = victim.pos.y
			run(world, 1)
			local normalStep = 6 / TICK_RATE
			expect(victim.pos.y - before).toBeLessThan(normalStep * 0.9)
		end)
	end)
end
