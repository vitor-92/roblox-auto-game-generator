-- Core economy: multipliers, income ticks, vault, owned characters, rewards and state sync.
-- Every value is decided here; the client only displays.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Characters = require(Shared.Config.Characters)
local EconomyConfig = require(Shared.Config.Economy)
local Monetization = require(Shared.Config.Monetization)
local Rarities = require(Shared.Config.Rarities)
local Format = require(Shared.Format)
local Pricing = require(Shared.Pricing)

local Net = require(script.Parent.Net)
local Passes = require(script.Parent.Passes)
local PlayerData = require(script.Parent.PlayerData)
local Social = require(script.Parent.Social)

type Data = PlayerData.Data
type OwnedCharacter = PlayerData.OwnedCharacter

local Economy = {}

local actionCallbacks: { (Player, string, number, any) -> () } = {}
local charactersChangedCallbacks: { (Player) -> () } = {}
local stateExtenders: { (Player, Data, { [string]: any }) -> () } = {}
local loaded: { [Player]: boolean } = {}

-- Hooks -----------------------------------------------------------------------

-- kind: "buy", "buyRare", "collect", "fuse", "rebirth", "playMinutes"
function Economy.onAction(callback: (Player, string, number, any) -> ())
	table.insert(actionCallbacks, callback)
end

function Economy.action(player: Player, kind: string, amount: number, extra: any?)
	for _, callback in actionCallbacks do
		task.spawn(callback, player, kind, amount, extra)
	end
end

function Economy.onCharactersChanged(callback: (Player) -> ())
	table.insert(charactersChangedCallbacks, callback)
end

function Economy.extendState(callback: (Player, Data, { [string]: any }) -> ())
	table.insert(stateExtenders, callback)
end

-- Multipliers -----------------------------------------------------------------

function Economy.boostRemaining(data: Data, kind: string): number
	return math.max(0, (data.boosts[kind] or 0) - os.time())
end

function Economy.addBoost(data: Data, kind: string, minutes: number)
	local start = math.max(os.time(), data.boosts[kind] or 0)
	data.boosts[kind] = start + math.floor(minutes * 60)
end

function Economy.completedRarities(data: Data): { string }
	local done = {}
	for _, rarity in Rarities.list do
		local list = Characters.byRarity[rarity.key] or {}
		local complete = #list > 0
		for _, character in list do
			if not data.index[character.id] then
				complete = false
				break
			end
		end
		if complete then
			table.insert(done, rarity.key)
		end
	end
	return done
end

export type Breakdown = {
	total: number,
	rebirth: number,
	vip: number,
	boost: number,
	friends: number,
	premium: number,
	group: number,
	index: number,
}

function Economy.multiplier(player: Player, data: Data, ignoreBoost: boolean?): Breakdown
	local rebirth = 1 + data.rebirths * EconomyConfig.REBIRTH_INCOME_BONUS
	local vip = if Passes.has(player, "VIP") then Monetization.VIP_CASH_MULT else 1
	local boost = if not ignoreBoost and Economy.boostRemaining(data, "cash2x") > 0
		then Monetization.BOOST_CASH_MULT
		else 1
	local friends = Social.friendBonus(player)
	local premium = if Social.isPremium(player) then EconomyConfig.PREMIUM_BONUS else 0
	local group = if Social.inGroup(player) then EconomyConfig.GROUP_BONUS else 0
	local index = #Economy.completedRarities(data) * EconomyConfig.INDEX_RARITY_BONUS
	return {
		total = rebirth * vip * boost * (1 + friends + premium + group + index),
		rebirth = rebirth,
		vip = vip,
		boost = boost,
		friends = friends,
		premium = premium,
		group = group,
		index = index,
	}
end

function Economy.incomePerSecond(player: Player, data: Data, ignoreBoost: boolean?): number
	return Pricing.baseIncome(data.characters) * Economy.multiplier(player, data, ignoreBoost).total
end

-- Pedestals / characters ------------------------------------------------------

function Economy.maxPedestals(player: Player, data: Data): number
	return Pricing.maxPedestals(data.rebirths, data.pedestalsBought, Passes.has(player, "ExtraPedestals"))
end

function Economy.freeSlot(player: Player, data: Data): number?
	local used = {}
	for _, owned in data.characters do
		used[owned.slot] = true
	end
	for slot = 1, Economy.maxPedestals(player, data) do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

