-- Port of packages/sim/src/skins.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	-- `{ ...newProfile('p1'), characters: { 'carrot-sniper': { level, tokens: 0, skin: null } }, ...extra }`
	local function carrotAt(level, extra)
		local p = S.newProfile("p1")
		p.characters = { ["carrot-sniper"] = { level = level, tokens = 0 } }
		for k, v in extra or {} do
			p[k] = v
		end
		return p
	end

	local function setSize(list)
		local set, n = {}, 0
		for _, v in list do
			if not set[v] then
				set[v] = true
				n += 1
			end
		end
		return n
	end

	local function sortedKeys(rec)
		local keys = {}
		for k in rec do
			table.insert(keys, k)
		end
		table.sort(keys)
		return keys
	end

	describe("skins: catalog", function()
		it("every character has three skins, one of each rarity, with unique ids and names", function()
			expect(S.skinCatalogComplete()).toBe(true)
			expect(S.SKIN_IDS).toHaveLength(#S.CHARACTER_IDS * 3)
			expect(setSize(S.SKIN_IDS)).toBe(#S.SKIN_IDS)
			expect(setSize(S.map(S.SKIN_IDS, function(id)
				return S.SKINS[id].name
			end))).toBe(#S.SKIN_IDS)
			expect(S.map(S.skinsOf("carrot-sniper"), function(s)
				return s.rarity
			end)).toEqual({ "common", "rare", "epic" })
			expect(S.isSkinId("carrot-pirate")).toBe(true)
			expect(S.isSkinId("toString")).toBe(false)
			expect(S.isSkinId(nil)).toBe(false)
		end)
	end)

	describe("skins: who has what", function()
		it("the common skin unlocks for free at level 10; the others have to be bought", function()
			expect(S.COMMON_SKIN_LEVEL).toBe(10)
			expect(S.ownsSkin(carrotAt(S.COMMON_SKIN_LEVEL - 1), "carrot-purple")).toBe(false)
			expect(S.ownsSkin(carrotAt(S.COMMON_SKIN_LEVEL), "carrot-purple")).toBe(true)
			expect(S.ownsSkin(carrotAt(30), "carrot-pirate")).toBe(false)
			local got = S.grantSkin(carrotAt(1), "carrot-pirate")
			expect(S.ownsSkin(got, "carrot-pirate")).toBe(true)
			expect(S.grantSkin(got, "carrot-pirate")).toBe(got) -- not added twice
			-- Per character: the carrot's level does not unlock the tomato's common skin.
			expect(S.ownsSkin(carrotAt(30), "tomato-green")).toBe(false)
		end)

		it("only a skin the player has, of that character, can be worn", function()
			local profile = S.grantSkin(carrotAt(1), "carrot-pirate")
			expect(S.chooseSkin(profile, "carrot-sniper", "carrot-agent")).toBeNull()
			expect(S.chooseSkin(profile, "tomato-kamikaze", "carrot-pirate")).toBeNull()
			local wearing = S.chooseSkin(profile, "carrot-sniper", "carrot-pirate")
			expect(S.wornSkin(wearing, "carrot-sniper")).toBe("carrot-pirate")
			expect(S.wornSkin(profile, "carrot-sniper")).toBeNull() -- not mutated
			expect(S.wornSkin(S.chooseSkin(wearing, "carrot-sniper", nil), "carrot-sniper")).toBeNull()
		end)
	end)

	describe("skins: chests", function()
		it("no chest brings a skin, not even the golden one: skins are bought", function()
			local seed = 7
			local function random()
				seed = (seed * 16807) % 2147483647
				return (seed - 1) / 2147483646
			end
			local golden = 0
			for _ = 1, 5000 do
				local chest = S.rollChest("corn-popper", { won = true, knockouts = 3 }, random)
				if chest.rarity == "golden" then
					golden += 1
				end
				expect(sortedKeys(chest)).toEqual({ "magicSeeds", "rarity", "tokens" })
				local after = S.applyMatch(carrotAt(1), { character = "corn-popper", won = true, chest = chest })
				expect(after.skins).toEqual({})
			end
			expect(golden).toBeGreaterThan(0)
		end)
	end)

	describe("skins: storage", function()
		it("profiles from before skins read fine; unknown or misplaced skins are dropped", function()
			local old = S.sanitizeProfile({ matches = 2, characters = { ["carrot-sniper"] = { level = 4, tokens = 3 } } }, "old")
			expect(old.skins).toEqual({})
			expect(old.characters["carrot-sniper"]).toEqual({ level = 4, tokens = 3 }) -- skin: null

			local messy = S.sanitizeProfile({
				skins = { "carrot-pirate", "carrot-pirate", "nope", 7 },
				characters = {
					["carrot-sniper"] = { level = 2, skin = "tomato-green" },
					["tomato-kamikaze"] = { level = 2, skin = "tomato-green" },
				},
			}, "m")
			expect(messy.skins).toEqual({ "carrot-pirate" })
			expect(messy.characters["carrot-sniper"].skin).toBeNull()
			expect(messy.characters["tomato-kamikaze"].skin).toBe("tomato-green")
			-- Chosen but not owned (level 2, below the level of the common skin): not worn.
			expect(S.wornSkin(messy, "tomato-kamikaze")).toBeNull()
		end)

		it("a skin in a chest from the network (old servers) is ignored", function()
			expect(S.sanitizeChest({ rarity = "golden", tokens = {}, magicSeeds = 1, skin = "et-varginha" })).toEqual({
				rarity = "golden",
				tokens = {},
				magicSeeds = 1,
			})
		end)
	end)
end
