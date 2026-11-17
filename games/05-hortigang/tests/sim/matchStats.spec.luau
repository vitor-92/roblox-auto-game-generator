-- Port of packages/sim/src/match-stats.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	local function hit(sourceId, targetId, amount)
		return { type = "hit", sourceId = sourceId, targetId = targetId, amount = amount, pos = { x = 0, y = 0 }, kind = "generic" }
	end
	local function heal(sourceId, targetId, amount)
		return { type = "heal", sourceId = sourceId, targetId = targetId, amount = amount, pos = { x = 0, y = 0 } }
	end
	local function death(heroId, killerId)
		return { type = "death", heroId = heroId, killerId = killerId, pos = { x = 0, y = 0 } }
	end

	describe("match highlights", function()
		it("counts damage, healing and knockouts per player; own damage and fallen units do not count", function()
			local world = S.createWorld()
			local carrot = S.spawnHero(world, "carrot-sniper", "blue", { x = 0, y = 0 })
			local garlic = S.spawnHero(world, "garlic-healer", "blue", { x = 1, y = 0 })
			local corn = S.spawnHero(world, "corn-popper", "red", { x = 5, y = 0 })
			local sprout = S.spawnHero(world, "sprout", "red", { x = 6, y = 0 })
			local stats = S.MatchStats.new()
			for _, event in {
				hit(carrot.id, corn.id, 700),
				hit(carrot.id, corn.id, 700),
				death(corn.id, carrot.id),
				hit(corn.id, corn.id, 300), -- overheat: hurting yourself is no feat
				hit(garlic.id, corn.id, 400),
				heal(garlic.id, carrot.id, 900),
				death(sprout.id, garlic.id),
			} do
				stats:record(world, event)
			end
			local lines = stats:highlights(garlic.id)
			expect(S.map(lines, function(l)
				return { l.kind, l.heroId }
			end)).toEqual({
				{ "mvp", carrot.id },
				{ "healing", garlic.id },
			})
			expect(lines[1].tally).toEqual({ damage = 1400, healing = 0, knockouts = 1 })
			expect(lines[2].tally).toEqual({ damage = 400, healing = 900, knockouts = 0 })
		end)

		it("what a clone does counts for its owner", function()
			local world = S.createWorld()
			local cloner = S.spawnHero(world, "et-cloner", "blue", { x = 0, y = 0 })
			local clone = S.spawnHero(world, "et-clone", "blue", { x = 1, y = 0 }, { owner = cloner, lifeTicks = 100 })
			local enemy = S.spawnHero(world, "corn-popper", "red", { x = 5, y = 0 })
			local stats = S.MatchStats.new()
			stats:record(world, hit(clone.id, enemy.id, 130))
			stats:record(world, death(enemy.id, clone.id))
			expect(stats:highlights(nil)).toEqual({
				{ kind = "mvp", heroId = cloner.id, tally = { damage = 130, healing = 0, knockouts = 1 } },
			})
		end)

		it("creditedHero: the owner for a clone, the hero itself for a player, nobody for a tower", function()
			local world = S.createWorld()
			local cloner = S.spawnHero(world, "et-cloner", "blue", { x = 0, y = 0 })
			local clone = S.spawnHero(world, "et-clone", "blue", { x = 1, y = 0 }, { owner = cloner, lifeTicks = 100 })
			local tower = S.spawnHero(world, "scarecrow", "red", { x = 5, y = 0 })
			local credited = S.creditedHero(world, clone.id)
			expect(credited and credited.id).toBe(cloner.id)
			credited = S.creditedHero(world, cloner.id)
			expect(credited and credited.id).toBe(cloner.id)
			expect(S.creditedHero(world, tower.id)).toBeUndefined()
			expect(S.creditedHero(world, 999)).toBeUndefined()
		end)

		it("the player always gets a line, and there are never more than three", function()
			local world = S.createWorld()
			local heroes = {}
			for idx, c in { "carrot-sniper", "garlic-healer", "corn-popper", "tomato-kamikaze" } do
				local i = idx - 1 -- TS index
				table.insert(heroes, S.spawnHero(world, c, if i < 2 then "blue" else "red", { x = i, y = 0 }))
			end
			local carrot, garlic, corn, tomato = heroes[1], heroes[2], heroes[3], heroes[4]
			local stats = S.MatchStats.new()
			stats:record(world, death(corn.id, carrot.id))
			stats:record(world, heal(garlic.id, carrot.id, 500))
			stats:record(world, hit(corn.id, carrot.id, 2000))
			stats:record(world, hit(tomato.id, carrot.id, 100))
			local lines = stats:highlights(tomato.id)
			expect(lines).toHaveLength(3)
			expect(S.map(lines, function(l)
				return l.kind
			end)).toEqual({ "mvp", "healing", "you" })
			expect(lines[3].heroId).toBe(tomato.id)
			expect(S.MatchStats.new():highlights(tomato.id)).toEqual({})
		end)
	end)
end
