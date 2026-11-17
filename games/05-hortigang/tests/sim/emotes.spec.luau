-- Port of packages/sim/src/emotes.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("emotes", function()
		it("every emote has a face and a name", function()
			for _, id in S.EMOTE_IDS do
				expect(#S.EMOTES[id].icon).toBeGreaterThan(0)
				expect(#S.EMOTES[id].label).toBeGreaterThan(0)
			end
			expect(S.isEmoteId("laugh")).toBe(true)
			expect(S.isEmoteId("<b>")).toBe(false)
			expect(S.isEmoteId(3)).toBe(false)
		end)

		it("bots emote about knockouts now and then; people and units never do it by themselves", function()
			local world = S.createWorld()
			local bot = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 }, { bot = true })
			local person = S.spawnHero(world, "corn-popper", "red", { x = 5, y = 0 })
			local sprout = S.spawnHero(world, "sprout", "red", { x = 6, y = 0 }, { bot = true })
			-- A Set that can hold null: nil is stored under a sentinel key.
			local NULL = "<null>"
			local seen = {}
			for tick = 0, 199 do
				world.tick = tick
				seen[S.botEmote(world, bot, true) or NULL] = true
				seen[S.botEmote(world, bot, false) or NULL] = true
				expect(S.botEmote(world, person, true)).toBeNull()
				expect(S.botEmote(world, sprout, false)).toBeNull()
			end
			expect(seen[NULL]).toBe(true)
			expect(seen.laugh).toBe(true)
			expect(seen.angry).toBe(true)
		end)

		it("emotes change nothing in a match: with them or without, the same world", function()
			local function play()
				local world = S.createWorld({ seed = 7 })
				local ids = { "carrot-sniper", "tomato-kamikaze", "corn-popper", "blender-bot" }
				for idx, id in ids do
					local i = idx - 1 -- TS index
					S.spawnHero(
						world,
						id,
						if i < 2 then "blue" else "red",
						{ x = if i < 2 then -3 else 3, y = if i % 2 ~= 0 then 2 else -2 },
						{ bot = true }
					)
				end
				local events = {}
				for _ = 1, 40 * S.TICK_RATE do
					S.step(world)
					for _, e in world.events do
						table.insert(events, e)
					end
				end
				return { world = world, events = events }
			end
			local a = play()
			local b = play()
			expect(a.world.heroes).toEqual(b.world.heroes)
			expect(a.world.rngState).toBe(b.world.rngState)
			-- The fight had knockouts, and some of them drew an emote.
			expect(S.some(a.events, function(e)
				return e.type == "death"
			end)).toBe(true)
			expect(#S.filter(a.events, function(e)
				return e.type == "emote"
			end)).toBeGreaterThan(0)
		end)
	end)
end
