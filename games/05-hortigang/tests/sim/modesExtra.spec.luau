-- Port of packages/sim/src/modes-extra.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect
	local H = require("../lib/simtest")(S)
	local run = H.run

	local TICK_RATE = S.TICK_RATE

	local function modeWorld(mode, seed)
		return S.createWorld({ seed = seed or 1, layout = S.layoutFor(mode), mode = mode })
	end

	local function potatoOf(world)
		if not world.objective or world.objective.kind ~= "potato" then
			error("not a potato world")
		end
		return world.objective
	end
	local function saladOf(world)
		if not world.objective or world.objective.kind ~= "salad" then
			error("not a salad world")
		end
		return world.objective
	end

	describe("Batata Quente", function()
		it("a potato lands on someone after a few seconds", function()
			local world = modeWorld("potato")
			S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 10 })
			S.spawnHero(world, "broccoli-tank", "red", { x = 0, y = -10 })
			run(world, S.round(S.POTATO_ASSIGN_SECONDS * TICK_RATE))
			expect(potatoOf(world).holderId)["not"].toBeNull()
		end)

		it("hitting an enemy passes it; the new holder cannot pass it straight back", function()
			local world = modeWorld("potato")
			local potato = potatoOf(world)
			local a = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 3 })
			local b = S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = -3 })
			potato.holderId = a.id
			potato.fuseTicks = 600
			S.dealDamage(world, b, 100, a.id, true, "carrot-shot")
			expect(potato.holderId).toBe(b.id)
			S.dealDamage(world, a, 100, b.id, true, "carrot-shot")
			expect(potato.holderId).toBe(b.id)
		end)

		it("teammates cannot pass it to each other", function()
			local world = modeWorld("potato")
			local potato = potatoOf(world)
			local a = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 3 })
			local mate = S.spawnHero(world, "carrot-sniper", "blue", { x = 2, y = 3 })
			potato.holderId = a.id
			S.dealDamage(world, mate, 100, a.id, true, "carrot-shot")
			expect(potato.holderId).toBe(a.id)
		end)

		it("it explodes on the holder: they are knocked out, the blast hurts everyone near, the other team scores", function()
			local world = modeWorld("potato")
			local potato = potatoOf(world)
			local holder = S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 3 })
			local mate = S.spawnHero(world, "broccoli-tank", "blue", { x = 1.5, y = 3 })
			local far = S.spawnHero(world, "broccoli-tank", "red", { x = 0, y = -12 })
			potato.holderId = holder.id
			potato.fuseTicks = 2
			local events = run(world, 2)
			expect(S.some(events, function(e)
				return e.type == "potato-boom"
			end)).toBe(true)
			expect(holder.alive).toBe(false)
			expect(mate.hp).toBeLessThan(mate.maxHp)
			expect(far.hp).toBe(far.maxHp)
			expect(potato.explosions).toEqual({ blue = 1, red = 0 })
			expect(world.match.score).toEqual({ blue = 0, red = 1 })
			expect(potato.holderId).toBeNull()
		end)

		it("the fuse is 20 seconds", function()
			local world = modeWorld("potato")
			S.spawnHero(world, "broccoli-tank", "blue", { x = 0, y = 10 })
			local events = run(world, S.round((S.POTATO_ASSIGN_SECONDS + S.POTATO_FUSE_SECONDS) * TICK_RATE) + 2)
			expect(S.filter(events, function(e)
				return e.type == "potato-boom"
			end)).toHaveLength(1)
		end)

		it("a knocked-out holder hands it to the closest hero", function()
			local world = modeWorld("potato")
			local potato = potatoOf(world)
			local holder = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 3 })
			local near = S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = 1 })
			S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = -10 })
			potato.holderId = holder.id
			potato.passLockTicks = 999
			S.dealDamage(world, holder, 99999, near.id, true, "carrot-shot")
			expect(potato.holderId).toBe(near.id)
		end)
	end)

	describe("Salada Mista", function()
		it("everyone is an enemy of everyone, even on the same color", function()
			local world = modeWorld("salad")
			local a = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			local b = S.spawnHero(world, "carrot-sniper", "blue", { x = 3, y = 0 })
			expect(a.side)["not"].toBe(b.side)
			S.setHeroInput(world, a.id, { aim = { x = 1, y = 0 }, attack = true })
			run(world, 10)
			expect(b.hp).toBeLessThan(b.maxHp)
			expect(S.isHiddenFrom(world, b, a.side)).toBe(false)
		end)

		it("nobody comes back, and the last one standing wins", function()
			local world = modeWorld("salad")
			local heroes = {}
			for i = 0, 2 do
				table.insert(heroes, S.spawnHero(world, "carrot-sniper", if i % 2 == 1 then "red" else "blue", { x = i * 3 - 3, y = 0 }))
			end
			S.dealDamage(world, heroes[1], 99999, heroes[3].id, true, "carrot-shot")
			run(world, TICK_RATE * 10)
			expect(heroes[1].alive).toBe(false)
			expect(world.match.phase)["not"].toBe("ended")
			S.dealDamage(world, heroes[2], 99999, heroes[3].id, true, "carrot-shot")
			S.step(world)
			expect(world.match.phase).toBe("ended")
			expect(world.match.winnerHeroId).toBe(heroes[3].id)
		end)

		it("the tractor shrinks the field and hurts whoever is outside", function()
			local world = modeWorld("salad")
			local salad = saladOf(world)
			local center = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0.5 })
			local edge = S.spawnHero(world, "broccoli-tank", "red", { x = 13, y = 17 })
			local start = salad.plow.radius
			run(world, S.round((S.SALAD_PLOW_DELAY_SECONDS + 30) * TICK_RATE))
			expect(salad.plow.radius).toBeLessThan(start)
			expect(edge.hp).toBeLessThan(edge.maxHp * 0.5)
			expect(center.hp).toBe(center.maxHp)
		end)
	end)

	describe("Colheita", function()
		local function units(world, kind, team)
			return S.filter(world.heroes, function(h)
				return h.character == kind and (not team or h.team == team)
			end)
		end

		it("starts with a Horta Mãe and two scarecrows per team, then minion waves march", function()
			local world = modeWorld("harvest")
			expect(units(world, "mother-plant")).toHaveLength(2)
			expect(units(world, "scarecrow", "blue")).toHaveLength(2)
			expect(units(world, "mother-plant", "red")[1].maxHp).toBe(S.MOTHER_PLANT_HP)
			run(world, S.round(S.FIRST_WAVE_SECONDS * TICK_RATE))
			local sprouts = units(world, "sprout", "blue")
			expect(sprouts).toHaveLength(S.SPROUTS_PER_LANE * 2)
			local startY = sprouts[1].pos.y
			run(world, TICK_RATE * 3)
			-- Blue minions walk toward the red base (-y).
			expect(sprouts[1].pos.y).toBeLessThan(startY - 3)
		end)

		it("structures never move, heal or come back", function()
			local world = modeWorld("harvest")
			local tower = units(world, "scarecrow", "red")[1]
			local at = table.clone(tower.pos)
			local brute = S.spawnHero(world, "broccoli-tank", "blue", { x = tower.pos.x, y = tower.pos.y + 1 })
			S.dealDamage(world, tower, 1000, brute.id, true, "broccoli-floret")
			run(world, TICK_RATE * 6)
			expect(tower.pos).toEqual(at)
			expect(tower.hp).toBe(tower.maxHp - 1000)
			expect(S.CHARACTERS.scarecrow.unit and S.CHARACTERS.scarecrow.unit.static).toBe(true)
		end)

		it("the base is shielded until both of its scarecrows fall; base damage is the score; destroying it wins", function()
			local world = modeWorld("harvest")
			local base = units(world, "mother-plant", "red")[1]
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			S.dealDamage(world, base, 500, hero.id, true, "carrot-shot")
			expect(base.hp).toBe(base.maxHp)
			for _, tower in units(world, "scarecrow", "red") do
				S.dealDamage(world, tower, 99999, hero.id, true, "carrot-shot")
			end
			S.dealDamage(world, base, 500, hero.id, true, "carrot-shot")
			expect(base.hp).toBe(base.maxHp - 500)
			expect(world.match.score.blue).toBe(500)
			S.dealDamage(world, base, 99999, hero.id, true, "carrot-shot")
			expect(world.match.winner).toBe("blue")
			expect(world.match.score.blue).toBe(S.MOTHER_PLANT_HP)
		end)

		it("scarecrows shoot intruders, minions first", function()
			local world = modeWorld("harvest")
			local tower = units(world, "scarecrow", "red")[1]
			local hero = S.spawnHero(world, "broccoli-tank", "blue", { x = tower.pos.x + 4, y = tower.pos.y })
			local sprout = S.spawnHero(world, "sprout", "blue", { x = tower.pos.x, y = tower.pos.y + 4 }, { bot = true })
			run(world, TICK_RATE * 2)
			expect(sprout.hp < sprout.maxHp or not sprout.alive).toBe(true)
			expect(hero.hp).toBe(hero.maxHp)
		end)

		it("dead minions are cleaned up", function()
			local world = modeWorld("harvest")
			run(world, S.round(S.FIRST_WAVE_SECONDS * TICK_RATE))
			local sprout = units(world, "sprout")[1]
			S.dealDamage(world, sprout, 99999, 0, false, "carrot-shot")
			run(world, TICK_RATE)
			expect(S.includes(world.heroes, sprout)).toBe(false)
		end)
	end)

	describe("fixes from review", function()
		it("Batata Quente: a finishing blow keeps the potato with the holder", function()
			local world = modeWorld("potato")
			local potato = potatoOf(world)
			local holder = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 3 })
			local victim = S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = 1 })
			potato.holderId = holder.id
			potato.fuseTicks = 300
			victim.hp = 100
			S.dealDamage(world, victim, 500, holder.id, true, "carrot-shot")
			expect(victim.alive).toBe(false)
			expect(potato.holderId).toBe(holder.id)
		end)

		it("Batata Quente: hiding in sauce form does not survive the blast", function()
			local world = modeWorld("potato")
			local potato = potatoOf(world)
			local holder = S.spawnHero(world, "tomato-kamikaze", "blue", { x = 0, y = 3 })
			potato.holderId = holder.id
			potato.fuseTicks = 1
			holder.form = "sauce"
			holder.formTicks = 200
			run(world, 2)
			expect(holder.alive).toBe(false)
		end)

		it("Colheita: bots and auto-aim ignore a shielded Horta Mãe", function()
			local world = modeWorld("harvest")
			local base = S.find(world.heroes, function(h)
				return h.character == "mother-plant" and h.team == "red"
			end)
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = base.pos.x + 3.5, y = base.pos.y })
			expect(S.nearestEnemy(world, hero, 5)).toBeUndefined()
		end)

		it("Colheita: in sudden death shields drop, and a tie is broken by structure health", function()
			local world = modeWorld("harvest")
			local match = world.match
			local base = S.find(world.heroes, function(h)
				return h.character == "mother-plant" and h.team == "red"
			end)
			local hero = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			match.phase = "overtime"
			match.ticksLeft = 100
			S.dealDamage(world, base, 300, hero.id, true, "carrot-shot")
			expect(base.hp).toBe(base.maxHp - 300)

			local tied = modeWorld("harvest", 2)
			local tower = S.find(tied.heroes, function(h)
				return h.character == "scarecrow" and h.team == "blue"
			end)
			tower.hp -= 2000
			tied.match.phase = "overtime"
			tied.match.ticksLeft = 1
			S.step(tied)
			expect(tied.match.winner).toBe("red")
		end)
	end)
end
