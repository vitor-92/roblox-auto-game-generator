--!nocheck
-- Port of packages/sim/src/shop.ts
-- The shop (design doc section 9). It sells only cosmetics (skins) for Sementes Mágicas, the coin
-- that comes, one a match, in every chest, and that will also be sold for real money (US$ 1 = 100,
-- `MAGIC_SEED_PACKS`): nothing here raises a level. What is on sale, what it costs and whether a
-- purchase goes through are all decided here, and the server is the only one that applies it
-- (the client only shows it).
--
-- - Skins the player does not have, priced by rarity.
-- - The skin of the day: one of them cheaper, drawn per player and per day, bought once.
--
-- A shop day is a whole number (see `shopDay`); daily limits live in `profile.shop`.
return function(S)
	-- A common skin costs about US$ 1 (100 Sementes Mágicas); each rarity above adds 50.
	S.SKIN_PRICES = { common = 100, rare = 150, epic = 200 }
	-- The skin of the day costs this much less.
	S.DAILY_SKIN_DISCOUNT = 0.3

	-- Packs of Sementes Mágicas for real money (US$ 1 = 100; the bigger packs bring a bonus on top).
	S.MAGIC_SEED_PACKS = {
		{ id = "magic-seeds-100", magicSeeds = 100, bonus = 0, usd = 0.99 },
		{ id = "magic-seeds-500", magicSeeds = 500, bonus = 50, usd = 4.99 },
		{ id = "magic-seeds-1000", magicSeeds = 1000, bonus = 200, usd = 9.99 },
		{ id = "magic-seeds-2000", magicSeeds = 2000, bonus = 600, usd = 19.99 },
	}

	-- A new account starts with no Sementes Mágicas: the first skin is a real choice.
	S.WELCOME_MAGIC_SEEDS = 0

	-- The profile of a brand new account.
	function S.welcomeProfile(id)
		local profile = S.newProfile(id)
		profile.magicSeeds = S.WELCOME_MAGIC_SEEDS
		return profile
	end

	-- The shop day changes at midnight in Brasília (UTC-3).
	local DAY_MS = 24 * 60 * 60 * 1000
	local DAY_OFFSET_MS = 3 * 60 * 60 * 1000

	-- The shop day of a moment (milliseconds since 1970).
	function S.shopDay(epochMs)
		return math.floor((epochMs - DAY_OFFSET_MS) / DAY_MS)
	end

	-- Milliseconds from `epochMs` until the shop day changes.
	function S.msToNextShopDay(epochMs)
		return (S.shopDay(epochMs) + 1) * DAY_MS + DAY_OFFSET_MS - epochMs
	end

	-- UTF-16 code units of a string (what JS `charCodeAt` walks); bytes when it is not valid UTF-8.
	local function utf16Units(text)
		local units = {}
		if utf8.len(text) == nil then
			for i = 1, #text do
				table.insert(units, string.byte(text, i))
			end
			return units
		end
		for _, cp in utf8.codes(text) do
			if cp >= 0x10000 then
				local v = cp - 0x10000
				table.insert(units, 0xd800 + v // 0x400)
				table.insert(units, 0xdc00 + v % 0x400)
			else
				table.insert(units, cp)
			end
		end
		return units
	end

	local function utf16Length(text)
		return #utf16Units(text)
	end

	-- Deterministic numbers in [0, 1) from a text (which player, which day): an FNV-1a hash seeding
	-- mulberry32, the same generator as S.nextRandom (state kept unsigned, same bits as the TS int32).
	local function seeded(text)
		local state = 2166136261
		for _, unit in utf16Units(text) do
			state = bit32.bxor(state, unit)
			state = S.imul(state, 16777619)
		end
		return function()
			local r = S.nextRandom(state)
			state = r.state
			return r.value
		end
	end

	-- `items` in an order drawn from `random` (the items themselves are not touched).
	local function shuffled(items, random)
		local order = table.clone(items)
		-- TS: for (let i = order.length - 1; i > 0; i--) with 0-based i and j.
		for i = #order - 1, 1, -1 do
			local j = math.min(i, math.floor(random() * (i + 1)))
			order[i + 1], order[j + 1] = order[j + 1], order[i + 1]
		end
		return order
	end

	-- What the player bought on `day` (nothing, if the profile's shop day is another one).
	local function boughtOn(profile, day)
		return if profile.shop.day == day then profile.shop.bought else {}
	end

	-- Everything on sale for this player on this day, the skin of the day first.
	-- Offer: `{ id, kind = "skin", skin, price, listPrice, daily, left (nil: no limit), limitKey (nil: no limit) }`.
	function S.shopOffers(profile, day)
		local bought = boughtOn(profile, day)
		local missing = S.filter(S.SKIN_IDS, function(id)
			return not S.ownsSkin(profile, id)
		end)
		local offers = {}

		-- The skin of the day: the same all day for a player, different for each player. Once bought it
		-- stays on the shelf as sold: without this, a new one would be drawn from what is left and the
		-- "one a day" would be as many as the Sementes allow.
		local prefix = `daily:{day}:skin:`
		-- TS takes the first matching key in insertion order; keys are sorted here (Luau tables have
		-- no order). There is only ever one such key per day.
		local sold = nil
		local keys = {}
		for key in bought do
			if type(key) == "string" then
				table.insert(keys, key)
			end
		end
		table.sort(keys)
		for _, key in keys do
			if string.sub(key, 1, #prefix) == prefix then
				sold = string.sub(key, #prefix + 1)
				break
			end
		end
		-- The draw is an order of the whole catalog, and the offer is the first one the player still
		-- lacks: getting some other skin during the day does not change it.
		local random = seeded(`{profile.id}:{day}`)
		local dailySkin
		if S.isSkinId(sold) then
			dailySkin = sold
		else
			dailySkin = S.find(shuffled(S.SKIN_IDS, random), function(id)
				return table.find(missing, id) ~= nil
			end)
		end
		if dailySkin then
			local listPrice = S.SKIN_PRICES[S.SKINS[dailySkin].rarity]
			local id = `{prefix}{dailySkin}`
			table.insert(offers, {
				id = id,
				kind = "skin",
				skin = dailySkin,
				price = S.round(listPrice * (1 - S.DAILY_SKIN_DISCOUNT)),
				listPrice = listPrice,
				daily = true,
				left = math.max(0, 1 - (bought[id] or 0)),
				limitKey = id,
			})
		end
		for _, skin in missing do
			local price = S.SKIN_PRICES[S.SKINS[skin].rarity]
			table.insert(offers, {
				id = `skin:{skin}`,
				kind = "skin",
				skin = skin,
				price = price,
				listPrice = price,
				daily = false,
				left = nil,
				limitKey = nil,
			})
		end
		return offers
	end

	-- Buys `offerId` on `day`: pays the Sementes Mágicas, counts it against the day's limit and hands
	-- over the skin, all in one new profile. When it cannot be bought, nothing changes and the outcome
	-- says why. Returns `{ profile }` or `{ refusal }` (the other field is nil).
	function S.purchase(profile, offerId, day)
		local offer = S.find(S.shopOffers(profile, day), function(o)
			return o.id == offerId
		end)
		if not offer then
			return { profile = nil, refusal = "unknown-offer" }
		end
		if offer.left == 0 then
			return { profile = nil, refusal = "sold-out" }
		end
		if profile.magicSeeds < offer.price then
			return { profile = nil, refusal = "not-enough-magic-seeds" }
		end
		local bought = table.clone(boughtOn(profile, day))
		if offer.limitKey then
			bought[offer.limitKey] = (bought[offer.limitKey] or 0) + 1
		end
		local nextProfile = table.clone(profile)
		nextProfile.magicSeeds = profile.magicSeeds - offer.price
		nextProfile.shop = { day = day, bought = bought }
		return { profile = S.grantSkin(nextProfile, offer.skin), refusal = nil }
	end

	-- The profile after buying `offerId`, or nil when it cannot be bought.
	function S.buyOffer(profile, offerId, day)
		return S.purchase(profile, offerId, day).profile
	end

	-- Why `offerId` cannot be bought now, or nil when it can.
	function S.purchaseRefusal(profile, offerId, day)
		return S.purchase(profile, offerId, day).refusal
	end

	local function whole(n)
		if type(n) == "number" and n == n and n ~= math.huge and n >= 0 then
			return math.floor(n)
		end
		return 0
	end

	-- Rebuilds the offers received from the network: known skins, whole numbers, short ids.
	function S.sanitizeOffers(raw)
		if type(raw) ~= "table" then
			return {}
		end
		local offers = {}
		for i = 1, math.min(#raw, 200) do
			local r = raw[i]
			if
				type(r) == "table"
				and type(r.id) == "string"
				and utf16Length(r.id) <= 96
				and r.kind == "skin"
				and S.isSkinId(r.skin)
			then
				table.insert(offers, {
					id = r.id,
					kind = "skin",
					skin = r.skin,
					price = whole(r.price),
					listPrice = whole(r.listPrice),
					daily = r.daily == true,
					left = if r.left == nil then nil else whole(r.left),
					limitKey = if type(r.limitKey) == "string" and utf16Length(r.limitKey) <= 96 then r.limitKey else nil,
				})
			end
		end
		return offers
	end

	function S.isPurchaseRefusal(value)
		return value == "unknown-offer" or value == "sold-out" or value == "not-enough-magic-seeds"
	end
end
