-- Port of packages/sim/src/cloner.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local kit = S.KITS["et-cloner"]
	local bolt = H.asProjectile(kit.attack)
	local cloning = H.asSummon(kit.super)
	local pop = cloning.deathExplosion

	local function hits(events)
		return S.filter(events, function(e)
			return e.type == "hit"
		end)
	end
	local function clonesOf(world, owner)
		return S.filter(world.heroes, function(h)
			return h.ownerId == owner.id
		end)
	end
	local function append(list, more)
		for _, e in more do
			table.insert(list, e)
		end
	end

	-- Uses the super toward +x and returns the clone.
	local function summon(world, cloner, distance)
		if distance == nil then
			distance = cloning.range
		end
		cloner.superCharge = 1
		S.setHeroInput(world, cloner.id, { aim = { x = distance, y = 0 }, super = true })
		run(world, 1)
		S.setHeroInput(world, cloner.id, {})
		local alive = S.filter(clonesOf(world, cloner), function(h)
			return h.alive
		end)
		return alive[#alive]
	end

	describe("ET Clonador", function()
		it("shoots two bolts side by side", function()
			local world = S.createWorld()
			local cloner = S.spawnHero(world, "et-cloner", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 3, y = 0 })
			S.setHeroInput(world, cloner.id, { aim = { x = 1, y = 0 }, attack = true })
			local events = run(world, 1)
			expect(S.filter(world.projectiles, function(p)
				return p.kind == "clone-bolt"
			end)).toHaveLength(bolt.count)
			S.setHeroInput(world, cloner.id, {})
			append(events, run(world, TICK_RATE))
			expect(S.filter(hits(events), function(h)
				return h.targetId == enemy.id
			end)).toHaveLength(2)
			expect(enemy.hp).toBe(enemy.maxHp - 2 * bolt.projectile.damage)
		end)

		it("the super leaves a clone on his side, where he aimed", function()
			local world = S.createWorld()
			local cloner = S.spawnHero(world, "et-cloner", "blue", { x = 0, y = 0 })
			local clone = summon(world, cloner, 2)
			expect(clone.character).toBe("et-clone")
			expect(clone.side).toBe(cloner.side)
			expect(clone.team).toBe(cloner.team)
			expect(clone.bot).toBe(true)
			expect(clone.pos.x).toBeCloseTo(2, 0)
			expect(cloner.superCharge).toBe(0)
			-- Aiming far away still drops it close by.
			local far = summon(world, cloner, 30)
			expect(S.hypot(far.pos.x - cloner.pos.x, far.pos.y - cloner.pos.y)).toBeLessThanOrEqual(cloning.range + 0.5)
		end)

		it("the clone shoots enemies near it, much weaker than the original", function()
			local world = S.createWorld()
			local cloner = S.spawnHero(world, "et-cloner", "blue", { x = -8, y = 0 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 0, y = 0 })
			local clone = summon(world, cloner)
			local events = run(world, 3 * TICK_RATE)
			local fromClone = S.filter(hits(events), function(h)
				return h.sourceId == clone.id and h.targetId == enemy.id
			end)
			expect(#fromClone).toBeGreaterThan(0)
			expect(fromClone[1].amount).toBeLessThan(bolt.projectile.damage / 2)
			-- It walked toward the fight.
			expect(clone.pos.x).toBeGreaterThan(cloner.pos.x + cloning.range)
			-- Its shots do not charge the owner's super.
			expect(cloner.superCharge).toBe(0)
		end)

		it("when its time is up the clone blows up and leaves the world", function()
			local world = S.createWorld()
			local cloner = S.spawnHero(world, "et-cloner", "blue", { x = 0, y = 0 })
			local clone = summon(world, cloner)
			-- Enemies that do nothing, so the clone lives its whole life.
			local near = S.spawnHero(world, "broccoli-tank", "red", { x = clone.pos.x + 1.5, y = 0 })
			local ally = S.spawnHero(world, "carrot-sniper", "blue", { x = clone.pos.x, y = 1.5 })
			clone.bot = false
			local events = run(world, S.round(cloning.lifeSeconds * TICK_RATE))
			expect(clone.alive).toBe(false)
			local blast = S.filter(hits(events), function(h)
				return h.kind == "clone-pop"
			end)
			expect(S.map(blast, function(h)
				return h.targetId
			end)).toEqual({ near.id })
			expect(blast[1].sourceId).toBe(cloner.id)
			expect(near.hp).toBe(near.maxHp - pop.damage)
			expect(ally.hp).toBe(ally.maxHp)
			expect(cloner.hp).toBe(cloner.maxHp)
			-- The blast does not charge the super.
			expect(cloner.superCharge).toBe(0)
			run(world, TICK_RATE)
			expect(clonesOf(world, cloner)).toHaveLength(0)
		end)

		it("knocked out early, the clone blows up just the same, once", function()
			local world = S.createWorld()
			local cloner = S.spawnHero(world, "et-cloner", "blue", { x = 0, y = 0 })
			local clone = summon(world, cloner)
			clone.bot = false
			local killer = S.spawnHero(world, "tomato-kamikaze", "red", { x = clone.pos.x + 1.3, y = 0 })
			clone.hp = 1
			S.setHeroInput(world, killer.id, { aim = { x = -1, y = 0 }, attack = true })
			local events = run(world, 2)
			S.setHeroInput(world, killer.id, {})
			append(events, run(world, TICK_RATE))
			expect(clone.alive).toBe(false)
			expect(S.filter(hits(events), function(h)
				return h.kind == "clone-pop" and h.targetId == killer.id
			end)).toHaveLength(1)
			-- Popping a clone is not a knockout.
			expect(killer.kills).toBe(0)
		end)

		it("only one clone at a time: a new one pops the old one", function()
			local world = S.createWorld()
			local cloner = S.spawnHero(world, "et-cloner", "blue", { x = 0, y = 0 })
			local first = summon(world, cloner)
			local second = summon(world, cloner)
			expect(first.alive).toBe(false)
			expect(second.alive).toBe(true)
			expect(S.filter(clonesOf(world, cloner), function(h)
				return h.alive
			end)).toHaveLength(1)
		end)

		it("a fallen clone scores nothing in Guerra de Comida", function()
			local world = S.createWorld()
			world.match = S.createMatch("food-fight")
			local cloner = S.spawnHero(world, "et-cloner", "blue", { x = 0, y = 0 })
			summon(world, cloner)
			run(world, S.round((cloning.lifeSeconds + 1) * TICK_RATE))
			expect(world.match.score).toEqual({ blue = 0, red = 0 })
		end)

		it("a clone cannot hold the hill", function()
			local world = S.createWorld()
			local cloner = S.spawnHero(world, "et-cloner", "blue", { x = 0, y = 0 })
			local clone = summon(world, cloner)
			local zone = { pos = { x = clone.pos.x, y = clone.pos.y }, radius = 3 }
			expect(S.heroOnHill(zone, cloner)).toBe(true)
			expect(S.heroOnHill(zone, clone)).toBe(false)
		end)

		it("in a free-for-all the clone fights for its owner", function()
			local world = S.createWorld()
			world.match = S.createMatch("salad")
			local cloner = S.spawnHero(world, "et-cloner", "blue", { x = 0, y = 0 })
			local clone = summon(world, cloner)
			expect(clone.side).toBe(cloner.side)
			run(world, 2 * TICK_RATE)
			expect(cloner.hp).toBe(cloner.maxHp)
		end)

		it("looks like a hero to its enemies: same size, less life", function()
			expect(S.CHARACTERS["et-clone"].radius).toBe(S.CHARACTERS["et-cloner"].radius)
			expect(S.CHARACTERS["et-clone"].maxHp).toBeLessThan(S.CHARACTERS["et-cloner"].maxHp)
			local unit = S.CHARACTERS["et-clone"].unit
			expect(unit and unit.summon).toBe("decoy")
		end)
	end)
end
