-- Port of packages/sim/src/objective.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run

	local TICK_RATE = S.TICK_RATE

	local function modeWorld(mode, seed)
		return S.createWorld({ seed = seed or 1, layout = S.layoutFor(mode), mode = mode })
	end

	local function objectiveOf(world, kind)
		if not world.objective or world.objective.kind ~= kind then
			error("not a " .. kind .. " world")
		end
		return world.objective
	end
	local function hillOf(world)
		return objectiveOf(world, "hill")
	end
	local function compostOf(world)
		return objectiveOf(world, "compost")
	end
	local function melonOf(world)
		return objectiveOf(world, "melon")
	end

	-- Stand-in for JSON.stringify(world): a deterministic dump with sorted keys.
	local function serialize(v, out, path)
		path = path or {}
		local ty = type(v)
		if ty == "number" then
			table.insert(out, string.format("%.17g", v))
		elseif ty == "table" then
			if path[v] then
				error("cyclic world (JSON.stringify would throw)")
			end
			path[v] = true
			local keys = {}
			for k in v do
				table.insert(keys, k)
			end
			table.sort(keys, function(a, b)
				return tostring(a) < tostring(b)
			end)
			table.insert(out, "{")
			for _, k in keys do
				table.insert(out, tostring(k) .. "=")
				serialize(v[k], out, path)
				table.insert(out, ",")
			end
			table.insert(out, "}")
			path[v] = nil
		elseif ty ~= "function" then
			table.insert(out, tostring(v))
		end
		return out
	end
	local function stringify(v)
		return table.concat(serialize(v, {}))
	end

	describe("modes", function()
		it("every mode has its own map and the right objective", function()
			expect(modeWorld("food-fight").objective).toBeNull()
			expect(modeWorld("hill").objective.kind).toBe("hill")
			expect(modeWorld("compost").objective.kind).toBe("compost")
			expect(modeWorld("melon").objective.kind).toBe("melon")
			local layouts = {}
			local size = 0
			for _, m in S.MODE_IDS do
				local layout = S.MODES[m].layout
				if not layouts[layout] then
					layouts[layout] = true
					size += 1
				end
			end
			expect(size).toBe(#S.MODE_IDS)
		end)

		it("objective modes do not score knockouts", function()
			local world = modeWorld("hill")
			local a = S.spawnHero(world, "carrot-sniper", "blue", { x = 10, y = 10 })
			local b = S.spawnHero(world, "carrot-sniper", "red", { x = -10, y = -10 })
			S.dealDamage(world, b, 99999, a.id, true, "carrot-shot")
			S.step(world)
			expect(world.match.score).toEqual({ blue = 0, red = 0 })
		end)

		it("bot matches in every mode end with a result", function()
			for _, mode in S.MODE_IDS do
				local layout = S.layoutFor(mode)
				local world = S.createWorld({ seed = 5, layout = layout, mode = mode })
				for i = 1, 3 do
					S.spawnHero(world, S.CHARACTER_IDS[i], "blue", layout.spawns.blue[i], { bot = true })
					S.spawnHero(world, S.CHARACTER_IDS[i + 3], "red", layout.spawns.red[i], { bot = true })
				end
				local limit = (S.MODES[mode].durationSeconds + S.MODES[mode].overtimeSeconds + 1) * TICK_RATE
				run(world, limit)
				expect(world.match.phase).toBe("ended")
				if S.MODES[mode].freeForAll then
					-- Free-for-all: a single hero wins.
					expect(world.match.winnerHeroId)["not"].toBeNull()
				else
					-- Bots actually play the objective: somebody scores.
					expect(world.match.score.blue + world.match.score.red).toBeGreaterThan(0)
				end
			end
		end)
	end)

	describe("Rei da Horta", function()
		it("a team alone on the zone fills its bar; one second of control is one point", function()
			local world = modeWorld("hill")
			local hill = hillOf(world)
			S.spawnHero(world, "broccoli-tank", "blue", hill.zone.pos)
			S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = -15 })
			run(world, TICK_RATE * 2)
			expect(hill.holder).toBe("blue")
			expect(world.match.score).toEqual({ blue = 2, red = 0 })
		end)

		it("a contested zone freezes both bars", function()
			local world = modeWorld("hill")
			local hill = hillOf(world)
			S.spawnHero(world, "broccoli-tank", "blue", { x = hill.zone.pos.x - 1, y = hill.zone.pos.y })
			S.spawnHero(world, "broccoli-tank", "red", { x = hill.zone.pos.x + 1, y = hill.zone.pos.y })
			run(world, TICK_RATE * 3)
			expect(hill.contested).toBe(true)
			expect(hill.progress).toEqual({ blue = 0, red = 0 })
		end)

		it("holding the zone for the target time wins", function()
			local world = modeWorld("hill")
			local hill = hillOf(world)
			S.spawnHero(world, "broccoli-tank", "red", hill.zone.pos)
			run(world, S.MODES.hill.targetScore * TICK_RATE + 2)
			expect(world.match.winner).toBe("red")
		end)
	end)

	describe("Caça ao Adubo", function()
		it("bags appear in the middle over time, up to a limit", function()
			local world = modeWorld("compost")
			local compost = compostOf(world)
			run(world, 2)
			expect(compost.bags).toHaveLength(1)
			run(world, S.round(S.BAG_SPAWN_SECONDS * TICK_RATE * (S.MAX_BAGS_ON_GROUND + 3)))
			expect(compost.bags).toHaveLength(S.MAX_BAGS_ON_GROUND)
			for _, bag in compost.bags do
				expect(S.hypot(bag.pos.x - compost.spawn.pos.x, bag.pos.y - compost.spawn.pos.y)).toBeLessThanOrEqual(
					compost.spawn.radius + 1
				)
			end
		end)

		it("walking over bags picks them up; reaching your bin delivers them for points", function()
			local world = modeWorld("compost")
			local compost = compostOf(world)
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 8, y = 0 })
			compost.spawnTicks = 9999
			table.insert(compost.bags, { id = 900, pos = { x = 8, y = 0 } })
			table.insert(compost.bags, { id = 901, pos = { x = 8.3, y = 0.2 } })
			S.step(world)
			expect(hero.carrying).toBe(2)
			expect(compost.bags).toHaveLength(0)

			-- The enemy bin does nothing.
			hero.pos = table.clone(compost.bins.red.pos)
			S.step(world)
			expect(hero.carrying).toBe(2)

			hero.pos = table.clone(compost.bins.blue.pos)
			local events = run(world, 1)
			expect(hero.carrying).toBe(0)
			expect(world.match.score.blue).toBe(2)
			expect(S.some(events, function(e)
				return e.type == "deliver" and e.count == 2
			end)).toBe(true)
		end)

		it("a knocked-out carrier drops every bag where they fell", function()
			local world = modeWorld("compost")
			local compost = compostOf(world)
			compost.spawnTicks = 9999
			local carrier = S.spawnHero(world, "carrot-sniper", "blue", { x = 6, y = 3 })
			local killer = S.spawnHero(world, "carrot-sniper", "red", { x = -6, y = -3 })
			carrier.carrying = 3
			S.dealDamage(world, carrier, 99999, killer.id, true, "carrot-shot")
			expect(carrier.carrying).toBe(0)
			expect(compost.bags).toHaveLength(3)
			for _, bag in compost.bags do
				expect(S.hypot(bag.pos.x - 6, bag.pos.y - 3)).toBeLessThan(2)
			end
		end)

		it("delivering the target number of bags wins", function()
			local world = modeWorld("compost")
			local compost = compostOf(world)
			local hero = S.spawnHero(world, "carrot-sniper", "red", compost.bins.red.pos)
			hero.carrying = S.MODES.compost.targetScore
			S.step(world)
			expect(world.match.winner).toBe("red")
		end)
	end)

	describe("Melancia de Futebol", function()
		it("walking into the melon dribbles it forward", function()
			local world = modeWorld("melon")
			local ball = melonOf(world).ball
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 2 })
			for _ = 1, TICK_RATE do
				S.setHeroInput(world, hero.id, { move = { x = 0, y = -1 } })
				S.step(world)
			end
			expect(ball.pos.y).toBeLessThan(-1)
		end)

		it("shots, swings and explosions knock the melon away from the attacker", function()
			local world = modeWorld("melon")
			local ball = melonOf(world).ball
			local shooter = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 5 })
			S.setHeroInput(world, shooter.id, { aim = { x = 0, y = -1 }, attack = true })
			run(world, 10)
			expect(ball.vel.y).toBeLessThan(-3)

			local world2 = modeWorld("melon")
			local ball2 = melonOf(world2).ball
			local brawler = S.spawnHero(world2, "blender-bot", "red", { x = -1.6, y = 0 })
			S.setHeroInput(world2, brawler.id, { aim = { x = 1, y = 0 }, attack = true })
			S.step(world2)
			expect(ball2.vel.x).toBeGreaterThan(3)
		end)

		it("crossing the end line inside the goal mouth scores and resets for a kickoff", function()
			local world = modeWorld("melon")
			local melon = melonOf(world)
			local red = S.spawnHero(world, "carrot-sniper", "red", { x = 5, y = 3 })
			red.pos = { x = 5, y = 3 }
			melon.ball.pos = { x = 0, y = world.arena.height / 2 - 1 }
			melon.ball.vel = { x = 0, y = 10 }
			local events = run(world, 5)
			-- Blue defends +y, so red scores.
			expect(S.some(events, function(e)
				return e.type == "goal" and e.team == "red"
			end)).toBe(true)
			expect(world.match.score).toEqual({ blue = 0, red = 1 })
			expect(melon.ball.pos).toEqual({ x = 0, y = 0 })
			expect(red.pos).toEqual(red.spawn)
			-- Frozen during the kickoff.
			melon.ball.vel = { x = 5, y = 0 }
			S.step(world)
			expect(melon.ball.pos).toEqual({ x = 0, y = 0 })
			run(world, S.round(S.KICKOFF_SECONDS * TICK_RATE))
			expect(melon.kickoffTicks).toBe(0)
		end)

		it("overtime with no golden goal: the team with the melon in the other half wins", function()
			local function play(ballY)
				local world = modeWorld("melon")
				S.spawnHero(world, "carrot-sniper", "blue", { x = 10, y = 15 })
				S.spawnHero(world, "carrot-sniper", "red", { x = -10, y = -15 })
				world.match.ticksLeft = 1
				run(world, 2)
				expect(world.match.phase).toBe("overtime")
				melonOf(world).ball.pos.y = ballY
				run(world, S.MODES.melon.overtimeSeconds * TICK_RATE + 1)
				expect(world.match.phase).toBe("ended")
				return world.match.winner
			end
			-- Blue defends +y: the melon at -y is in red's half, so blue was the one attacking.
			expect(play(-5)).toBe("blue")
			expect(play(5)).toBe("red")
			-- Still on the center spot: nobody attacked, a draw after all.
			expect(play(0)).toBe("draw")
		end)

		it("a golden goal still ends overtime at once", function()
			local world = modeWorld("melon")
			S.spawnHero(world, "carrot-sniper", "blue", { x = 10, y = 15 })
			S.spawnHero(world, "carrot-sniper", "red", { x = -10, y = -15 })
			world.match.ticksLeft = 1
			run(world, 2)
			local ball = melonOf(world).ball
			ball.pos = { x = 0, y = -world.arena.height / 2 + 1 }
			ball.vel = { x = 0, y = -10 }
			run(world, TICK_RATE)
			expect(world.match.winner).toBe("blue")
			expect(world.match.score).toEqual({ blue = 1, red = 0 })
		end)

		it("outside the goal mouth the end line is a wall", function()
			local world = modeWorld("melon")
			local melon = melonOf(world)
			melon.ball.pos = { x = melon.goalHalfWidth + 2, y = world.arena.height / 2 - 1 }
			melon.ball.vel = { x = 0, y = 10 }
			run(world, 10)
			expect(world.match.score).toEqual({ blue = 0, red = 0 })
			expect(melon.ball.vel.y).toBeLessThan(0)
		end)

		it("is deterministic", function()
			local function simulate()
				local layout = S.layoutFor("melon")
				local world = S.createWorld({ seed = 9, layout = layout, mode = "melon" })
				for i = 1, 3 do
					-- TS: CHARACTER_IDS[i] / CHARACTER_IDS[5 - i] with i = 0..2 (0-based).
					S.spawnHero(world, S.CHARACTER_IDS[i], "blue", layout.spawns.blue[i], { bot = true })
					S.spawnHero(world, S.CHARACTER_IDS[7 - i], "red", layout.spawns.red[i], { bot = true })
				end
				run(world, TICK_RATE * 20)
				return stringify(world)
			end
			expect(simulate()).toBe(simulate())
		end)
	end)
end
