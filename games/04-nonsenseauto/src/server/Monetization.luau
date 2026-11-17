-- Developer products (ProcessReceipt) and pass purchase side effects.
-- Receipts are idempotent: a purchase id is granted once and saved before confirming.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)

local Economy = require(script.Parent.Economy)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)
local Metrics = require(script.Parent.Metrics)
local Retention = require(script.Parent.Retention)

local MonetizationService = {}

local MAX_RECEIPTS = 100

local function productById(id: number): Monetization.Product?
	for _, product in Monetization.PRODUCTS do
		if product.id == id then
			return product
		end
	end
	return nil
end

local function pruneReceipts(receipts: { [string]: number })
	local list = {}
	for id, time in receipts do
		table.insert(list, { id = id, time = time })
	end
	if #list <= MAX_RECEIPTS then
		return
	end
	table.sort(list, function(a, b)
		return a.time > b.time
	end)
	for i = MAX_RECEIPTS + 1, #list do
		receipts[list[i].id] = nil
	end
end

local function grant(player: Player, data: PlayerData.Data, product: Monetization.Product)
	if product.coinsSeconds then
		Economy.grantReward(player, { coinsSeconds = product.coinsSeconds, minCoins = product.minCoins }, product.key)
	elseif product.boostMinutes then
		Economy.grantReward(player, { boostMinutes = product.boostMinutes }, product.key)
	elseif product.doubleOffline then
		-- Nothing pending (e.g. receipt retried after the claim): never take Robux for
		-- nothing, pay 10 minutes of income instead.
		if Retention.claimOffline(player, 2) <= 0 then
			Economy.grantReward(player, { coinsSeconds = 600, minCoins = 2_000 }, product.key)
		end
	elseif product.starterPack then
		data.starterPack = true
		local pack = Monetization.STARTER_PACK
		Economy.grantReward(player, {
			coins = pack.coins,
			boostMinutes = pack.boostMinutes,
			character = pack.character,
		}, product.key)
	end
end

local function processReceipt(info): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local data = player and PlayerData.get(player)
	if not player or not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(info.PurchaseId)
	if not data.receipts[purchaseId] then
		local product = productById(info.ProductId)
		if not product then
			warn("[Monetization] unknown product", info.ProductId)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if product.starterPack and data.starterPack then
			-- Already owned (bought twice in a race): give its value as cash instead.
			Economy.grantReward(player, { coins = Monetization.STARTER_PACK.coins }, product.key)
		else
			grant(player, data, product)
		end
		data.receipts[purchaseId] = os.time()
		Metrics.purchase(info.CurrencySpent)
		Metrics.add("purchase_" .. product.key)
		pruneReceipts(data.receipts)
		Net.notify(player, "Notify_Purchase", nil, "success")
	end
	-- Confirm only once the receipt is safely stored. A retry finds the id and skips granting.
	if PlayerData.saveNow(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function MonetizationService.init()
	MarketplaceService.ProcessReceipt = processReceipt
end

return MonetizationService
