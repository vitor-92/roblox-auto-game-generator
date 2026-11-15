--!strict
-- Developer products and game passes for every game.
--
-- Usage (server, after PlayerData.start):
--   Monetization.start({
--     products = { skipStage = { id = 123, grant = function(player, data) ... end } },
--     passes = { vip = { id = 456, onOwned = function(player) ... end } },
--   })
--   Monetization.promptProduct(player, "skipStage", "five_falls")
--   if Monetization.ownsPass(player, "vip") then ... end
--
-- There is a single ProcessReceipt. A purchase is granted at most once: its
-- receipt is stored in the player's profile together with the granted data
-- and saved before Roblox is told the purchase went through.
-- Product grant functions must validate first and mutate last, without
-- yielding, so a failure never leaves a half-applied grant.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Catalog = require(script.Catalog)
local Metrics = require(script.Parent.Metrics)
local PlayerData = require(script.Parent.PlayerData)
local Telemetry = require(script.Parent.Telemetry)

local Monetization = {}

local config: Catalog.Config = {}
local catalog: Catalog.Catalog = { productsById = {}, passesById = {}, missing = {} }
local ownedPasses: { [Player]: { [string]: boolean } } = {}
local started = false

local function processReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = PlayerData.waitFor(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local purchaseId = tostring(receipt.PurchaseId)
	if PlayerData.hasReceipt(player, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local name = catalog.productsById[receipt.ProductId]
	local product = name and config.products and config.products[name]
	if not product then
		warn("[Monetization] unknown product", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local ok, err = pcall(product.grant, player, data)
	if not ok then
		warn("[Monetization] grant failed", name, err)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	PlayerData.addReceipt(player, purchaseId)

	local spent = receipt.CurrencySpent or 0
	Metrics.add("robux", spent)
	Telemetry.event(player, "purchase", spent)
	Telemetry.event(player, "purchase_" .. name, spent)

	if PlayerData.save(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	-- Grant and receipt stay in memory and go out with the next save; a retry
	-- of this receipt then finds it and is acknowledged without granting again.
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function setOwned(player: Player, name: string)
	local owned = ownedPasses[player]
	if not owned or owned[name] then
		return
	end
	owned[name] = true
	local pass = config.passes and config.passes[name]
	if pass and pass.onOwned then
		task.spawn(pass.onOwned, player)
	end
end

local function loadPasses(player: Player)
	ownedPasses[player] = {}
	for passId, name in catalog.passesById do
		task.spawn(function()
			local ok, owns = pcall(
				MarketplaceService.UserOwnsGamePassAsync,
				MarketplaceService,
				player.UserId,
				passId
			)
			if ok and owns and player.Parent then
				setOwned(player, name)
			elseif not ok then
				warn("[Monetization] pass check failed", name, owns)
			end
		end)
	end
end

function Monetization.start(newConfig: Catalog.Config)
	assert(not started, "Monetization.start called twice")
	started = true
	config = newConfig
	catalog = Catalog.build(newConfig)
	if #catalog.missing > 0 then
		warn("[Monetization] not created yet:", table.concat(catalog.missing, ", "))
	end

	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local name = catalog.passesById[passId]
		if purchased and name then
			setOwned(player, name)
			Telemetry.event(player, "purchase_pass_" .. name)
			task.spawn(function()
				local ok, info = pcall(
					MarketplaceService.GetProductInfo,
					MarketplaceService,
					passId,
					Enum.InfoType.GamePass
				)
				if ok and info and info.PriceInRobux then
					Metrics.add("robux", info.PriceInRobux)
				end
			end)
		end
	end)

	Players.PlayerAdded:Connect(loadPasses)
	Players.PlayerRemoving:Connect(function(player)
		ownedPasses[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		loadPasses(player)
	end
end

function Monetization.ownsPass(player: Player, name: string): boolean
	local owned = ownedPasses[player]
	return owned ~= nil and owned[name] == true
end

-- `context` names the moment of the offer (e.g. "five_falls") so telemetry
-- can tell which offer moments convert.
function Monetization.promptProduct(player: Player, name: string, context: string?)
	local product = config.products and config.products[name]
	assert(product, `Unknown product "{name}"`)
	Telemetry.event(player, "offer_" .. name .. (if context then "_" .. context else ""))
	if product.id == 0 then
		warn("[Monetization] product not created yet:", name)
		return
	end
	MarketplaceService:PromptProductPurchase(player, product.id)
end

function Monetization.promptPass(player: Player, name: string, context: string?)
	local pass = config.passes and config.passes[name]
	assert(pass, `Unknown pass "{name}"`)
	if Monetization.ownsPass(player, name) then
		return
	end
	Telemetry.event(player, "offer_" .. name .. (if context then "_" .. context else ""))
	if pass.id == 0 then
		warn("[Monetization] pass not created yet:", name)
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, pass.id)
end

return Monetization
