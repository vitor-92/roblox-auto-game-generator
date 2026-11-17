-- Port of packages/sim/src/match.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run

	local TICK_RATE = S.TICK_RATE
	local foodFight = S.MODES["food-fight"]

	local function input(move, aim, attack, super)
		return { move = move, aim = aim, attack = attack, super = super }
	end

	-- Knocks out `hero` directly, as if an enemy had hit it.
	local function knockOut(world, hero, killer)
		hero.hp = 1
		-- A point-blank carrot shot finishes it.
		hero.pos = { x = killer.pos.x + 2, y = killer.pos.y }
		killer.input = input({ x = 0, y = 0 }, { x = 1, y = 0 }, true, false)
		killer.ammo = 3
		killer.attackCooldownTicks = 0
		local i = 0
		while i < 10 and hero.alive do
			S.step(world)
			i += 1
		end
		killer.input = input({ x = 0, y = 0 }, { x = 0, y = 0 }, false, false)
	end

	local function duelWorld()
		local world = S.createWorld({ mode = "food-fight" })
		local blue = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 5 })
		local red = S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = -5 })
		return world, blue, red
	end

	describe("food fight scoring", function()
		it("each knockout scores for the other team", function()
			local world, blue, red = duelWorld()
			knockOut(world, red, blue)
			expect(world.match.score).toEqual({ blue = 1, red = 0 })
		end)

		it("self-inflicted knockouts still score for the other team", function()
			local world = S.createWorld({ mode = "food-fight" })
			local corn = S.spawnHero(world, "corn-popper", "blue", { x = 0, y = 0 })
			S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = -15 })
			corn.hp = 10
			corn.heat = 0.99
			corn.input = input({ x = 0, y = 0 }, { x = 1, y = 0 }, true, false)
			S.step(world)
			expect(corn.alive).toBe(false)
			expect(world.match.score.red).toBe(1)
		end)

		it("respawns faster than free play", function()
			local world, blue, red = duelWorld()
			knockOut(world, red, blue)
			expect(red.respawnTicks).toBeLessThanOrEqual(foodFight.respawnSeconds * TICK_RATE)
		end)

		it("reaching the target score ends the match and freezes the world", function()
			local world, blue, red = duelWorld()
			world.match.score.blue = foodFight.targetScore - 1
			local events = {}
			knockOut(world, red, blue)
			expect(world.match.phase).toBe("ended")
			expect(world.match.winner).toBe("blue")
			local pos = table.clone(blue.pos)
			blue.input = input({ x = 1, y = 0 }, { x = 0, y = 0 }, false, false)
			for _, e in run(world, 10) do
				table.insert(events, e.type)
			end
			expect(blue.pos).toEqual(pos)
			expect(events).toHaveLength(0)
		end)

		it("time out: the team ahead wins", function()
			local world = duelWorld()
			world.match.score.red = 3
			world.match.ticksLeft = 2
			local events = run(world, 3)
			expect(S.some(events, function(e)
				return e.type == "match-end" and e.winner == "red"
			end)).toBe(true)
		end)

		it("time out on a tie goes to overtime, where the next knockout wins", function()
			local world, blue, red = duelWorld()
			world.match.ticksLeft = 1
			local events = run(world, 2)
			expect(S.some(events, function(e)
				return e.type == "overtime"
			end)).toBe(true)
			expect(world.match.phase).toBe("overtime")
			knockOut(world, blue, red)
			expect(world.match.winner).toBe("red")
		end)

		it("overtime without knockouts ends in a draw", function()
			local world = duelWorld()
			world.match.ticksLeft = 1
			run(world, 2)
			run(world, foodFight.overtimeSeconds * TICK_RATE + 1)
			expect(world.match.winner).toBe("draw")
		end)
	end)

	describe("arena obstacles", function()
		local function arenaWorld()
			return S.createWorld({ layout = S.HORTA_ARENA })
		end
		local crate = S.find(S.HORTA_ARENA.obstacles, function(o)
			return o.kind == "crate" and o.x == 0 and o.y > 0
		end)

		it("heroes cannot walk through obstacles", function()
			local world = arenaWorld()
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = crate.y + 3 })
			hero.input.move = { x = 0, y = -1 }
			run(world, TICK_RATE * 2)
			expect(hero.pos.y).toBeGreaterThanOrEqual(crate.y + crate.h / 2 + hero.radius - 1e-6)
		end)

		it("straight shots are blocked by obstacles", function()
			local world = arenaWorld()
			local shooter = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = crate.y + 3 })
			local target = S.spawnHero(world, "broccoli-tank", "red", { x = 0, y = crate.y - 3 })
			shooter.input = input({ x = 0, y = 0 }, { x = 0, y = -1 }, true, false)
			run(world, 1)
			shooter.input.attack = false
			run(world, TICK_RATE)
			expect(target.hp).toBe(target.maxHp)
		end)

		it("lobbed shots fly over obstacles", function()
			local world = arenaWorld()
			local tank = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = crate.y + 1.6 })
			local target = S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = crate.y - 1.6 })
			tank.input = input({ x = 0, y = 0 }, { x = 0, y = -3.2 }, true, false)
			run(world, 1)
			tank.input.attack = false
			run(world, TICK_RATE)
			expect(target.hp).toBeLessThan(target.maxHp)
		end)

		it("bouncing shots ricochet off obstacles", function()
			local world = arenaWorld()
			local shooter = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = crate.y + 3 })
			shooter.superCharge = 1
			shooter.input = input({ x = 0, y = 0 }, { x = 0, y = -1 }, false, true)
			run(world, 1)
			shooter.input.super = false
			run(world, 8)
			local middle = S.find(world.projectiles, function(p)
				return p.kind == "carrot-slice" and math.abs(p.vel.x) < 1
			end)
			expect(middle).toBeDefined()
			expect(middle.vel.y).toBeGreaterThan(0)
		end)
	end)

	describe("bushes", function()
		local bush = S.HORTA_ARENA.bushes[1]

		local function bushWorld()
			local world = S.createWorld({ layout = S.HORTA_ARENA })
			local hider = S.spawnHero(world, "carrot-sniper", "red", { x = bush.pos.x, y = bush.pos.y })
			local seeker = S.spawnHero(world, "carrot-sniper", "blue", { x = bush.pos.x + 6, y = bush.pos.y })
			return world, hider, seeker
		end

		it("enemies cannot auto-aim at a hero hiding in a bush", function()
			local world, hider, seeker = bushWorld()
			seeker.input = input({ x = 0, y = 0 }, { x = 0, y = 0 }, true, false)
			run(world, 1)
			seeker.input.attack = false
			run(world, TICK_RATE)
			expect(hider.hp).toBe(hider.maxHp)
		end)

		it("attacking from a bush reveals you", function()
			local world, hider, seeker = bushWorld()
			hider.input = input({ x = 0, y = 0 }, { x = 0, y = 1 }, true, false)
			run(world, 1)
			hider.input.attack = false
			seeker.input = input({ x = 0, y = 0 }, { x = 0, y = 0 }, true, false)
			run(world, 1)
			seeker.input.attack = false
			run(world, TICK_RATE)
			expect(hider.hp).toBeLessThan(hider.maxHp)
		end)

		it("enemies standing close can see into the bush", function()
			local world, hider, seeker = bushWorld()
			seeker.pos = { x = bush.pos.x + 2, y = bush.pos.y }
			seeker.input = input({ x = 0, y = 0 }, { x = 0, y = 0 }, true, false)
			run(world, 1)
			seeker.input.attack = false
			run(world, TICK_RATE)
			expect(hider.hp).toBeLessThan(hider.maxHp)
		end)
	end)

	describe("full arena match with bots", function()
		it("a bot match on the standard arena ends with a winner or a draw", function()
			local world = S.createWorld({ seed = 11, layout = S.HORTA_ARENA, mode = "food-fight" })
			local blue = { "carrot-sniper", "broccoli-tank", "tomato-kamikaze" }
			local red = { "corn-popper", "et-abductor", "blender-bot" }
			for i, c in blue do
				S.spawnHero(world, c, "blue", S.HORTA_ARENA.spawns.blue[i], { bot = true })
			end
			for i, c in red do
				S.spawnHero(world, c, "red", S.HORTA_ARENA.spawns.red[i], { bot = true })
			end
			-- `while (phase !== 'ended' && ticks++ < limit) step(world)`
			local ticks = 0
			local limit = (foodFight.durationSeconds + 40) * TICK_RATE
			while world.match.phase ~= "ended" do
				local ok = ticks < limit
				ticks += 1
				if not ok then
					break
				end
				S.step(world)
			end
			expect(world.match.phase).toBe("ended")
			local b, r = world.match.score.blue, world.match.score.red
			expect(b + r).toBeGreaterThan(5)
		end)
	end)
end