function Economy.findCharacter(data: Data, uid: number): (OwnedCharacter?, number?)
	for i, owned in data.characters do
		if owned.uid == uid then
			return owned, i
		end
	end
	return nil, nil
end

function Economy.charactersChanged(player: Player)
	for _, callback in charactersChangedCallbacks do
		task.spawn(callback, player)
	end
	Economy.pushState(player)
end

-- Adds a character to the first free pedestal. Returns nil when the base is full.
function Economy.addCharacter(player: Player, id: string, mutation: string, size: string): OwnedCharacter?
	local data = PlayerData.get(player)
	if not data or not Characters.byId[id] then
		return nil
	end
	local slot = Economy.freeSlot(player, data)
	if not slot then
		return nil
	end
	local owned: OwnedCharacter = { uid = data.nextUid, id = id, mutation = mutation, size = size, slot = slot }
	data.nextUid += 1
	table.insert(data.characters, owned)

	local isNew = not data.index[id]
	data.index[id] = true
	data.index[id .. "|" .. mutation] = true
	if isNew then
		Net.fire("Effect", player, "NewCharacter", { id = id, mutation = mutation })
	end
	Economy.charactersChanged(player)
	return owned
end

function Economy.removeCharacter(player: Player, uid: number): OwnedCharacter?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local owned, i = Economy.findCharacter(data, uid)
	if owned and i then
		table.remove(data.characters, i)
		Economy.charactersChanged(player)
	end
	return owned
end

-- Coins / rewards ---------------------------------------------------------------

function Economy.spend(player: Player, data: Data, amount: number, sku: string): boolean
	if amount < 0 or data.coins < amount then
		return false
	end
	data.coins -= amount
	pcall(
		AnalyticsService.LogEconomyEvent,
		AnalyticsService,
		player,
		Enum.AnalyticsEconomyFlowType.Sink,
		"Coins",
		amount,
		data.coins,
		Enum.AnalyticsEconomyTransactionType.Shop.Name,
		sku
	)
	return true
end

export type Reward = {
	coinsSeconds: number?,
	minCoins: number?,
	coins: number?,
	boostMinutes: number?,
	character: { id: string, mutation: string }?,
}

-- Grants a reward and returns a summary the client can display.
function Economy.grantReward(player: Player, reward: Reward, source: string): { [string]: any }
	local data = PlayerData.get(player)
	if not data then
		return {}
	end
	local summary = {}
	local coins = reward.coins or 0
	if reward.coinsSeconds then
		local income = Economy.incomePerSecond(player, data, true)
		coins += math.max(reward.minCoins or 0, math.floor(income * reward.coinsSeconds))
	end
	if reward.boostMinutes then
		Economy.addBoost(data, "cash2x", reward.boostMinutes)
		summary.boostMinutes = reward.boostMinutes
	end
	if reward.character then
		local owned = Economy.addCharacter(player, reward.character.id, reward.character.mutation, "Normal")
		if owned then
			summary.character = { id = owned.id, mutation = owned.mutation }
		else
			-- Base full: pay the character's value instead.
			coins += Pricing.conveyorPrice(reward.character.id, reward.character.mutation)
		end
	end
	if coins > 0 then
		data.coins += coins
		summary.coins = coins
		pcall(
			AnalyticsService.LogEconomyEvent,
			AnalyticsService,
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			"Coins",
			coins,
			data.coins,
			Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
			source
		)
	end
	Net.fire("Effect", player, "Reward", summary)
	Economy.pushState(player)
	return summary
end

function Economy.collectVault(player: Player): number
	local data = PlayerData.get(player)
	if not data or data.vault < 1 then
		return 0
	end
	local amount = math.floor(data.vault)
	data.coins += amount
	data.vault -= amount
	data.stats.collected += 1
	Net.fire("Effect", player, "Collect", { amount = amount })
	Economy.action(player, "collect", 1)
	Economy.pushUpdate(player)
	return amount
end

-- State sync --------------------------------------------------------------------

local function updateLeaderstats(player: Player, data: Data)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return
	end
	local cash = leaderstats:FindFirstChild("💰")
	if cash and cash:IsA("StringValue") then
		cash.Value = Format.short(data.coins)
	end
	local rebirths = leaderstats:FindFirstChild("Rebirths")
	if rebirths and rebirths:IsA("IntValue") then
		rebirths.Value = data.rebirths
	end
end

