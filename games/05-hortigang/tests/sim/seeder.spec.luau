-- Port of packages/sim/src/seeder.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local kit = S.KITS["seeder-bot"]
	local seed = H.asProjectile(kit.attack).projectile
	local field = H.asProjectile(kit.super)
	local mine = seed.mine
	local blast = seed.explosion
	-- Ticks for a seed thrown `d` units to land.
	local function flight(d)
		return math.ceil((d / seed.speed) * TICK_RATE) + 1
	end
	local ARM = S.round(mine.armSeconds * TICK_RATE)

	local function hits(events)
		return S.filter(events, function(e)
			return e.type == "hit"
		end)
	end
	local function mines(world)
		return S.filter(world.projectiles, function(p)
			return p.parked
		end)
	end
	local function hasEvent(events, kind)
		return S.some(events, function(e)
			return e.type == kind
		end)
	end
	local function append(events, more)
		for _, e in more do
			table.insert(events, e)
		end
		return events
	end

	local function throwSeed(world, hero, aim, slot)
		slot = slot or "attack"
		if slot == "super" then
			hero.superCharge = 1
		end
		S.setHeroInput(world, hero.id, { aim = aim, [slot] = true })
		local events = run(world, 1)
		S.setHeroInput(world, hero.id, {})
		return events
	end

	describe("Robô Semeadeira", function()
		it(
			"the seed buries itself where it lands, sprouts after a moment and stays there",
			function()
				local world = S.createWorld()
				local seeder = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 })
				local events = throwSeed(world, seeder, { x = 5, y = 0 })
				append(events, run(world, flight(5)))
				expect(hasEvent(events, "mine-planted")).toBe(true)
				expect(hasEvent(events, "explosion")).toBe(false)
				local planted = mines(world)[1]
				expect(planted and planted.pos.x).toBeCloseTo(5, 1)
				expect(S.mineArmed(planted)).toBe(false)
				run(world, ARM)
				expect(S.mineArmed(planted)).toBe(true)
				expect(mines(world)).toHaveLength(1)
			end
		)

		it("an armed mine blows up when an enemy comes near", function()
			local world = S.createWorld()
			local seeder = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 5, y = 6 })
			throwSeed(world, seeder, { x = 5, y = 0 })
			run(world, flight(5) + ARM)
			expect(enemy.hp).toBe(enemy.maxHp)
			enemy.input =
				{ move = { x = 0, y = -1 }, aim = { x = 0, y = 0 }, attack = false, super = false }
			local events = run(world, TICK_RATE * 2)
			local dealt = S.map(
				S.filter(hits(events), function(h)
					return h.targetId == enemy.id
				end),
				function(h)
					return h.amount
				end
			)
			expect(dealt).toEqual({ blast.damage })
			expect(mines(world)).toHaveLength(0)
			-- The blast went off with the enemy at the edge of the trigger, not on top of it.
			local boom = S.find(events, function(e)
				return e.type == "explosion"
			end)
			expect(boom and boom.kind).toBe("seed-mine")
		end)

		it("a mine that is not armed yet lets enemies walk over it", function()
			local world = S.createWorld()
			local seeder = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 })
			throwSeed(world, seeder, { x = 5, y = 0 })
			run(world, flight(5))
			local enemy = S.spawnHero(world, "carrot-sniper", "red", { x = 5, y = 1 })
			run(world, ARM - 3)
			expect(enemy.hp).toBe(enemy.maxHp)
			expect(mines(world)).toHaveLength(1)
			run(world, 5)
			expect(enemy.hp).toBe(enemy.maxHp - blast.damage)
		end)

		it("landing right on an enemy blows up at once", function()
			local world = S.createWorld()
			local seeder = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 5, y = 0 })
			local events = throwSeed(world, seeder, { x = 5, y = 0 })
			append(events, run(world, flight(5)))
			expect(hasEvent(events, "mine-planted")).toBe(false)
			expect(enemy.hp).toBe(enemy.maxHp - blast.damage)
			expect(world.projectiles).toHaveLength(0)
		end)

		it("teammates set it off too, but only take the shove; the owner never does", function()
			local world = S.createWorld()
			local seeder = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 })
			throwSeed(world, seeder, { x = 3, y = 0 })
			run(world, flight(3) + ARM)
			-- The owner walks right over it: nothing.
			seeder.pos = { x = 3, y = 0.3 }
			run(world, 3)
			expect(mines(world)).toHaveLength(1)
			seeder.pos = { x = -5, y = 0 }
			local friend = S.spawnHero(world, "carrot-sniper", "blue", { x = 3, y = 1.5 })
			local events = run(world, 6)
			expect(mines(world)).toHaveLength(0)
			expect(friend.hp).toBe(friend.maxHp)
			expect(hits(events)).toHaveLength(0)
			expect(friend.pos.y).toBeGreaterThan(1.8)
		end)

		it("withers away when its time is up", function()
			local world = S.createWorld()
			local seeder = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 })
			throwSeed(world, seeder, { x = 4, y = 0 })
			run(world, flight(4) + S.round(mine.lifeSeconds * TICK_RATE) - 5)
			expect(mines(world)).toHaveLength(1)
			local events = run(world, 6)
			expect(mines(world)).toHaveLength(0)
			expect(hasEvent(events, "explosion")).toBe(false)
		end)

		it("only so many mines per owner: planting one more removes the oldest", function()
			local world = S.createWorld()
			local seeder = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 })
			local ids = {}
			for i = 0, mine.maxPerOwner do
				seeder.ammo = kit.maxAmmo
				seeder.attackCooldownTicks = 0
				throwSeed(world, seeder, { x = 4 * math.cos(i), y = 4 * math.sin(i) })
				table.insert(ids, world.projectiles[#world.projectiles].id)
				run(world, flight(4))
			end
			local left = S.map(mines(world), function(p)
				return p.id
			end)
			expect(left).toHaveLength(mine.maxPerOwner)
			expect(left)["not"].toContain(ids[1])
			expect(left).toContain(ids[#ids])
		end)

		it(
			"Safra Explosiva plants a fan of mines at once, which do not charge the super",
			function()
				local world = S.createWorld()
				local seeder = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 })
				throwSeed(world, seeder, { x = 5, y = 0 }, "super")
				run(world, flight(5))
				local planted = mines(world)
				expect(planted).toHaveLength(field.count)
				expect(S.every(planted, function(p)
					return not p.chargesSuper
				end)).toBe(true)
				local angles = S.map(planted, function(p)
					return math.atan2(p.pos.y, p.pos.x)
				end)
				table.sort(angles)
				expect(angles[#angles] - angles[1]).toBeCloseTo(field.spread, 1)
			end
		)

		it("the Aspirador turbine swallows mines on the ground like any other shot", function()
			local world = S.createWorld()
			local seeder = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 })
			throwSeed(world, seeder, { x = 5, y = 0 })
			run(world, flight(5))
			local vacuum = S.spawnHero(world, "vacuum-bot", "red", { x = 7, y = 0 })
			vacuum.superCharge = 1
			S.setHeroInput(world, vacuum.id, { super = true })
			run(world, 2)
			expect(mines(world)).toHaveLength(0)
			expect(vacuum.hp).toBe(vacuum.maxHp)
		end)

		-- The TS test runs snapshotOf/worldFromSnapshot (protocol.ts). The port's snapshot is built in
		-- server/Room.luau with src/shared/Net.luau: projectiles go whole through `Net.compact` and the
		-- client uses them as they arrive (client/Match.luau). Same check over that path, through JSON.
		it("mines survive the trip over the network (plain data in the snapshot)", function()
			local fs = require("@lune/fs")
			local luau = require("@lune/luau")
			local serde = require("@lune/serde")
			local mockGame = {
				GetService = function()
					return {}
				end,
			}
			local Net = luau.load(
				fs.readFile("src/shared/Net.luau"),
				{ debugName = "Net", environment = { game = mockGame } }
			)()

			local world = S.createWorld()
			local seeder = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 })
			throwSeed(world, seeder, { x = 5, y = 0 })
			run(world, flight(5) + ARM)
			local state = {}
			local snapshot = serde.decode(
				"json",
				serde.encode("json", {
					heroes = Net.encodeHeroes(world.heroes, state),
					projectiles = Net.compact(world.projectiles),
				})
			)
			local planted = snapshot.projectiles[1]
			expect(planted and planted.parked).toBe(true)
			expect(planted and S.mineArmed(planted)).toBe(true)
			expect(planted and planted.mine).toEqual(mine)
			expect(S.every(Net.encodeHeroes(world.heroes, state), function(h)
				local n = 0
				for _ in h do
					n += 1
				end
				return n == 1
			end)).toBe(true)
		end)

		it("is deterministic", function()
			local function simulate()
				local world = S.createWorld({ seed = 4 })
				local seeder = S.spawnHero(
					world,
					"seeder-bot",
					"blue",
					{ x = 0, y = 6 },
					{ bot = true }
				)
				S.spawnHero(world, "tomato-kamikaze", "red", { x = 0, y = -6 }, { bot = true })
				seeder.superCharge = 1
				run(world, TICK_RATE * 12)
				return H.stringify(world)
			end
			expect(simulate()).toBe(simulate())
		end)
	end)
end
