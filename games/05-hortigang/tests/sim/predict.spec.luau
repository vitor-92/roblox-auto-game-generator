-- Port of packages/sim/src/predict.test.ts
-- `JSON.stringify(world)` before/after comparisons become a deep copy compared with toEqual.
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	local function rep(n, v)
		local out = {}
		for i = 1, n do
			out[i] = { x = v.x, y = v.y }
		end
		return out
	end

	describe("movement prediction", function()
		it("matches what the simulation does with the same inputs", function()
			local world = S.createWorld({ layout = S.HORTA_ARENA })
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = -2, y = 14 })
			local moves = {}
			for _, m in rep(12, { x = 0, y = -1 }) do
				table.insert(moves, m)
			end
			for _, m in rep(8, { x = 0.7, y = -0.7 }) do
				table.insert(moves, m)
			end
			-- Walks into the crate at (0, 11): obstacles are resolved the same way.
			for _, m in rep(10, { x = 1, y = 0 }) do
				table.insert(moves, m)
			end
			local predicted = S.predictMovement(world, hero, moves)
			for _, move in moves do
				S.setHeroInput(world, hero.id, { move = move })
				S.step(world)
			end
			expect(predicted.pos.x).toBeCloseTo(hero.pos.x, 9)
			expect(predicted.pos.y).toBeCloseTo(hero.pos.y, 9)
		end)

		it("does not touch the world", function()
			local world = S.createWorld({ layout = S.HORTA_ARENA })
			local hero = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 0 })
			local before = S.deepCopy(world)
			S.predictMovement(world, hero, { { x = 1, y = 0 }, { x = 1, y = 0 } })
			expect(world).toEqual(before)
		end)

		it("gives up on dashes and pulls (only the server knows where they end)", function()
			local world = S.createWorld({ layout = S.HORTA_ARENA })
			local hero = S.spawnHero(world, "tomato-kamikaze", "blue", { x = 0, y = 0 })
			hero.dash = { ability = "attack", dir = { x = 1, y = 0 }, ticksLeft = 5, bouncesLeft = 0, hitIds = {} }
			expect(S.predictMovement(world, hero, { { x = 1, y = 0 } })).toBeNull()
		end)
	end)

	describe("shot prediction", function()
		local function aimRight()
			return { move = { x = 0, y = 0 }, aim = { x = 1, y = 0 }, attack = true, super = false }
		end

		it("fires the same projectiles the simulation fires, without touching the world", function()
			for _, character in { "carrot-sniper", "corn-popper", "broccoli-tank", "et-abductor" } do
				local world = S.createWorld({ layout = S.HORTA_ARENA, seed = 9 })
				local hero = S.spawnHero(world, character, "blue", { x = -10, y = -14 })
				local before = S.deepCopy(world)
				local ghosts = S.predictShot(world, hero, aimRight(), -1000)
				expect(world).toEqual(before)
				expect(#ghosts).toBeGreaterThan(0)
				expect(S.every(ghosts, function(g)
					return g.id < 0 and g.ownerId == hero.id
				end)).toBe(true)

				S.setHeroInput(world, hero.id, aimRight())
				S.step(world)
				local real = S.filter(world.projectiles, function(p)
					return p.ownerId == hero.id
				end)
				expect(S.map(real, function(p)
					return p.kind
				end)).toEqual(S.map(ghosts, function(g)
					return g.kind
				end))
				-- Same direction and speed (the real ones already moved one tick).
				for i, g in ghosts do
					expect(g.vel.x).toBeCloseTo(real[i].vel.x, 6)
					expect(g.vel.y).toBeCloseTo(real[i].vel.y, 6)
				end
			end
		end)

		it("predicts nothing for melee attacks, supers, or without the attack button", function()
			local world = S.createWorld({ layout = S.HORTA_ARENA })
			local tomato = S.spawnHero(world, "tomato-kamikaze", "blue", { x = 0, y = 0 })
			local carrot = S.spawnHero(world, "carrot-sniper", "blue", { x = 4, y = 0 })
			expect(S.predictShot(world, tomato, aimRight(), -1)).toEqual({})
			local withSuper = aimRight()
			withSuper.super = true
			expect(S.predictShot(world, carrot, withSuper, -1)).toEqual({})
			local noAttack = aimRight()
			noAttack.attack = false
			expect(S.predictShot(world, carrot, noAttack, -1)).toEqual({})
		end)

		it("ghost shots fly to the end of their range or stop on an enemy", function()
			local world = S.createWorld({ layout = S.HORTA_ARENA })
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = -10, y = -14 })
			local free = S.predictShot(world, hero, aimRight(), -1)
			local flying = S.advancePredictedShots(world, free, 5)
			expect(flying).toHaveLength(1)
			expect(flying[1].pos.x).toBeGreaterThan(free[1].pos.x)
			expect(free[1].traveled).toBe(0) -- the input array is not changed
			flying = S.advancePredictedShots(world, flying, 200)
			expect(flying).toHaveLength(0)

			S.spawnHero(world, "broccoli-tank", "red", { x = -7, y = -14 })
			local blocked = S.advancePredictedShots(world, S.predictShot(world, hero, aimRight(), -1), 6)
			expect(blocked).toHaveLength(0)
		end)
	end)
end
