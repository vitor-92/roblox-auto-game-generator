--!nocheck
-- Robux packs of Sementes Mágicas (Developer Products). Product ids are filled in
-- after the products exist in the universe (Creator Hub > Monetization > Developer
-- Products); packs with id 0 are hidden from the shop.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local S = require(ReplicatedStorage.Shared.Sim)
local Profiles = require(script.Parent.Profiles)

local Products = {}

-- pack id (S.MAGIC_SEED_PACKS) -> { productId, robux }. Ids left at 0 are found by name: create
-- Developer Products in the universe whose names carry the seed count ("100 Sementes Mágicas",
-- "500 Sementes Mágicas", "1000 ...", "2000 ...") and the server picks them up with their Robux
-- price, without a republish. A non-zero id here wins over the lookup.
Products.PACKS = {
	["magic-seeds-100"] = { productId = 0, robux = 80 },
	["magic-seeds-500"] = { productId = 0, robux = 400 },
	["magic-seeds-1000"] = { productId = 0, robux = 800 },
	["magic-seeds-2000"] = { productId = 0, robux = 1600 },
}

local REFRESH_SECONDS = 300
local found = {} -- pack id -> { productId, robux } from the universe's product list
local lastLookup = -math.huge

local onCredited = function(_player, _profile, _seeds, _robux) end

function Products.onCredited(fn)
	onCredited = fn
end

-- The pack a product name is for: its first number (dots/commas as thousands) or the pack id.
local function packForName(name)
	if type(name) ~= "string" then
		return nil
	end
	local lower = string.lower(name)
	for _, pack in S.MAGIC_SEED_PACKS do
		if string.find(lower, pack.id, 1, true) then
			return pack
		end
	end
	local digits = string.match((string.gsub(name, "(%d)[%.,](%d%d%d)", "%1%2")), "%d+")
	local count = tonumber(digits)
	for _, pack in S.MAGIC_SEED_PACKS do
		if pack.magicSeeds == count then
			return pack
		end
	end
	return nil
end

-- Reads the universe's Developer Products (at most every REFRESH_SECONDS).
function Products.refresh(force)
	local now = os.clock()
	if not force and now - lastLookup < REFRESH_SECONDS then
		return
	end
	lastLookup = now
	local ok, err = pcall(function()
		local pages = MarketplaceService:GetDeveloperProductsAsync()
		local next = {}
		while true do
			for _, info in pages:GetCurrentPage() do
				local pack = packForName(info.Name)
				local id = tonumber(info.ProductId or info.DeveloperProductId)
				if pack and id and id ~= 0 and not next[pack.id] then
					next[pack.id] = { productId = id, robux = tonumber(info.PriceInRobux) or Products.PACKS[pack.id].robux }
				end
			end
			if pages.IsFinished then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
		found = next
	end)
	if not ok then
		warn("[Products] could not list Developer Products: " .. tostring(err))
	end
end

local function configOf(packId)
	local cfg = Products.PACKS[packId]
	if cfg and cfg.productId ~= 0 then
		return cfg
	end
	return found[packId]
end

local function packOf(productId)
	for _, pack in S.MAGIC_SEED_PACKS do
		local cfg = configOf(pack.id)
		if cfg and cfg.productId == productId then
			return pack
		end
	end
	-- A product created after the last lookup: look again once.
	Products.refresh(true)
	for _, pack in S.MAGIC_SEED_PACKS do
		local cfg = configOf(pack.id)
		if cfg and cfg.productId == productId then
			return pack
		end
	end
	return nil
end

-- Packs on sale, for the shop screen.
function Products.list()
	Products.refresh(false)
	local out = {}
	for _, pack in S.MAGIC_SEED_PACKS do
		local cfg = configOf(pack.id)
		if cfg then
			table.insert(out, { id = pack.id, productId = cfg.productId, robux = cfg.robux, magicSeeds = pack.magicSeeds, bonus = pack.bonus })
		end
	end
	return out
end

function Products.prompt(player, packId)
	local cfg = configOf(packId)
	if cfg then
		MarketplaceService:PromptProductPurchase(player, cfg.productId)
		return true
	end
	return false
end

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local pack = packOf(receipt.ProductId)
	if not pack then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not Profiles.load(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if Profiles.hasReceipt(player, receipt.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local seeds = pack.magicSeeds + pack.bonus
	local profile = Profiles.update(player, function(p)
		local nextProfile = table.clone(p)
		nextProfile.magicSeeds = p.magicSeeds + seeds
		return nextProfile
	end)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	Profiles.addReceipt(player, receipt.PurchaseId)
	if not Profiles.save(player.UserId) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	onCredited(player, profile, seeds, receipt.CurrencySpent)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

task.spawn(Products.refresh, true)

return Products
