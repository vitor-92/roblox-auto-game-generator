-- Port of packages/sim/src/toaster.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run
	local TICK_RATE = S.TICK_RATE

	local kit = S.KITS["toaster-bot"]
	local toasts = H.asProjectile(kit.attack)
	local guard = H.asSummon(kit.super)
	local turretShot = H.asProjectile(S.KITS["toast-turret"].attack)

	local function hits(events)
		return S.filter(events, function(e)
			return e.type == "hit"
		end)
	end

	-- Uses the super toward +x and returns the turret.
	local function build(world, toaster)
		toaster.superCharge = 1
		S.setHeroInput(world, toaster.id, { aim = { x = guard.range, y = 0 }, super = true })
		run(world, 1)
		S.setHeroInput(world, toaster.id, {})
		local mine = S.filter(world.heroes, function(h)
			return h.ownerId == toaster.id and h.alive
		end)
		return mine[#mine]
	end

	describe("Robô Torradeira", function()
		it("pops two toasts at a time", function()
			local world = S.createWorld()
			local toaster = S.spawnHero(world, "toaster-bot", "blue", { x = 0, y = 0 })
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = 3, y = 0 })
			S.setHeroInput(world, toaster.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 1)
			expect(S.filter(world.projectiles, function(p)
				return p.kind == "toast"
			end)).toHaveLength(toasts.count)
			S.setHeroInput(world, toaster.id, {})
			run(world, TICK_RATE)
			expect(enemy.hp).toBe(enemy.maxHp - 2 * toasts.projectile.damage)
		end)

		it("toasts ricochet off the wall and hit who is around the corner", function()
			local world = S.createWorld()
			local wall = world.arena.width / 2
			local toaster = S.spawnHero(world, "toaster-bot", "blue", { x = wall - 2.5, y = 0 })
			-- Not in the line of fire: only a toast coming back from the wall reaches it.
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = wall - 2.5, y = 4.2 })
			S.setHeroInput(world, toaster.id, { aim = { x = 1, y = 1 }, attack = true })
			local events = run(world, 1)
			S.setHeroInput(world, toaster.id, {})
			for _, e in run(world, TICK_RATE) do
				table.insert(events, e)
			end
			expect(S.some(hits(events), function(h)
				return h.targetId == enemy.id and h.kind == "toast"
			end)).toBe(true)
		end)

		it("the super sets a guard toaster that stays put and shoots who comes near", function()
			local world = S.createWorld()
			local toaster = S.spawnHero(world, "toaster-bot", "blue", { x = -6, y = 0 })
			local turret = build(world, toaster)
			expect(turret.character).toBe("toast-turret")
			expect(turret.side).toBe(toaster.side)
			local at = table.clone(turret.pos)
			local enemy = S.spawnHero(world, "broccoli-tank", "red", { x = at.x + 4, y = 0 })
			-- Walk the owner away: the turret does not follow.
			S.setHeroInput(world, toaster.id, { move = { x = 0, y = 1 } })
			local events = run(world, 3 * TICK_RATE)
			expect(turret.pos).toEqual(at)
			local shots = S.filter(hits(events), function(h)
				return h.sourceId == turret.id and h.targetId == enemy.id
			end)
			expect(#shots).toBeGreaterThanOrEqual(2)
			expect(shots[1].amount).toBe(turretShot.projectile.damage)
			-- What the turret does is not the owner's damage: no super charge from it.
			expect(toaster.superCharge).toBe(0)
		end)

		it("the guard toaster cannot be pushed around", function()
			local world = S.createWorld()
			local toaster = S.spawnHero(world, "toaster-bot", "blue", { x = -6, y = 0 })
			local turret = build(world, toaster)
			turret.bot = false
			local at = table.clone(turret.pos)
			local tomato = S.spawnHero(world, "tomato-kamikaze", "red", { x = at.x + 1.4, y = 0 })
			S.setHeroInput(world, tomato.id, { aim = { x = -1, y = 0 }, attack = true })
			run(world, 5)
			expect(turret.hp).toBeLessThan(turret.maxHp)
			expect(turret.pos).toEqual(at)
		end)

		it("after a while the guard toaster pops and is gone", function()
			local world = S.createWorld()
			local toaster = S.spawnHero(world, "toaster-bot", "blue", { x = -6, y = 0 })
			local turret = build(world, toaster)
			turret.bot = false
			local near = S.spawnHero(world, "broccoli-tank", "red", { x = turret.pos.x + 1.6, y = 0 })
			run(world, S.round(guard.lifeSeconds * TICK_RATE))
			expect(turret.alive).toBe(false)
			expect(near.hp).toBe(near.maxHp - guard.deathExplosion.damage)
			run(world, TICK_RATE)
			expect(S.some(world.heroes, function(h)
				return h.character == "toast-turret"
			end)).toBe(false)
		end)

		it("is a structure: cannot be shrunk, and does not count as a player", function()
			expect(S.CHARACTERS["toast-turret"].unit).toEqual({ static = true, summon = "own" })
			expect(S.CHARACTERS["toast-turret"].maxHp).toBeLessThan(S.CHARACTERS["toaster-bot"].maxHp)
		end)
	end)
end
