-- Port of packages/sim/src/bots.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	-- Stand-in for JSON.stringify(world): deterministic dump (sorted keys, full float precision).
	local function dump(v, out)
		local kind = type(v)
		if kind == "number" then
			table.insert(out, string.format("%.17g", v))
		elseif kind == "string" then
			table.insert(out, string.format("%q", v))
		elseif kind == "table" then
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
				dump(v[k], out)
				table.insert(out, ",")
			end
			table.insert(out, "}")
		else
			table.insert(out, tostring(v))
		end
	end
	local function stringify(v)
		local out = {}
		dump(v, out)
		return table.concat(out)
	end

	local function match3v3(seed)
		local world = S.createWorld({ seed = seed })
		S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 18 }, { bot = true })
		S.spawnHero(world, "tomato-kamikaze", "blue", { x = -6, y = 16 }, { bot = true })
		S.spawnHero(world, "corn-popper", "blue", { x = 6, y = 17 }, { bot = true })
		S.spawnHero(world, "broccoli-tank", "red", { x = -4, y = -16 }, { bot = true })
		S.spawnHero(world, "et-abductor", "red", { x = 4, y = -17 }, { bot = true })
		S.spawnHero(world, "blender-bot", "red", { x = 0, y = -18 }, { bot = true })
		return world
	end

	local function countType(events, kind)
		local n = 0
		for _, e in events do
			if e.type == kind then
				n += 1
			end
		end
		return n
	end

	describe("bots", function()
		it("fight each other: shots fired, damage dealt, someone dies within a minute", function()
			local world = match3v3(7)
			local events = {}
			for _ = 1, S.TICK_RATE * 60 do
				S.step(world)
				for _, e in world.events do
					table.insert(events, e)
				end
			end
			expect(countType(events, "fire")).toBeGreaterThan(20)
			expect(countType(events, "hit")).toBeGreaterThan(10)
			expect(countType(events, "death")).toBeGreaterThan(0)
		end)

		it("a full bot match is deterministic for the same seed", function()
			local function simulate(seed)
				local world = match3v3(seed)
				for _ = 1, S.TICK_RATE * 30 do
					S.step(world)
				end
				return stringify(world)
			end
			expect(simulate(3)).toBe(simulate(3))
			expect(simulate(3))["not"].toBe(simulate(4))
		end)
	end)

	describe("bot difficulty levels", function()
		-- Plays a few mirrored 3v3 matches and returns level A's win rate.
		local function versus(levelA, levelB)
			local lineups = {
				{
					{ "carrot-sniper", "broccoli-tank", "tomato-kamikaze" },
					{ "corn-popper", "et-abductor", "blender-bot" },
				},
				{
					{ "carrot-sniper", "corn-popper", "blender-bot" },
					{ "broccoli-tank", "tomato-kamikaze", "et-abductor" },
				},
			}
			local wins = 0
			local games = 0
			for _, lineup in lineups do
				local teamX, teamY = lineup[1], lineup[2]
				for _, aIsBlue in { true, false } do
					local world = S.createWorld({ seed = 17 + games, layout = S.HORTA_ARENA, mode = "food-fight" })
					for i, id in teamX do
						S.spawnHero(
							world,
							id,
							"blue",
							S.HORTA_ARENA.spawns.blue[i],
							{ bot = true, botLevel = if aIsBlue then levelA else levelB }
						)
					end
					for i, id in teamY do
						S.spawnHero(
							world,
							id,
							"red",
							S.HORTA_ARENA.spawns.red[i],
							{ bot = true, botLevel = if aIsBlue then levelB else levelA }
						)
					end
					local tick = 0
					while tick < 200 * S.TICK_RATE and world.match.phase ~= "ended" do
						S.step(world)
						tick += 1
					end
					if world.match.winner == (if aIsBlue then "blue" else "red") then
						wins += 1
					end
					games += 1
				end
			end
			return wins / games
		end

		it("harder bots beat easier ones", function()
			expect(versus("medium", "easy")).toBeGreaterThanOrEqual(0.75)
			expect(versus("hard", "medium")).toBeGreaterThanOrEqual(0.75)
		end)

		it("hard bots sidestep a shot that is about to hit them", function()
			local function run(botLevel)
				local world = S.createWorld()
				local target = S.spawnHero(world, "broccoli-tank", "red", { x = 0, y = -2 }, { bot = true, botLevel = botLevel })
				local shooter = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 6 })
				shooter.input = { move = { x = 0, y = 0 }, aim = { x = 0, y = -1 }, attack = true, super = false }
				S.step(world)
				shooter.input = { move = { x = 0, y = 0 }, aim = { x = 0, y = 0 }, attack = false, super = false }
				for _ = 1, S.TICK_RATE do
					S.step(world)
				end
				return target.maxHp - target.hp
			end
			expect(run("hard")).toBeLessThan(run("medium"))
		end)
	end)

	describe("bot footwork and judgement", function()
		-- A bot at the origin facing one enemy straight "down" (-y), `dist` away. Returns how much of its move goes toward the enemy.
		local function toward(character, enemy, dist, setup)
			local world = S.createWorld()
			local bot = S.spawnHero(world, character, "blue", { x = 0, y = 0 }, { bot = true })
			S.spawnHero(world, enemy, "red", { x = 0, y = -dist })
			if setup then
				setup(world, bot)
			end
			return -S.computeBotInput(world, bot).move.y
		end
		local function hurt(_world, bot)
			bot.hp = bot.maxHp * 0.2
		end

		it("never asks to walk faster than a stick pushed all the way", function()
			local world = S.createWorld({ seed = 11, layout = S.HORTA_ARENA, mode = "food-fight" })
			for i, id in { "carrot-sniper", "tomato-kamikaze", "garlic-healer" } do
				S.spawnHero(world, id, "blue", S.HORTA_ARENA.spawns.blue[i], { bot = true })
			end
			for i, id in { "vacuum-bot", "onion-ninja", "et-scientist" } do
				S.spawnHero(world, id, "red", S.HORTA_ARENA.spawns.red[i], { bot = true })
			end
			local longest = 0
			for _ = 1, S.TICK_RATE * 20 do
				S.step(world)
				for _, hero in world.heroes do
					longest = math.max(longest, S.hypot(hero.input.move.x, hero.input.move.y))
				end
			end
			expect(longest).toBeGreaterThan(0.9)
			expect(longest).toBeLessThanOrEqual(1 + 1e-9)
		end)

		it("a melee bot closing in runs almost straight at its target; a shooter weaves on the way", function()
			expect(toward("tomato-kamikaze", "broccoli-tank", 12)).toBeGreaterThan(0.95)
			local shooter = toward("carrot-sniper", "broccoli-tank", 14)
			expect(shooter).toBeGreaterThan(0.5)
			expect(shooter).toBeLessThan(0.9)
		end)

		it("a hurt bot alone does not run from an enemy that outranges it and would keep hitting it", function()
			-- The Aspirador is slower than the ET Cientista and reaches 2.8 against 7.5: running is being shot in the back.
			expect(toward("vacuum-bot", "et-scientist", 5, hurt)).toBeGreaterThan(0.5)
			-- Healthy or hurt, it does the same thing: it keeps coming.
			expect(toward("vacuum-bot", "et-scientist", 5)).toBeGreaterThan(0.5)
			-- With a teammate close enough to cover it, it does back off to heal.
			local covered = toward("vacuum-bot", "et-scientist", 5, function(world, bot)
				hurt(world, bot)
				S.spawnHero(world, "carrot-sniper", "blue", { x = 3, y = 4 })
			end)
			expect(covered).toBeLessThan(-0.5)
		end)

		it("a hurt bot still runs when it outranges the enemy or can be out of its reach in a moment", function()
			-- The Cenoura outranges the Tomate: backing off is just kiting.
			expect(toward("carrot-sniper", "tomato-kamikaze", 4, hurt)).toBeLessThan(-0.5)
			-- The Cebola is much faster than the Brócolis and almost out of its 3.5 already.
			expect(toward("onion-ninja", "broccoli-tank", 3.2, hurt)).toBeLessThan(-0.5)
			-- From the Torradeira (8.5 of reach) it would be a target for a long while: it fights on.
			expect(toward("onion-ninja", "toaster-bot", 3.2, hurt)).toBeGreaterThan(0.5)
		end)

		it("with nobody in sight, a hurt bot (or a sauce puddle) waits to heal; a healthy one pushes on", function()
			local function idle(character, botLevel, setup)
				local world = S.createWorld()
				local bot = S.spawnHero(world, character, "blue", { x = 0, y = 10 }, { bot = true, botLevel = botLevel })
				setup(bot)
				return S.computeBotInput(world, bot).move
			end
			-- Blue pushes toward -y.
			expect(idle("carrot-sniper", "medium", function() end).y).toBeCloseTo(-1)
			local resting = idle("carrot-sniper", "medium", function(bot)
				bot.hp = bot.maxHp * 0.5
			end)
			expect(S.hypot(resting.x, resting.y)).toBe(0)
			local puddle = idle("tomato-kamikaze", "medium", function(bot)
				bot.form = "sauce"
				bot.formTicks = 60
			end)
			expect(S.hypot(puddle.x, puddle.y)).toBe(0)
			-- Easy bots never think of it.
			expect(idle("carrot-sniper", "easy", function(bot)
				bot.hp = bot.maxHp * 0.5
			end).y).toBeCloseTo(-1)
		end)

		it("uses a spin super as soon as its circle reaches the enemy", function()
			local function fires(character, dist)
				local world = S.createWorld()
				local bot = S.spawnHero(world, character, "blue", { x = 0, y = 0 }, { bot = true })
				S.spawnHero(world, "blender-bot", "red", { x = 0, y = -dist })
				bot.superCharge = 1
				return S.computeBotInput(world, bot).super
			end
			-- The Alho's breath has a radius of 3.2 (plus the enemy's own 0.7): a brawler at arm's length is inside it.
			expect(fires("garlic-healer", 3.4)).toBe(true)
			expect(fires("garlic-healer", 4.4)).toBe(false)
			expect(fires("vacuum-bot", 3)).toBe(true)
			expect(fires("vacuum-bot", 3.8)).toBe(false)
		end)

		it("Colheita: each team splits over the lanes in turn, pair against pair, whatever the spawn order", function()
			local layout = S.layoutFor("harvest")
			for _, order in { "alternating", "grouped" } do
				local world = S.createWorld({ layout = layout, mode = "harvest" })
				local function spawn(team, i)
					-- i is 0-based like the TS loop; spawns are a Luau array.
					return S.spawnHero(world, "carrot-sniper", team, layout.spawns[team][i + 1], { bot = true })
				end
				if order == "alternating" then
					for i = 0, 2 do
						spawn("blue", i)
						spawn("red", i)
					end
				else
					for _, team in { "blue", "red" } do
						for i = 0, 2 do
							spawn(team, i)
						end
					end
				end
				local function lanes(team)
					local out = {}
					for _, h in world.heroes do
						if h.team == team and not S.CHARACTERS[h.character].unit then
							table.insert(out, S.harvestLane(world, h, 2))
						end
					end
					return out
				end
				-- Red walks the mirrored lanes: its lane 1 is the same strip of land as blue's lane 0.
				expect(lanes("blue")).toEqual({ 0, 1, 0 })
				expect(lanes("red")).toEqual({ 1, 0, 1 })
			end
		end)

		it("Colheita: a bot near one of its structures goes for the enemy hero attacking it", function()
			local function aimOf(intruder)
				local layout = S.layoutFor("harvest")
				local world = S.createWorld({ layout = layout, mode = "harvest" })
				local tower = S.find(world.heroes, function(h)
					return h.character == "scarecrow" and h.team == "blue" and h.pos.x < 0
				end)
				local bot = S.spawnHero(world, "carrot-sniper", "blue", { x = tower.pos.x, y = tower.pos.y + 3 }, { bot = true })
				-- A minion right next to the bot, and (maybe) a brawler hitting the scarecrow from the other side.
				S.spawnHero(world, "sprout", "red", { x = bot.pos.x + 1.5, y = bot.pos.y + 1 }, { bot = true })
				if intruder then
					S.spawnHero(world, "blender-bot", "red", { x = tower.pos.x, y = tower.pos.y - 3 })
				end
				return S.computeBotInput(world, bot).aim
			end
			-- Left alone it shoots the minion beside it (+x, +y); with an intruder at the tower it turns on him (-y).
			expect(aimOf(false).x).toBeGreaterThan(0.5)
			expect(aimOf(true).y).toBeLessThan(-3)
		end)

		it("Irrigador: with no enemy in reach, the jets go to a hurt ally", function()
			local world = S.createWorld()
			local bot = S.spawnHero(world, "sprinkler-bot", "blue", { x = 0, y = 0 }, { bot = true })
			local friend = S.spawnHero(world, "blender-bot", "blue", { x = -4, y = 0 })
			S.spawnHero(world, "carrot-sniper", "red", { x = 0, y = -12 })
			friend.hp = friend.maxHp * 0.4
			local input = S.computeBotInput(world, bot)
			expect(input.attack).toBe(true)
			expect(input.aim.x).toBeLessThan(-3)
		end)

		it("Irrigador: Chuva Boa lands where the friend is fighting, next to the friend", function()
			local world = S.createWorld()
			local bot = S.spawnHero(world, "sprinkler-bot", "blue", { x = 0, y = 4 }, { bot = true })
			local friend = S.spawnHero(world, "blender-bot", "blue", { x = 4, y = 0 })
			local enemy = S.spawnHero(world, "tomato-kamikaze", "red", { x = 4, y = -2.5 })
			bot.superCharge = 1
			local input = S.computeBotInput(world, bot)
			expect(input.super).toBe(true)
			local spot = { x = bot.pos.x + input.aim.x, y = bot.pos.y + input.aim.y }
			-- Covers the friend and is between it and the enemy.
			expect(S.hypot(spot.x - friend.pos.x, spot.y - friend.pos.y)).toBeLessThan(2)
			expect(spot.y).toBeLessThan(friend.pos.y)
			expect(spot.y).toBeGreaterThan(enemy.pos.y)
		end)

		it("Colheitadeira: the carrying dash goes for the crowd, not the lone closest enemy", function()
			local world = S.createWorld()
			local bot = S.spawnHero(world, "harvester-bot", "blue", { x = 0, y = 0 }, { bot = true })
			S.spawnHero(world, "carrot-sniper", "red", { x = -3, y = 0 })
			S.spawnHero(world, "corn-popper", "red", { x = 4, y = 0.5 })
			S.spawnHero(world, "et-abductor", "red", { x = 4.5, y = -1 })
			bot.superCharge = 1
			local input = S.computeBotInput(world, bot)
			expect(input.super).toBe(true)
			expect(input.aim.x).toBeGreaterThan(4.5)
		end)

		it("Semeadeira: plants a mine on the way of an enemy still out of reach", function()
			local world = S.createWorld()
			local bot = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 }, { bot = true })
			S.spawnHero(world, "tomato-kamikaze", "red", { x = 0, y = -9.5 })
			local input = S.computeBotInput(world, bot)
			expect(input.attack).toBe(true)
			-- Between the bot and the enemy, short of it.
			expect(input.aim.y).toBeLessThan(-4)
			expect(input.aim.y).toBeGreaterThan(-8)
			-- Not twice on the same spot.
			S.setHeroInput(world, bot.id, input)
			bot.input = input
			S.step(world)
			expect(S.computeBotInput(world, bot).attack).toBe(false)
		end)

		it("Semeadeira: drops a mine at its feet when a melee enemy is closing in", function()
			local world = S.createWorld()
			local bot = S.spawnHero(world, "seeder-bot", "blue", { x = 0, y = 0 }, { bot = true })
			S.spawnHero(world, "blender-bot", "red", { x = 0, y = -5 })
			local input = S.computeBotInput(world, bot)
			expect(input.attack).toBe(true)
			-- The shortest lob, toward the enemy: it has to walk over it to reach the bot.
			expect(input.aim.y).toBeCloseTo(-1, 1)
			expect(math.abs(input.aim.x)).toBeLessThan(0.1)
			-- With that mine on its way, the next one goes at the enemy itself.
			S.setHeroInput(world, bot.id, input)
			bot.input = input
			S.step(world)
			expect(S.computeBotInput(world, bot).aim.y).toBeLessThan(-3)
		end)

		it("medium bots step around armed enemy mines; easy bots walk over them", function()
			local function move(level, mined)
				local world = S.createWorld()
				local seeder = S.spawnHero(world, "seeder-bot", "red", { x = 10, y = 10 })
				local bot = S.spawnHero(world, "broccoli-tank", "blue", { x = 0.5, y = 0 }, { bot = true, botLevel = level })
				if mined then
					seeder.input = { move = { x = 0, y = 0 }, aim = { x = -10, y = -10 }, attack = true, super = false }
					local i = 0
					while i < S.TICK_RATE * 3 and not S.some(world.projectiles, S.mineArmed) do
						S.step(world)
						i += 1
					end
					world.projectiles[1].pos = { x = 0, y = 0 }
				end
				return S.computeBotInput(world, bot).move
			end
			expect(move("medium", true).x).toBeGreaterThan(0.9)
			expect(move("easy", true)).toEqual(move("easy", false))
		end)
	end)
end