-- precomputed: the tick loop passes the multiplier it already computed this tick.
function Economy.pushUpdate(player: Player, precomputed: Breakdown?)
	local data = PlayerData.get(player)
	if not data or not loaded[player] then
		return
	end
	local mult = precomputed or Economy.multiplier(player, data)
	Net.fire("Update", player, {
		coins = data.coins,
		vault = data.vault,
		incomePerSecond = Pricing.baseIncome(data.characters) * mult.total,
		multiplier = mult.total,
		boostRemaining = Economy.boostRemaining(data, "cash2x"),
	})
	updateLeaderstats(player, data)
end

function Economy.pushState(player: Player)
	local data = PlayerData.get(player)
	if not data or not loaded[player] then
		return
	end
	local mult = Economy.multiplier(player, data)
	local state: { [string]: any } = {
		coins = data.coins,
		vault = data.vault,
		totalEarned = data.totalEarned,
		rebirths = data.rebirths,
		rebirthCost = EconomyConfig.rebirthCost(data.rebirths),
		incomePerSecond = Pricing.baseIncome(data.characters) * mult.total,
		multiplier = mult.total,
		breakdown = mult,
		boostRemaining = Economy.boostRemaining(data, "cash2x"),
		characters = data.characters,
		maxPedestals = Economy.maxPedestals(player, data),
		pedestalsBought = data.pedestalsBought,
		pedestalPrice = if data.pedestalsBought < EconomyConfig.MAX_BOUGHT_PEDESTALS
			then EconomyConfig.pedestalPrice(data.pedestalsBought)
			else nil,
		index = data.index,
		completedRarities = Economy.completedRarities(data),
		passes = Passes.list(player),
		starterPack = data.starterPack,
		offlinePending = data.offlinePending,
		tutorialStep = data.tutorialStep,
		settings = data.settings,
	}
	for _, extend in stateExtenders do
		extend(player, data, state)
	end
	Net.fire("State", player, state)
	updateLeaderstats(player, data)
end

-- Init ----------------------------------------------------------------------------

local function createLeaderstats(player: Player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local cash = Instance.new("StringValue")
	cash.Name = "💰"
	cash.Parent = leaderstats
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Rebirths"
	rebirths.Parent = leaderstats
	leaderstats.Parent = player
end

function Economy.init()
	PlayerData.onLoaded(function(player, data)
		local passesComplete = Passes.load(player)
		createLeaderstats(player)
		-- Drop characters sitting on slots the player no longer has (e.g. pass revoked).
		-- Only when every pass check succeeded: a transient MarketplaceService failure
		-- must not look like a revoked ExtraPedestals pass and delete characters.
		if passesComplete then
			local max = Economy.maxPedestals(player, data)
			for i = #data.characters, 1, -1 do
				if data.characters[i].slot > max then
					table.remove(data.characters, i)
				end
			end
		end
	end)

	Passes.onChanged(function(player)
		Economy.charactersChanged(player)
	end)
	Social.onChanged(function(player)
		Economy.pushState(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		loaded[player] = nil
	end)

	-- Studio-only test hook: never registered in live servers.
	if RunService:IsStudio() then
		Net.handle("debug", 0, function(player, payload)
			local data = PlayerData.get(player)
			if not data or typeof(payload) ~= "table" then
				return false
			end
			if payload.coins then
				data.coins += payload.coins
			end
			if payload.character then
				Economy.addCharacter(player, payload.character, payload.mutation or "None", payload.size or "Normal")
			end
			if payload.boost then
				Economy.addBoost(data, "cash2x", payload.boost)
			end
			if payload.reset then
				data.coins = EconomyConfig.STARTING_COINS
			end
			Economy.pushState(player)
			return true
		end)
	end

	task.spawn(function()
		while true do
			task.wait(EconomyConfig.TICK_SECONDS)
			for player, data in PlayerData.all() do
				if loaded[player] then
					local mult = Economy.multiplier(player, data)
					local gain = Pricing.baseIncome(data.characters) * mult.total * EconomyConfig.TICK_SECONDS
					if Passes.has(player, "AutoCollect") then
						data.coins += gain
					else
						data.vault += gain
					end
					data.totalEarned += gain
					data.stats.timePlayed += EconomyConfig.TICK_SECONDS
					Economy.pushUpdate(player, mult)
				end
			end
		end
	end)
end

-- Called after every module's onLoaded work so the first state is complete.
function Economy.markLoaded(player: Player)
	loaded[player] = true
	Economy.charactersChanged(player)
end

return Economy
