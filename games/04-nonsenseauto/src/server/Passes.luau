-- Game pass ownership cache.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)

local Passes = {}

local owned: { [Player]: { [string]: boolean } } = {}
local changedCallbacks: { (Player) -> () } = {}

local purchaseHook: (robux: number?, key: string) -> () = function(_robux, _key) end

local function passById(id: number)
	for _, pass in Monetization.PASSES do
		if pass.id == id then
			return pass
		end
	end
	return nil
end

function Passes.has(player: Player, key: string): boolean
	local set = owned[player]
	return set ~= nil and set[key] == true
end

function Passes.list(player: Player): { [string]: boolean }
	return owned[player] or {}
end

function Passes.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

local function setOwned(player: Player, key: string)
	owned[player] = owned[player] or {}
	owned[player][key] = true
	if key == "VIP" then
		player:SetAttribute("VIP", true)
	end
	for _, callback in changedCallbacks do
		task.spawn(callback, player)
	end
end

-- Loads ownership for one player (yields). Call before the first state push.
-- Returns false if any ownership check failed (the result may be missing passes).
function Passes.load(player: Player): boolean
	owned[player] = owned[player] or {}
	local complete = true
	for _, pass in Monetization.PASSES do
		if pass.id > 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
			if not ok then
				complete = false
			elseif has then
				owned[player][pass.key] = true
				if pass.key == "VIP" then
					player:SetAttribute("VIP", true)
				end
			end
		end
	end
	return complete
end

-- Set by the bootstrap so Metrics can count pass purchases (Passes loads before PlayerData).
function Passes.onPurchase(callback: (robux: number?, key: string) -> ())
	purchaseHook = callback
end

function Passes.init()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		local pass = passById(passId)
		if pass then
			setOwned(player, pass.key)
			task.spawn(function()
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfo(passId, Enum.InfoType.GamePass)
				end)
				purchaseHook(if ok and info then info.PriceInRobux else nil, pass.key)
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)
end

return Passes
