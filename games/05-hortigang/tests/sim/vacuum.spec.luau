-- Port of packages/sim/src/vacuum.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local kit = S.KITS["vacuum-bot"]
	local suck = H.asMelee(kit.attack)
	local turbo = H.asSpin(kit.super)

	local function hits(events)
		return S.filter(events, function(e)
			return e.type == "hit"
		end)
	end
	local function distance(a, b)
		return S.hypot(a.pos.x - b.pos.x, a.pos.y - b.pos.y)
	end
	local function append(list, more)
		for _, e in more do
			table.insert(list, e)
		end
	end

	local function startTurbo(world, vacuum)
		vacuum.superCharge = 1
		S.setHeroInput(world, vacuum.id, { super = true })
		run(world, 1)
		S.setHeroInput(world, vacuum.id, {})
	end

	describe("Robô Aspirador", function()
		it("is slow and heavy", function()
			local stats = S.CHARACTERS["vacuum-bot"]
			expect(stats.knockbackTaken).toBeLessThan(1)
			expect(stats.maxHp).toBeGreaterThan(S.CHARACTERS["tomato-kamikaze"].maxHp * 1.3)
			expect(stats.speed).toBeLessThan(S.CHARACTERS["carrot-sniper"].speed)
		end)

		it("the nozzle hurts who is in front and drags them closer", function()
			local world = S.createWorld()
			local vacuum = S.spawnHero(world, "vacuum-bot", "blue", { x = 0, y = 0 })
			local front = S.spawnHero(world, "carrot-sniper", "red", { x = 2.8, y = 0 })
			local behind = S.spawnHero(world, "carrot-sniper", "red", { x = -2.8, y = 0 })
			local before = distance(vacuum, front)
			S.setHeroInput(world, vacuum.id, { aim = { x = 1, y = 0 }, attack = true })
			local events = run(world, 1)
			S.setHeroInput(world, vacuum.id, {})
			append(events, run(world, 8))
			expect(S.map(hits(events), function(h)
				return h.targetId
			end)).toEqual({ front.id })
			expect(front.hp).toBe(front.maxHp - suck.damage)
			expect(distance(vacuum, front)).toBeLessThan(before - 0.3)
			expect(behind.pos.x).toBeCloseTo(-2.8)
		end)

		it("the turbo pulls enemies in and grinds them", function()
			local world = S.createWorld()
			local vacuum = S.spawnHero(world, "vacuum-bot", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = turbo.radius - 0.2, y = 0 })
			local ally = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 2 })
			local before = distance(vacuum, enemy)
			startTurbo(world, vacuum)
			run(world, TICK_RATE)
			expect(distance(vacuum, enemy)).toBeLessThan(before - 1)
			expect(enemy.hp).toBeLessThan(enemy.maxHp)
			expect(ally.hp).toBe(ally.maxHp)
			expect(ally.pos).toEqual({ x = 0, y = 2 })
		end)

		it("the turbo swallows enemy shots: they never land, and each one gives life back", function()
			local function shoot(spinning)
				local world = S.createWorld()
				local vacuum = S.spawnHero(world, "vacuum-bot", "blue", { x = 0, y = 0 })
				local carrot = S.spawnHero(world, "carrot-sniper", "red", { x = 8, y = 0 })
				vacuum.hp = vacuum.maxHp - 1000
				if spinning then
					startTurbo(world, vacuum)
				end
				S.setHeroInput(world, carrot.id, { aim = { x = -1, y = 0 }, attack = true })
				local events = run(world, 1)
				S.setHeroInput(world, carrot.id, {})
				append(events, run(world, TICK_RATE))
				return {
					world = world,
					vacuum = vacuum,
					landed = #S.filter(hits(events), function(h)
						return h.targetId == vacuum.id
					end),
				}
			end
			local open = shoot(false)
			expect(open.landed).toBe(1)
			local closed = shoot(true)
			expect(closed.landed).toBe(0)
			expect(closed.world.projectiles).toHaveLength(0)
			expect(closed.vacuum.hp).toBe(closed.vacuum.maxHp - 1000 + turbo.absorbHeal)
		end)

		it("a swallowed bottle leaves no fire, and shots from its own team go through", function()
			local world = S.createWorld()
			local vacuum = S.spawnHero(world, "vacuum-bot", "blue", { x = 0, y = 0 })
			local pepper = S.spawnHero(world, "pepper-flamer", "red", { x = 6.5, y = 0 })
			local friend = S.spawnHero(world, "carrot-sniper", "blue", { x = -2, y = 0 })
			startTurbo(world, vacuum)
			pepper.superCharge = 1
			S.setHeroInput(world, pepper.id, { aim = { x = -6.5, y = 0 }, super = true })
			S.setHeroInput(world, friend.id, { aim = { x = 1, y = 0 }, attack = true })
			local events = run(world, 1)
			S.setHeroInput(world, pepper.id, {})
			S.setHeroInput(world, friend.id, {})
			append(events, run(world, TICK_RATE))
			expect(S.filter(world.zones, function(z)
				return z.kind == "pepper-fire"
			end)).toHaveLength(0)
			expect(S.some(hits(events), function(h)
				return h.kind == "pepper-bottle"
			end)).toBe(false)
			-- The friend's shot crossed the turbine and reached the pepper.
			expect(S.some(hits(events), function(h)
				return h.sourceId == friend.id and h.targetId == pepper.id
			end)).toBe(true)
		end)

		it("in Melancia the nozzle bumps the melon away like any other swing", function()
			local function kick(character)
				local world = S.createWorld({ mode = "melon", layout = S.layoutFor("melon") })
				local ball = if world.objective and world.objective.kind == "melon" then world.objective.ball else nil
				if not ball then
					error("no melon")
				end
				local hero = S.spawnHero(world, character, "blue", { x = ball.pos.x, y = ball.pos.y + 1.6 })
				S.setHeroInput(world, hero.id, { aim = { x = 0, y = -1 }, attack = true })
				run(world, 1)
				return -ball.vel.y
			end
			-- Away from the hero, and not a feeble tap: at least most of what a light fighter manages.
			expect(kick("vacuum-bot")).toBeGreaterThan(0)
			expect(kick("vacuum-bot")).toBeGreaterThan(kick("onion-ninja") * 0.8)
		end)

		it("nobody walks faster than a stick pushed all the way, even with an oversized input", function()
			local function walk(move)
				local world = S.createWorld()
				local hero = S.spawnHero(world, "vacuum-bot", "blue", { x = 0, y = 0 })
				-- Written straight into the hero, as a bot does: no setHeroInput to clamp it.
				hero.input = { move = move, aim = { x = 0, y = 0 }, attack = false, super = false }
				run(world, TICK_RATE)
				return S.hypot(hero.pos.x, hero.pos.y)
			end
			expect(walk({ x = 3, y = 4 })).toBeCloseTo(walk({ x = 0.6, y = 0.8 }), 5)
			expect(walk({ x = 1, y = 1 })).toBeCloseTo(walk({ x = 1, y = 0 }), 5)
		end)
	end)
end
