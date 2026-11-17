-- Port of packages/sim/src/pepper.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local kit = S.KITS["pepper-flamer"]
	local flame = H.asProjectile(kit.attack)
	local bottle = H.asProjectile(kit.super)

	local function hits(events)
		return S.filter(events, function(e)
			return e.type == "hit"
		end)
	end

	-- Stand-in for JSON.stringify of numbers (full precision).
	local function num(x)
		return string.format("%.17g", x)
	end

	describe("Pimenta Lança-Chamas", function()
		it("breathes a short fan of flames that go through the first enemy", function()
			local world = S.createWorld()
			local pepper = S.spawnHero(world, "pepper-flamer", "blue", { x = 0, y = 0 })
			local front = S.spawnHero(world, "broccoli-tank", "red", { x = 2, y = 0 })
			local behind = S.spawnHero(world, "broccoli-tank", "red", { x = 3.9, y = 0 })
			S.setHeroInput(world, pepper.id, { aim = { x = 1, y = 0 }, attack = true })
			local events = run(world, 1)
			expect(S.filter(world.projectiles, function(p)
				return p.kind == "pepper-flame"
			end)).toHaveLength(flame.count)
			S.setHeroInput(world, pepper.id, {})
			for _, e in run(world, TICK_RATE) do
				table.insert(events, e)
			end
			local struck = {}
			for _, h in hits(events) do
				struck[h.targetId] = true
			end
			expect(struck[front.id] == true).toBe(true)
			expect(struck[behind.id] == true).toBe(true)
			-- Short range: nothing reaches past it.
			expect(world.projectiles).toHaveLength(0)
			expect(flame.projectile.range).toBeLessThan(S.CHARACTERS["carrot-sniper"].range)
		end)

		it("the super leaves burning ground: enemies inside take damage in pulses, allies and the owner do not", function()
			local world = S.createWorld()
			local pepper = S.spawnHero(world, "pepper-flamer", "blue", { x = 0, y = 0 })
			local ally = S.spawnHero(world, "carrot-sniper", "blue", { x = 6, y = 0.5 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 6, y = -0.5 })
			pepper.superCharge = 1
			S.setHeroInput(world, pepper.id, { aim = { x = 6, y = 0 }, super = true })
			run(world, 1)
			S.setHeroInput(world, pepper.id, {})
			local events = run(world, TICK_RATE)
			local zone = S.find(world.zones, function(z)
				return z.kind == "pepper-fire"
			end)
			expect(zone).toBeDefined()
			expect(zone.damagePerSecond).toBe(bottle.projectile.zone.damagePerSecond)
			local landed = S.filter(hits(events), function(h)
				return h.targetId == enemy.id and h.kind == "pepper-bottle"
			end)
			expect(landed).toHaveLength(1)

			local hpAfterBlast = enemy.hp
			local allyHp = ally.hp
			local burn = S.filter(hits(run(world, 2 * TICK_RATE)), function(h)
				return h.kind == "pepper-fire"
			end)
			expect(#burn).toBeGreaterThanOrEqual(3)
			expect(S.every(burn, function(h)
				return h.targetId == enemy.id
			end)).toBe(true)
			expect(enemy.hp).toBeLessThan(hpAfterBlast)
			expect(ally.hp).toBe(allyHp)
			-- The burn does not recharge the super.
			expect(pepper.superCharge).toBe(0)

			-- It burns out.
			run(world, 5 * TICK_RATE)
			expect(world.zones).toHaveLength(0)
		end)

		it("the sneeze of the super throws her back", function()
			local world = S.createWorld()
			local pepper = S.spawnHero(world, "pepper-flamer", "blue", { x = 0, y = 0 })
			pepper.superCharge = 1
			S.setHeroInput(world, pepper.id, { aim = { x = 5, y = 0 }, super = true })
			run(world, 1)
			S.setHeroInput(world, pepper.id, {})
			run(world, 10)
			expect(pepper.pos.x).toBeLessThan(-0.5)
		end)

		it("medium bots step out of burning ground; easy bots stay and cook", function()
			local function move(level, burning)
				local world = S.createWorld()
				local bot = S.spawnHero(world, "broccoli-tank", "red", { x = 0.5, y = 0 }, { bot = true, botLevel = level })
				if burning then
					table.insert(world.zones, {
						id = 99,
						kind = "pepper-fire",
						ownerId = 0,
						team = "blue",
						side = 0,
						pos = { x = 0, y = 0 },
						radius = 2.4,
						slow = 0,
						damagePerSecond = 400,
						healPerSecond = 0,
						slowsAllies = false,
						ticksLeft = 150,
						totalTicks = 150,
					})
				end
				return S.computeBotInput(world, bot).move
			end
			-- Straight out of the fire (the zone's center is to the left).
			expect(move("medium", true).x).toBeGreaterThan(0.9)
			-- The easy bot walks as if nothing was there.
			expect(move("easy", true)).toEqual(move("easy", false))
		end)

		it("is deterministic and sits between the carrot and the corn in damage per second", function()
			local function play()
				local world = S.createWorld({ seed = 7 })
				local a = S.spawnHero(world, "pepper-flamer", "blue", { x = -4, y = 0 }, { bot = true })
				S.spawnHero(world, "tomato-kamikaze", "red", { x = 4, y = 0 }, { bot = true })
				run(world, 10 * TICK_RATE)
				return table.concat({ num(a.pos.x), num(a.pos.y), num(a.hp), num(world.heroes[2].hp), num(world.rngState) }, "|")
			end
			expect(play()).toBe(play())
			expect(S.sustainedDps(kit)).toBeGreaterThan(S.sustainedDps(S.KITS["carrot-sniper"]))
			expect(S.sustainedDps(kit)).toBeLessThan(S.sustainedDps(S.KITS["corn-popper"]))
		end)
	end)
end
