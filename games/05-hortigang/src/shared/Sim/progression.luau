--!nocheck
-- Port of packages/sim/src/progression.ts
-- Progression (game design section 9). Every character grows from level 1 to 30
-- with its own upgrade tokens, which only come from playing (the Caixote da Feira
-- opened at the end of each online match). A level is worth +1% life and damage
-- (`levelPower`). Sementes Mágicas, the account's coin, only buy cosmetics
-- (shop.luau): nothing that can be paid for ever raises a level.
--
-- The server awards chests and applies upgrades (it saw the match and owns the
-- profile); these are just the rules. Randomness comes from the caller, so the
-- rules stay pure and testable.
--
-- Profiles are plain tables: `name`, `ranked` and a character's `skin` are absent when null.
return function(S)
	S.MAX_LEVEL = 30
	-- Life and damage gained per level above 1 (level 30: +29%).
	S.POWER_PER_LEVEL = 0.01

	local function isFiniteNumber(n)
		return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
	end

	function S.clampLevel(level)
		if isFiniteNumber(level) then
			return math.max(1, math.min(S.MAX_LEVEL, math.floor(level)))
		end
		return 1
	end

	-- Multiplier on life and damage of a character at `level`.
	function S.levelPower(level)
		return 1 + S.POWER_PER_LEVEL * (S.clampLevel(level) - 1)
	end

	-- What going from `level` to the next one costs, in that character's tokens; nil at the max level.
	function S.upgradeCost(level)
		local from = S.clampLevel(level)
		if from >= S.MAX_LEVEL then
			return nil
		end
		return { tokens = 4 + 2 * from }
	end

	function S.newProfile(id)
		return {
			id = id,
			name = nil,
			nameChanges = 0,
			characters = {},
			skins = {},
			magicSeeds = 0,
			shop = { day = 0, bought = {} },
			matches = 0,
			wins = 0,
			ranked = nil,
		}
	end

	function S.progressOf(profile, character)
		local entry = profile.characters[character]
		if entry ~= nil then
			return entry
		end
		return { level = 1, tokens = 0, skin = nil }
	end

	function S.characterLevel(profile, character)
		return S.progressOf(profile, character).level
	end
	function S.characterTokens(profile, character)
		return S.progressOf(profile, character).tokens
	end

	-- Whether the profile has the tokens the next level of `character` costs.
	function S.canUpgrade(profile, character)
		local entry = S.progressOf(profile, character)
		local cost = S.upgradeCost(entry.level)
		return cost ~= nil and entry.tokens >= cost.tokens
	end

	-- Spends tokens for one more level of `character`; nil when it cannot.
	function S.upgrade(profile, character)
		if not S.canUpgrade(profile, character) then
			return nil
		end
		local entry = S.progressOf(profile, character)
		local cost = S.upgradeCost(entry.level)
		local nextEntry = table.clone(entry)
		nextEntry.level = entry.level + 1
		nextEntry.tokens = entry.tokens - cost.tokens
		local characters = table.clone(profile.characters)
		characters[character] = nextEntry
		local out = table.clone(profile)
		out.characters = characters
		return out
	end

	-- ---------------------------------------------------------------------------------------------
	-- Skins (catalog in skins.luau)

	-- A character's common skin unlocks for free at this level; every skin can also be bought in the shop.
	S.COMMON_SKIN_LEVEL = 10

	-- Whether the profile has this skin: bought it (or got it before chests stopped bringing skins), or it is common and the level is there.
	function S.ownsSkin(profile, skin)
		local def = S.SKINS[skin]
		if table.find(profile.skins, skin) then
			return true
		end
		return def.rarity == "common" and S.characterLevel(profile, def.character) >= S.COMMON_SKIN_LEVEL
	end

	-- The skin this profile wears on `character` (nil: the original look), if it still has it.
	function S.wornSkin(profile, character)
		local entry = profile.characters[character]
		local skin = entry and entry.skin
		if skin and S.SKINS[skin].character == character and S.ownsSkin(profile, skin) then
			return skin
		end
		return nil
	end

	-- Picks the skin worn on `character` (nil: the original look); returns nil when it cannot.
	function S.chooseSkin(profile, character, skin)
		if skin ~= nil and (S.SKINS[skin].character ~= character or not S.ownsSkin(profile, skin)) then
			return nil
		end
		local entry = table.clone(S.progressOf(profile, character))
		entry.skin = skin
		local characters = table.clone(profile.characters)
		characters[character] = entry
		local out = table.clone(profile)
		out.characters = characters
		return out
	end

	-- Adds a skin to the profile (bought in the shop).
	function S.grantSkin(profile, skin)
		if table.find(profile.skins, skin) then
			return profile
		end
		local skins = table.clone(profile.skins)
		table.insert(skins, skin)
		local out = table.clone(profile)
		out.skins = skins
		return out
	end

	-- ---------------------------------------------------------------------------------------------
	-- Chests

	S.CHEST_RARITIES = { "common", "rare", "golden" }

	-- The chest kinds: how often each comes (`chance`, the rest is common), how much more it holds,
	-- and how many other characters also get tokens from it.
	S.CHESTS = {
		common = { name = "Caixote da Feira", chance = 0, multiplier = 1, extraCharacters = 0 },
		rare = { name = "Caixote do Fazendeiro", chance = 0.12, multiplier = 2, extraCharacters = 1 },
		golden = { name = "Cesta Dourada", chance = 0.03, multiplier = 4, extraCharacters = 2 },
	}

	-- Tokens of the character played: base (plus a random 0..TOKENS_RANDOM), winning, and knockouts (capped).
	S.TOKENS_BASE = 6
	S.TOKENS_RANDOM = 4
	S.TOKENS_WIN = 4
	S.TOKENS_PER_KNOCKOUT = 1
	S.MAX_KNOCKOUTS_FOR_TOKENS = 5
	-- Tokens each extra character gets from a rare or golden chest (before the multiplier).
	S.EXTRA_CHARACTER_TOKENS = 5

	-- Sementes Mágicas in a chest: one a match (times the chest's multiplier, ~1.2 on average), won or
	-- lost. Few on purpose: US$ 1 buys 100 (shop.luau), so a skin is ~80 to ~165 matches of patience.
	S.MAGIC_SEEDS_PER_MATCH = 1
	-- Tokens of a character at the max level are useless: every this many become one Semente Mágica.
	S.TOKENS_PER_MAGIC_SEED = 10

	function S.isChestRarity(value)
		return table.find(S.CHEST_RARITIES, value) ~= nil
	end

	-- The chest for a player who saw a match to the end with `character`. `random` returns numbers
	-- in [0, 1) (the server's random source; the sim's own RNG is for the match only). Chests never
	-- bring skins: those are bought. A training chest (against bots) brings tokens only, so bots
	-- cannot be farmed for Sementes Mágicas.
	function S.rollChest(character, result, random, options)
		options = options or {}
		local roll = random()
		local rarity = if roll < S.CHESTS.golden.chance
			then "golden"
			elseif roll < S.CHESTS.golden.chance + S.CHESTS.rare.chance then "rare"
			else "common"
		local chest = S.CHESTS[rarity]
		local multiplier, extraCharacters = chest.multiplier, chest.extraCharacters
		local knockouts = math.min(S.MAX_KNOCKOUTS_FOR_TOKENS, math.max(0, math.floor(result.knockouts)))
		local function pick(max)
			return math.min(max, math.floor(random() * (max + 1)))
		end
		local tokens = {
			[character] = (S.TOKENS_BASE + pick(S.TOKENS_RANDOM) + (if result.won then S.TOKENS_WIN else 0) + knockouts * S.TOKENS_PER_KNOCKOUT)
				* multiplier,
		}
		local others = S.filter(S.CHARACTER_IDS, function(id)
			return id ~= character
		end)
		local i = 0
		while i < extraCharacters and #others > 0 do
			-- TS: others.splice(index, 1) with a 0-based index.
			local index = math.min(#others - 1, math.floor(random() * #others))
			local other = table.remove(others, index + 1)
			tokens[other] = S.EXTRA_CHARACTER_TOKENS * multiplier
			i += 1
		end
		local magicSeeds = if options.training then 0 else S.MAGIC_SEEDS_PER_MATCH * multiplier
		return { rarity = rarity, tokens = tokens, magicSeeds = magicSeeds }
	end

	-- Adds a finished match and its chest to the profile (returns a new one). Tokens of a character
	-- already at the max level would be useless, so every TOKENS_PER_MAGIC_SEED of them become a
	-- Semente Mágica (the rest waits on the character for the next ones).
	-- `reward` is `{ character, won, chest }`.
	function S.applyMatch(profile, reward)
		local characters = table.clone(profile.characters)
		local magicSeeds = profile.magicSeeds + reward.chest.magicSeeds
		for _, id in S.CHARACTER_IDS do
			local got = reward.chest.tokens[id] or 0
			if got > 0 then
				local entry = S.progressOf(profile, id)
				local tokens = entry.tokens + got
				if entry.level >= S.MAX_LEVEL then
					magicSeeds += math.floor(tokens / S.TOKENS_PER_MAGIC_SEED)
					tokens %= S.TOKENS_PER_MAGIC_SEED
				end
				local nextEntry = table.clone(entry)
				nextEntry.tokens = tokens
				characters[id] = nextEntry
			end
		end
		local out = table.clone(profile)
		out.characters = characters
		out.magicSeeds = magicSeeds
		out.matches = profile.matches + 1
		out.wins = profile.wins + (if reward.won then 1 else 0)
		return out
	end

	-- ---------------------------------------------------------------------------------------------
	-- Name changes

	-- Sementes Mágicas a name change costs, from the second change on (picking the first name and the first change are free).
	S.NAME_CHANGE_PRICE = 100

	-- What changing the name costs now.
	function S.nameChangeCost(profile)
		return if profile.name == nil or profile.nameChanges == 0 then 0 else S.NAME_CHANGE_PRICE
	end

	-- Gives the profile a name (already checked by `checkName` and for uniqueness): the first pick and the
	-- first change are free, every change after costs NAME_CHANGE_PRICE. Nil when the Sementes Mágicas are
	-- not enough. The same name again changes nothing and costs nothing.
	function S.rename(profile, name)
		if profile.name == name then
			return profile
		end
		local cost = S.nameChangeCost(profile)
		if profile.magicSeeds < cost then
			return nil
		end
		local out = table.clone(profile)
		out.name = name
		out.magicSeeds = profile.magicSeeds - cost
		out.nameChanges = if profile.name == nil then profile.nameChanges else profile.nameChanges + 1
		return out
	end

	-- ---------------------------------------------------------------------------------------------
	-- Storage

	-- The level a character had in the first progression (XP, levels 1 to 10), kept when converting.
	function S.legacyLevel(xp)
		local level = 1
		local rest = math.max(0, math.floor(xp))
		while level < 10 and rest >= 100 + (level - 1) * 50 do
			rest -= 100 + (level - 1) * 50
			level += 1
		end
		return level
	end

	-- Feijões (the coin before the Sementes Mágicas, until 13/11) per Semente Mágica, when converting.
	S.BEANS_PER_MAGIC_SEED = 6

	-- A count read from storage or the network: a whole number, 0 when it is anything else.
	local function count(n)
		if isFiniteNumber(n) and n >= 0 then
			return math.floor(n)
		end
		return 0
	end

	-- JS string `.length` (UTF-16 units).
	local function utf16Length(s)
		local n = utf8.len(s)
		if n == nil then
			return #s
		end
		for _, cp in utf8.codes(s) do
			if cp >= 0x10000 then
				n += 1
			end
		end
		return n
	end

	local function asRecord(raw)
		return if type(raw) == "table" then raw else {}
	end

	-- Rebuilds a chest received from the network: known characters and rarities, whole numbers.
	function S.sanitizeChest(raw)
		local r = asRecord(raw)
		local given = asRecord(r.tokens)
		local tokens = {}
		for _, id in S.CHARACTER_IDS do
			if count(given[id]) > 0 then
				tokens[id] = count(given[id])
			end
		end
		return { rarity = if S.isChestRarity(r.rarity) then r.rarity else "common", tokens = tokens, magicSeeds = count(r.magicSeeds) }
	end

	-- Most counters a shop day can hold (the limit keys are few; anything else is junk).
	local MAX_SHOP_KEYS = 16

	local function sanitizeShop(raw)
		local r = asRecord(raw)
		local bought = {}
		if type(r.bought) == "table" then
			-- JS keeps the first 16 keys in insertion order; Luau tables have no order, so the
			-- first 16 string keys in sorted order are kept instead (only matters past 16 keys).
			local keys = {}
			for key in r.bought do
				if type(key) == "string" then
					table.insert(keys, key)
				end
			end
			table.sort(keys)
			for i = 1, math.min(#keys, MAX_SHOP_KEYS) do
				local key = keys[i]
				local value = r.bought[key]
				if utf16Length(key) <= 64 and count(value) > 0 then
					bought[key] = count(value)
				end
			end
		end
		return { day = count(r.day), bought = bought }
	end

	-- Rebuilds a profile read from storage (or the network), dropping anything unknown or malformed.
	-- Profiles from before the tokens (until 13/11) are converted: a character's seeds become its
	-- tokens one for one, Feijões become Sementes Mágicas (BEANS_PER_MAGIC_SEED each, the same ratio
	-- as what a match gives), and the stored compost and the hats are dropped.
	function S.sanitizeProfile(raw, id)
		local r = asRecord(raw)
		local profile = S.newProfile(id)
		-- A name the rules no longer allow (the filter grew) is dropped: the player picks another one.
		local name = if type(r.name) == "string" then S.checkName(r.name) else nil
		profile.name = if name and name.name ~= nil then name.name else nil
		profile.nameChanges = count(r.nameChanges)
		profile.ranked = S.sanitizeRanked(r.ranked)
		profile.matches = count(r.matches)
		profile.wins = count(r.wins)
		profile.magicSeeds = if type(r.magicSeeds) == "number"
			then count(r.magicSeeds)
			else math.floor(count(r.beans) / S.BEANS_PER_MAGIC_SEED)
		profile.shop = sanitizeShop(r.shop)
		if type(r.skins) == "table" then
			local skins = {}
			for i = 1, #r.skins do
				local skin = r.skins[i]
				if S.isSkinId(skin) and not table.find(skins, skin) then
					table.insert(skins, skin)
				end
			end
			profile.skins = skins
		end
		local characters = asRecord(r.characters)
		for _, character in S.CHARACTER_IDS do
			local entry = characters[character]
			if type(entry) == "table" then
				-- Profiles from the XP era have `xp` and no `level`: they keep the level they had.
				local level = if type(entry.level) == "number" then S.clampLevel(entry.level) else S.legacyLevel(count(entry.xp))
				profile.characters[character] = {
					level = level,
					tokens = count(if type(entry.tokens) == "number" then entry.tokens else entry.seeds),
					-- A skin of another character (or one that no longer exists) is dropped.
					skin = if S.isSkinId(entry.skin) and S.SKINS[entry.skin].character == character then entry.skin else nil,
				}
			end
		end
		return profile
	end
end
