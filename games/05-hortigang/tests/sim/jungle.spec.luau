-- Port of packages/sim/src/jungle.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	local TICK_RATE = S.TICK_RATE

	local function still()
		return { move = { x = 0, y = 0 }, aim = { x = 0, y = 0 }, attack = false, super = false }
	end

	local function harvestWorld()
		return S.createWorld({ seed = 2, layout = S.layoutFor("harvest"), mode = "harvest" })
	end
	local function harvestOf(world)
		return world.objective
	end
	local function creatures(world, kind)
		return S.filter(world.heroes, function(h)
			return h.side == S.NEUTRAL_SIDE and h.alive and (not kind or h.character == kind)
		end)
	end
	-- Steps with the given players standing still (the minions and creatures do their thing).
	-- `i < seconds * TICK_RATE` with i from 0, as in the TS loop (0.1 s -> 3 ticks).
	local function runFor(world, seconds, players)
		players = players or {}
		local i = 0
		while i < seconds * TICK_RATE do
			for _, p in players do
				S.setHeroInput(world, p.id, still())
			end
			S.step(world)
			i += 1
		end
	end

	describe("Colheita jungle", function()
		it("worms and crows are there from the start; the Slug Queen shows up 45 s in, in the middle", function()
			local world = harvestWorld()
			runFor(world, 0.1)
			expect(creatures(world, "worm")).toHaveLength(4)
			expect(creatures(world, "crow")).toHaveLength(4)
			expect(creatures(world, "slug-queen")).toHaveLength(0)
			runFor(world, 45)
			local queen = creatures(world, "slug-queen")[1]
			expect(queen).toBeDefined()
			expect(S.hypot(queen.pos.x, queen.pos.y)).toBeLessThan(0.5)
			-- Nobody's team: never a target for minions, towers or bots that leave them alone.
			expect(S.every(creatures(world), function(c)
				return c.side == S.NEUTRAL_SIDE
			end)).toBe(true)
		end)

		it("creatures are left alone until hit, then fight back whoever hit them", function()
			local world = harvestWorld()
			runFor(world, 0.1)
			local worm = creatures(world, "worm")[1]
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = worm.pos.x + 2.5, y = worm.pos.y })
			local nearest = S.nearestEnemy(world, hero, 4)
			expect(nearest and nearest.id)["not"].toBe(worm.id)
			local hp = hero.hp
			runFor(world, 2, { hero })
			expect(hero.hp).toBe(hp) -- resting worms do not start fights

			S.dealDamage(world, worm, 100, hero.id, true, "carrot-shot")
			-- The whole camp turns on the hero, and bots now see them as enemies.
			expect(S.filter(creatures(world, "worm"), function(w)
				return w.aggroId == hero.id
			end)).toHaveLength(2)
			local after = S.nearestEnemy(world, hero, 4)
			expect(after and after.character).toBe("worm")
			runFor(world, 3, { hero })
			expect(hero.hp).toBeLessThan(hp)
		end)

		it("a creature dragged too far gives up, walks home and heals", function()
			local world = harvestWorld()
			runFor(world, 0.1)
			local crow = creatures(world, "crow")[1]
			local home = table.clone(crow.spawn)
			local hero = S.spawnHero(world, "broccoli-tank", "blue", { x = crow.pos.x + 1, y = crow.pos.y })
			S.dealDamage(world, crow, 600, hero.id, true, "broccoli-floret")
			-- The hero runs off beyond the leash.
			hero.pos = { x = home.x + (if home.x > 0 then -1 else 1) * (S.JUNGLE_LEASH + 3), y = home.y }
			runFor(world, 6, { hero })
			expect(crow.aggroId).toBe(0)
			expect(S.hypot(crow.pos.x - home.x, crow.pos.y - home.y)).toBeLessThan(1)
			expect(crow.hp).toBe(crow.maxHp)
		end)

		it("taking down a worm or crow gives compost: heal and super charge", function()
			local world = harvestWorld()
			runFor(world, 0.1)
			local worm = creatures(world, "worm")[1]
			local hero = S.spawnHero(world, "corn-popper", "red", { x = worm.pos.x + 1.5, y = worm.pos.y })
			hero.hp = 1000
			hero.superCharge = 0
			S.dealDamage(world, worm, worm.hp, hero.id, false, "popcorn")
			expect(worm.alive).toBe(false)
			expect(hero.hp).toBe(1000 + S.COMPOST_HEAL)
			expect(hero.superCharge).toBeCloseTo(S.COMPOST_SUPER, 6)
			expect(S.some(world.events, function(e)
				return e.type == "jungle-reward" and e.reward == "compost" and e.heroId == hero.id
			end)).toBe(true)
		end)

		it("the Queen's blessing makes the team hit harder for a while", function()
			local world = harvestWorld()
			runFor(world, 46)
			local queen = creatures(world, "slug-queen")[1]
			local blue = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 3 })
			local red = S.spawnHero(world, "broccoli-tank", "red", { x = 0, y = -3 })
			S.dealDamage(world, queen, queen.hp, blue.id, true, "carrot-shot")
			expect(harvestOf(world).blessing).toEqual({ team = "blue", ticksLeft = S.BLESSING_SECONDS * TICK_RATE })
			expect(S.some(world.events, function(e)
				return e.type == "jungle-reward" and e.reward == "blessing" and e.team == "blue"
			end)).toBe(true)

			local before = red.hp
			S.dealDamage(world, red, 400, blue.id, true, "carrot-shot")
			expect(before - red.hp).toBeCloseTo(400 * S.BLESSING_DAMAGE, 6)
			local blueHp = blue.hp
			S.dealDamage(world, blue, 400, red.id, true, "broccoli-floret")
			expect(blueHp - blue.hp).toBe(400) -- the other team gets no bonus

			runFor(world, S.BLESSING_SECONDS + 1, { blue, red })
			expect(harvestOf(world).blessing).toBeNull()
		end)

		it("cleared camps come back later", function()
			local world = harvestWorld()
			runFor(world, 0.1)
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 5 })
			local camp = S.find(harvestOf(world).camps, function(c)
				return c.kind == "worm"
			end)
			for _, id in camp.ids do
				local worm = S.find(world.heroes, function(h)
					return h.id == id
				end)
				S.dealDamage(world, worm, worm.hp, hero.id, false, "carrot-shot")
			end
			runFor(world, 1, { hero })
			expect(camp.ids).toEqual({})
			runFor(world, 38, { hero })
			expect(camp.ids).toEqual({})
			runFor(world, 3, { hero })
			expect(camp.ids).toHaveLength(2)
		end)

		it("minion waves walk past the jungle without fighting it", function()
			local world = harvestWorld()
			runFor(world, 40)
			local hurt = S.filter(creatures(world), function(c)
				return c.hp < c.maxHp or c.aggroId ~= 0
			end)
			expect(hurt).toHaveLength(0)
		end)
	end)
end
