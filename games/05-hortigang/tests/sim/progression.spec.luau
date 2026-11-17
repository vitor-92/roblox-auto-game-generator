-- Port of packages/sim/src/progression.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	-- A random source that returns these numbers in turn (then the last one forever).
	local function sequence(...)
		local values = { ... }
		local i = 0
		return function()
			local v = values[math.min(i, #values - 1) + 1]
			i += 1
			return v
		end
	end

	-- `{ ...newProfile('p1'), characters: { 'corn-popper': { level, tokens: 0, skin: null } }, ...extra }`
	local function atLevel(level, extra)
		local p = S.newProfile("p1")
		p.characters = { ["corn-popper"] = { level = level, tokens = 0 } }
		for k, v in extra or {} do
			p[k] = v
		end
		return p
	end

	local function with(profile, fields)
		local p = table.clone(profile)
		for k, v in fields do
			p[k] = v
		end
		return p
	end

	local function keyCount(rec)
		local n = 0
		for _ in rec do
			n += 1
		end
		return n
	end

	describe("progression: levels", function()
		it("each level adds 1% life and damage, up to +29% at level 30", function()
			expect(S.levelPower(1)).toBe(1)
			expect(S.levelPower(11)).toBeCloseTo(1.1)
			expect(S.levelPower(S.MAX_LEVEL)).toBeCloseTo(1.29)
			expect(S.levelPower(99)).toBeCloseTo(1.29)
			expect(S.levelPower(-3)).toBe(1)
		end)

		it("every level costs more tokens than the one before, until the max", function()
			for level = 2, S.MAX_LEVEL - 1 do
				expect(S.upgradeCost(level).tokens).toBeGreaterThan(S.upgradeCost(level - 1).tokens)
			end
			expect(S.upgradeCost(1)).toEqual({ tokens = 6 })
			expect(S.upgradeCost(S.MAX_LEVEL)).toBeNull()
		end)

		it("a level up spends only that character's tokens", function()
			local cost = S.upgradeCost(1)
			local poor = with(S.newProfile("p1"), {
				magicSeeds = 999,
				characters = { ["corn-popper"] = { level = 1, tokens = cost.tokens - 1 } },
			})
			-- Sementes Mágicas never pay for a level.
			expect(S.canUpgrade(poor, "corn-popper")).toBe(false)
			expect(S.upgrade(poor, "corn-popper")).toBeNull()
			local ready = with(poor, { characters = { ["corn-popper"] = { level = 1, tokens = cost.tokens + 2 } } })
			local nextProfile = S.upgrade(ready, "corn-popper")
			expect(S.characterLevel(nextProfile, "corn-popper")).toBe(2)
			expect(S.characterTokens(nextProfile, "corn-popper")).toBe(2)
			expect(nextProfile.magicSeeds).toBe(999)
			expect(S.characterLevel(ready, "corn-popper")).toBe(1) -- not mutated
			-- Tokens are per character: the carrot has none.
			expect(S.canUpgrade(ready, "carrot-sniper")).toBe(false)
			-- Nothing above the max.
			expect(S.upgrade(
				with(S.newProfile("p1"), { characters = { ["corn-popper"] = { level = S.MAX_LEVEL, tokens = 9999 } } }),
				"corn-popper"
			)).toBeNull()
		end)

		it("reaching level 30 with one character takes on the order of a hundred matches", function()
			local tokens = 0
			for level = 1, S.MAX_LEVEL - 1 do
				tokens += S.upgradeCost(level).tokens
			end
			-- An average common chest: ~12 tokens of the character played.
			expect(tokens / 12).toBeGreaterThan(60)
			expect(tokens / 12).toBeLessThan(120)
		end)
	end)

	describe("progression: chests", function()
		it("a common chest: tokens of the character played (more for winning and knockouts) and one Semente Mágica", function()
			local lost = S.rollChest("carrot-sniper", { won = false, knockouts = 0 }, sequence(0.5, 0))
			expect(lost).toEqual({ rarity = "common", tokens = { ["carrot-sniper"] = 6 }, magicSeeds = 1 })
			local won = S.rollChest("carrot-sniper", { won = true, knockouts = 50 }, sequence(0.5, 0.99))
			-- 6 + 4 (random) + 4 (won) + 5 (knockouts, capped); one Semente Mágica, won or lost.
			expect(won).toEqual({ rarity = "common", tokens = { ["carrot-sniper"] = 19 }, magicSeeds = 1 })
		end)

		it("a training chest (against bots) brings tokens but no Sementes Mágicas", function()
			local chest = S.rollChest("carrot-sniper", { won = true, knockouts = 0 }, sequence(0, 0), { training = true })
			expect(chest.rarity).toBe("golden")
			expect(chest.tokens["carrot-sniper"]).toBeGreaterThan(0)
			expect(chest.magicSeeds).toBe(0)
		end)

		it("rare and golden chests hold more, and tokens for other characters too", function()
			local rare = S.rollChest("carrot-sniper", { won = true, knockouts = 0 }, sequence(S.CHESTS.golden.chance + 0.01, 0, 0, 0))
			expect(rare.rarity).toBe("rare")
			expect(rare.tokens["carrot-sniper"]).toBe(20)
			expect(keyCount(rare.tokens)).toBe(2)
			expect(rare.magicSeeds).toBe(2)
			local golden = S.rollChest("carrot-sniper", { won = false, knockouts = 0 }, sequence(0, 0, 0.99, 0.99, 0))
			expect(golden.rarity).toBe("golden")
			expect(golden.tokens["carrot-sniper"]).toBe(24)
			expect(keyCount(golden.tokens)).toBe(3)
			for id in golden.tokens do
				expect(S.CHARACTER_IDS).toContain(id)
			end
		end)

		it("rare chests come about 12% of the time and golden ones 3%; Sementes Mágicas average ~1.2 a match", function()
			local seed = 1
			local function random()
				seed = (seed * 16807) % 2147483647
				return (seed - 1) / 2147483646
			end
			local counts = { common = 0, rare = 0, golden = 0 }
			local magicSeeds = 0
			local n = 20000
			for i = 0, n - 1 do
				local chest = S.rollChest("corn-popper", { won = i % 2 == 0, knockouts = 0 }, random)
				counts[chest.rarity] += 1
				magicSeeds += chest.magicSeeds
			end
			expect(counts.rare / n).toBeCloseTo(0.12, 1)
			expect(counts.golden / n).toBeCloseTo(0.03, 1)
			-- Few on purpose: one a match, doubled or quadrupled in the rarer chests.
			expect(magicSeeds / n).toBeGreaterThan(1.15)
			expect(magicSeeds / n).toBeLessThan(1.3)
		end)

		it("a match adds the chest to the profile and counts the match", function()
			local start = atLevel(4)
			local profile = S.applyMatch(start, {
				character = "corn-popper",
				won = true,
				chest = { rarity = "rare", tokens = { ["corn-popper"] = 12, ["carrot-sniper"] = 10 }, magicSeeds = 4 },
			})
			expect(start.matches).toBe(0) -- not mutated
			expect(profile).toMatchObject({ matches = 1, wins = 1, magicSeeds = 4 })
			expect(S.characterTokens(profile, "corn-popper")).toBe(12)
			expect(S.characterTokens(profile, "carrot-sniper")).toBe(10)
		end)

		it("tokens of a maxed character become Sementes Mágicas, the rest waits for the next ones", function()
			local start = atLevel(S.MAX_LEVEL, { magicSeeds = 1 })
			local chest = { rarity = "common", tokens = { ["corn-popper"] = 2 * S.TOKENS_PER_MAGIC_SEED + 3 }, magicSeeds = 0 }
			local once = S.applyMatch(start, { character = "corn-popper", won = false, chest = chest })
			expect(once.magicSeeds).toBe(3)
			expect(S.characterTokens(once, "corn-popper")).toBe(3)
			local twice = S.applyMatch(once, { character = "corn-popper", won = false, chest = chest })
			-- 3 left + 23 new = 26: two more Sementes, 6 left.
			expect(twice.magicSeeds).toBe(5)
			expect(S.characterTokens(twice, "corn-popper")).toBe(6)
		end)
	end)

	describe("progression: name changes", function()
		it("picking the first name and the first change are free; then each change costs 100 Sementes Mágicas", function()
			local profile = with(S.newProfile("p"), { magicSeeds = 150 })
			expect(S.nameChangeCost(profile)).toBe(0)
			profile = S.rename(profile, "Couve Brava")
			expect(profile).toMatchObject({ name = "Couve Brava", magicSeeds = 150, nameChanges = 0 })
			expect(S.nameChangeCost(profile)).toBe(0)
			profile = S.rename(profile, "Couve Mansa")
			expect(profile).toMatchObject({ name = "Couve Mansa", magicSeeds = 150, nameChanges = 1 })
			expect(S.nameChangeCost(profile)).toBe(S.NAME_CHANGE_PRICE)
			profile = S.rename(profile, "Couve Zen")
			expect(profile).toMatchObject({ name = "Couve Zen", magicSeeds = 50, nameChanges = 2 })
			-- Not enough for another one; the same name again is no change.
			expect(S.rename(profile, "Couve Turbo")).toBeNull()
			expect(S.rename(profile, "Couve Zen")).toBe(profile)
		end)
	end)

	describe("progression: storage", function()
		it("keeps a valid name, and drops one the rules no longer allow", function()
			expect(S.sanitizeProfile({ name = "Couve Furiosa" }, "a").name).toBe("Couve Furiosa")
			expect(S.sanitizeProfile({ name = "Idiota" }, "a").name).toBeNull()
			expect(S.sanitizeProfile({ name = 42 }, "a").name).toBeNull()
			expect(S.sanitizeProfile({}, "a").name).toBeNull()
		end)

		it("profiles read from storage are cleaned up", function()
			local profile = S.sanitizeProfile({
				matches = 3,
				wins = -2,
				magicSeeds = 12.5,
				characters = { ["carrot-sniper"] = { level = 99, tokens = 7 }, ["not-a-hero"] = { level = 3 } },
			}, "p9")
			-- name, ranked and skin are null in TS: absent here.
			expect(profile).toEqual({
				id = "p9",
				nameChanges = 0,
				matches = 3,
				wins = 0,
				skins = {},
				magicSeeds = 12,
				shop = { day = 0, bought = {} },
				characters = { ["carrot-sniper"] = { level = S.MAX_LEVEL, tokens = 7 } },
			})
		end)

		it("profiles from before the tokens: seeds become tokens, Feijões become Sementes Mágicas, compost and hats go", function()
			local profile = S.sanitizeProfile({
				matches = 5,
				wins = 2,
				compost = 400,
				beans = 65,
				characters = { ["carrot-sniper"] = { level = 6, seeds = 11, hat = "cap" } },
			}, "old")
			expect(profile).toEqual({
				id = "old",
				nameChanges = 0,
				matches = 5,
				wins = 2,
				skins = {},
				magicSeeds = 10,
				shop = { day = 0, bought = {} },
				characters = { ["carrot-sniper"] = { level = 6, tokens = 11 } },
			})
		end)

		it("chests from the network are cleaned up", function()
			expect(S.sanitizeChest({
				rarity = "mythic",
				tokens = { ["carrot-sniper"] = 7.9, ["not-a-hero"] = 5, ["corn-popper"] = -3 },
				magicSeeds = "9",
			})).toEqual({
				rarity = "common",
				tokens = { ["carrot-sniper"] = 7 },
				magicSeeds = 0,
			})
			expect(S.sanitizeChest(nil)).toEqual({ rarity = "common", tokens = {}, magicSeeds = 0 })
		end)

		it("profiles from the XP era keep the level they had", function()
			expect(S.legacyLevel(0)).toBe(1)
			expect(S.legacyLevel(100)).toBe(2)
			expect(S.legacyLevel(1000000)).toBe(10)
			local profile = S.sanitizeProfile({ matches = 9, wins = 4, characters = { ["corn-popper"] = { xp = 260, hat = "cap" } } }, "old")
			expect(profile.characters["corn-popper"]).toEqual({ level = 3, tokens = 0 })
		end)
	end)
end
