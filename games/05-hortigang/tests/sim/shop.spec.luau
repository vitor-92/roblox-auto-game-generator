-- Port of packages/sim/src/shop.test.ts
return function(t, S)
	local describe, it, expect = t.describe, t.it, t.expect

	-- JS Date.UTC(year, monthIndex, day, hours, minutes) (month 0-based, may overflow into the next year).
	local function dateUTC(y, mi, d, h, min)
		y += mi // 12
		local m = mi % 12 + 1
		local yy = if m <= 2 then y - 1 else y
		local era = yy // 400
		local yoe = yy - era * 400
		local doy = (153 * ((m + 9) % 12) + 2) // 5 + (d or 1) - 1
		local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
		local days = era * 146097 + doe - 719468
		return ((days * 24 + (h or 0)) * 60 + (min or 0)) * 60000
	end

	local function with(profile, fields)
		local p = table.clone(profile)
		for k, v in fields do
			p[k] = v
		end
		return p
	end

	local DAY = 20000
	local function rich(magicSeeds)
		return with(S.newProfile("p1"), { magicSeeds = magicSeeds or 10000 })
	end
	local function offer(profile, id, day)
		return S.find(S.shopOffers(profile, day or DAY), function(o)
			return o.id == id
		end)
	end
	local function dailyOf(profile, day)
		return S.filter(S.shopOffers(profile, day or DAY), function(o)
			return o.daily
		end)
	end

	describe("shop: what is on sale", function()
		it("sells every skin the player does not have, priced by rarity, and nothing else", function()
			local profile = rich()
			local offers = S.shopOffers(profile, DAY)
			expect(S.every(offers, function(o)
				return o.kind == "skin"
			end)).toBe(true)
			local skins = S.filter(offers, function(o)
				return not o.daily
			end)
			expect(skins).toHaveLength(#S.SKIN_IDS)
			for _, o in skins do
				expect(o.price).toBe(S.SKIN_PRICES[S.SKINS[o.skin].rarity])
			end
			expect(S.SKIN_PRICES.common).toBeLessThan(S.SKIN_PRICES.rare)
			expect(S.SKIN_PRICES.rare).toBeLessThan(S.SKIN_PRICES.epic)
			local owner = with(profile, { skins = { "carrot-pirate" } })
			expect(offer(owner, "skin:carrot-pirate")).toBeUndefined()
			expect(S.some(S.shopOffers(owner, DAY), function(o)
				return o.skin == "carrot-pirate"
			end)).toBe(false)
		end)

		it("nothing in the shop raises a level", function()
			local profile = rich()
			for _, o in S.shopOffers(profile, DAY) do
				profile = S.buyOffer(profile, o.id, DAY) or profile
			end
			for _, id in S.CHARACTER_IDS do
				expect(S.characterLevel(profile, id)).toBe(1)
				expect(S.canUpgrade(profile, id)).toBe(false)
			end
		end)

		it("has one skin of the day, cheaper, the same all day and different the next day or for someone else", function()
			local profile = rich()
			local today = dailyOf(profile)
			expect(today).toHaveLength(1)
			local skin = today[1]
			expect(skin.left).toBe(1)
			expect(skin.price).toBe(S.round(skin.listPrice * (1 - S.DAILY_SKIN_DISCOUNT)))
			expect(skin.price).toBeLessThan(skin.listPrice)
			expect(dailyOf(profile)).toEqual(today)
			local others = {}
			for n = 1, 5 do
				table.insert(others, dailyOf(profile, DAY + n)[1])
			end
			for n = 1, 5 do
				table.insert(others, dailyOf(with(profile, { id = `p{n + 1}` }))[1])
			end
			expect(S.some(others, function(o)
				return o.skin ~= skin.skin
			end)).toBe(true)
			-- Yesterday's offer is not on sale today.
			expect(offer(profile, skin.id, DAY + 1)).toBeUndefined()
		end)

		it("the shop day changes at midnight in Brasília", function()
			local noonUtc = dateUTC(2026, 10, 12, 12)
			expect(S.shopDay(dateUTC(2026, 10, 13, 2, 59))).toBe(S.shopDay(noonUtc))
			expect(S.shopDay(dateUTC(2026, 10, 13, 3, 0))).toBe(S.shopDay(noonUtc) + 1)
			expect(S.msToNextShopDay(dateUTC(2026, 10, 13, 2, 0))).toBe(60 * 60 * 1000)
		end)
	end)

	describe("shop: buying", function()
		it("a skin: pays its price in Sementes Mágicas and owns it; it cannot be bought twice", function()
			local profile = rich(500)
			local nextProfile = S.buyOffer(profile, "skin:carrot-agent", DAY)
			expect(S.SKIN_PRICES.epic).toBe(200)
			expect(nextProfile.magicSeeds).toBe(500 - S.SKIN_PRICES.epic)
			expect(S.ownsSkin(nextProfile, "carrot-agent")).toBe(true)
			expect(profile.magicSeeds).toBe(500) -- not mutated
			expect(S.ownsSkin(profile, "carrot-agent")).toBe(false)
			expect(S.buyOffer(nextProfile, "skin:carrot-agent", DAY)).toBeNull()
			expect(S.purchaseRefusal(nextProfile, "skin:carrot-agent", DAY)).toBe("unknown-offer")
		end)

		it("refuses without enough Sementes Mágicas, and nothing changes", function()
			local poor = rich(S.SKIN_PRICES.common - 1)
			expect(S.purchaseRefusal(poor, "skin:carrot-purple", DAY)).toBe("not-enough-magic-seeds")
			expect(S.buyOffer(poor, "skin:carrot-purple", DAY)).toBeNull()
			expect(S.buyOffer(rich(), "skin:not-a-skin", DAY)).toBeNull()
			expect(S.buyOffer(rich(), "__proto__", DAY)).toBeNull()
			-- The packs of before are gone.
			expect(S.buyOffer(rich(), "seeds:carrot-sniper", DAY)).toBeNull()
			expect(S.buyOffer(rich(), "compost", DAY)).toBeNull()
		end)

		it("the skin of the day can be bought once, at its price", function()
			local profile = rich()
			local daily = dailyOf(profile)[1]
			profile = S.buyOffer(profile, daily.id, DAY)
			expect(profile.magicSeeds).toBe(10000 - daily.price)
			expect(S.ownsSkin(profile, daily.skin)).toBe(true)
			expect(S.buyOffer(profile, daily.id, DAY)).toBeNull()
			expect(S.purchaseRefusal(profile, daily.id, DAY)).toBe("sold-out")
			expect(profile.shop).toEqual({ day = DAY, bought = { [daily.id] = 1 } })
		end)

		it("a new account starts with no Sementes Mágicas", function()
			local fresh = S.welcomeProfile("new")
			expect(fresh.magicSeeds).toBe(S.WELCOME_MAGIC_SEEDS)
			expect(S.WELCOME_MAGIC_SEEDS).toBe(0)
			expect(S.buyOffer(fresh, "skin:carrot-purple", DAY)).toBeNull()
		end)

		it("skins cost US$ 1 (100) plus 50 per rarity; bigger packs of Sementes Mágicas bring more per dollar", function()
			expect(S.SKIN_PRICES).toEqual({ common = 100, rare = 150, epic = 200 })
			local perDollar = S.map(S.MAGIC_SEED_PACKS, function(p)
				return (p.magicSeeds + p.bonus) / p.usd
			end)
			expect(S.MAGIC_SEED_PACKS[1]).toMatchObject({ magicSeeds = 100, bonus = 0, usd = 0.99 })
			for _, pack in S.MAGIC_SEED_PACKS do
				expect(pack.magicSeeds / 100).toBeCloseTo(pack.usd, 0)
			end
			for i = 2, #perDollar do
				expect(perDollar[i]).toBeGreaterThan(perDollar[i - 1])
			end
		end)

		it("offers from the network are cleaned up before they are shown", function()
			local real = S.shopOffers(rich(), DAY)
			-- JSON.parse(JSON.stringify(real))
			expect(S.sanitizeOffers(S.deepCopy(real))).toEqual(real)
			expect(S.sanitizeOffers({
				{ id = "skin:x", kind = "skin", skin = "<img src=x>", price = 1 },
				{ id = "seeds:x", kind = "seeds", character = "carrot-sniper", seeds = 5 },
				{ id = "skin:carrot-pirate", kind = "skin", skin = "carrot-pirate", price = -3, listPrice = 2.9, left = "many", limitKey = 7 },
				{ id = 12, kind = "skin", skin = "carrot-pirate" },
				nil,
			})).toEqual({
				{ id = "skin:carrot-pirate", kind = "skin", skin = "carrot-pirate", price = 0, listPrice = 2, daily = false, left = 0 },
			})
			expect(S.sanitizeOffers("nope")).toEqual({})
		end)

		it("a bought skin of the day stays on the shelf as sold: no second discounted skin", function()
			local profile = rich()
			local skin = dailyOf(profile)[1]
			profile = S.buyOffer(profile, skin.id, DAY)
			local after = dailyOf(profile)
			expect(after).toHaveLength(1)
			expect(after[1]).toMatchObject({ id = skin.id, left = 0 })
			expect(profile.skins).toHaveLength(1)
			-- Tomorrow there is a fresh one, among the skins still missing.
			local tomorrow = dailyOf(profile, DAY + 1)[1]
			expect(tomorrow.left).toBe(1)
			expect(profile.skins)["not"].toContain(tomorrow.skin)
		end)

		it("getting some other skin during the day does not change the skin of the day", function()
			local changed = 0
			for n = 0, 39 do
				local profile = with(rich(), { id = `player-{n}` })
				local skin = dailyOf(profile)[1]
				-- A chest brings another skin, and another character reaches the top level
				-- (not the character of today's skin: reaching level 3 with it would unlock that very skin).
				local otherSkin = S.find(S.SKIN_IDS, function(id)
					return id ~= skin.skin
				end)
				local otherCharacter = S.find(S.CHARACTER_IDS, function(id)
					return id ~= S.SKINS[skin.skin].character
				end)
				local later = with(profile, {
					skins = { otherSkin },
					characters = { [otherCharacter] = { level = S.MAX_LEVEL, tokens = 0 } },
				})
				if dailyOf(later)[1].id ~= skin.id then
					changed += 1
				end
			end
			expect(changed).toBe(0)
			-- Getting today's skin elsewhere does move the offer on (it would be useless).
			local profile = rich()
			local skin = dailyOf(profile)[1]
			local got = dailyOf(with(profile, { skins = { skin.skin } }))[1]
			expect(got.skin)["not"].toBe(skin.skin)
		end)

		it("a purchase says why it was refused", function()
			expect(S.purchase(rich(10), "skin:carrot-pirate", DAY)).toEqual({ refusal = "not-enough-magic-seeds" })
			expect(S.purchase(rich(), "nothing", DAY)).toEqual({ refusal = "unknown-offer" })
			local ok = S.purchase(rich(), "skin:carrot-pirate", DAY)
			expect(ok.refusal).toBeNull()
			expect(ok.profile and ok.profile.skins).toEqual({ "carrot-pirate" })
		end)

		it("an old profile can use the shop; junk in the stored shop state is dropped", function()
			local old = S.sanitizeProfile({ matches = 4, wins = 1, compost = 30, skins = { "carrot-pirate" }, characters = {} }, "old")
			expect(old.magicSeeds).toBe(0)
			expect(old.shop).toEqual({ day = 0, bought = {} })
			expect(#S.shopOffers(old, DAY)).toBeGreaterThan(3)
			local odd = S.sanitizeProfile({ magicSeeds = 12.7, shop = { day = "x", bought = { seeds = 2, compost = -1, weird = "a" } } }, "odd")
			expect(odd.magicSeeds).toBe(12)
			expect(odd.shop).toEqual({ day = 0, bought = { seeds = 2 } })
		end)
	end)
end
