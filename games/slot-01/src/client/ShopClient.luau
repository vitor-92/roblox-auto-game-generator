--!strict
-- Seed Shop window and Market selling, opened by the stall prompts. The
-- stock is computed here with the same ShopRules the server uses, so the
-- window shows it without asking the server.

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rng = require(ReplicatedStorage.CommonClient.Rng)
local UIKit = require(ReplicatedStorage.CommonClient.UIKit)
local Config = require(ReplicatedStorage.Shared.Config)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local ClientState = require(script.Parent.ClientState)

local ShopClient = {}

local openShop: () -> () = function() end

local function clock(seconds: number): string
	local total = math.max(math.ceil(seconds), 0)
	return string.format("%d:%02d", total // 60, total % 60)
end

local function sortedPlants(): { string }
	local ids = {}
	for id in Config.plants do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return Config.plants[a].cost < Config.plants[b].cost
	end)
	return ids
end

local function sell()
	local result = ClientState.invoke("SellAll")
	if not result then
		return
	end
	if result.ok then
		UIKit.notify(`Sold for {UIKit.Layout.formatNumber(result.coins)} coins!`, "success")
	elseif result.error then
		UIKit.notify(result.error, "warning", 2)
	end
end

function ShopClient.start()
	local gui = UIKit.screen("Shops", 10)
	local window = UIKit.window(gui, { title = "Seed Shop", size = UDim2.fromOffset(780, 520) })
	local title = window.frame:FindFirstChildOfClass("TextLabel")
	local order = sortedPlants()
	local shownWindow = -1

	local function render()
		for _, child in window.content:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local stats = ClientState.stats
		local now = ClientState.now()
		local current = ShopRules.window(now, Config.shop.restockSeconds)
		shownWindow = current
		local stock = ShopRules.stock(Config, Rng, current)
		for position, id in order do
			local plant = Config.plants[id]
			local left = if stats
				then ShopRules.remaining(Config, Rng, stats.shop, current, id)
				else stock[id] or 0
			local inStock = left > 0
			local affordable = stats ~= nil and stats.coins >= plant.cost
			local growText = if plant.grow >= 3600
				then `{plant.grow // 3600}h`
				elseif plant.grow >= 60 then `{plant.grow // 60} min`
				else `{plant.grow}s`
			UIKit.card(window.content, {
				title = plant.name,
				subtitle = `{string.upper(plant.rarity)}\nGrows in {growText}`
					.. (if plant.regrow then "\nRegrows!" else "")
					.. `\nSells ~{UIKit.Layout.formatNumber(plant.price)}`
					.. (if inStock then `\nIn stock: {left}` else "\nSold out"),
				action = if inStock
					then `{UIKit.Layout.formatNumber(plant.cost)} coins`
					else "Sold out",
				actionColor = if inStock and affordable
					then UIKit.theme.success
					else UIKit.theme.surface,
				order = position,
				onPress = function()
					if not inStock then
						return
					end
					local result = ClientState.invoke("BuySeed", id, 1)
					if result and not result.ok and result.error then
						UIKit.notify(result.error, "warning", 2)
					end
				end,
			})
		end
	end

	ClientState.changed:Connect(function()
		if window.isOpen() then
			render()
		end
	end)

	-- Restock timer in the title; redraw when the window rolls over.
	task.spawn(function()
		while true do
			if window.isOpen() then
				local now = ClientState.now()
				if title then
					title.Text = `Seed Shop  -  restock in {clock(
						ShopRules.nextRestock(now, Config.shop.restockSeconds) - now
					)}`
				end
				if ShopRules.window(now, Config.shop.restockSeconds) ~= shownWindow then
					render()
				end
			end
			task.wait(0.5)
		end
	end)

	openShop = function()
		render()
		window.open()
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local stall = prompt.Parent and prompt.Parent.Parent
		if not stall then
			return
		end
		if stall.Name == "SeedShop" then
			openShop()
		elseif stall.Name == "Market" then
			sell()
		end
	end)
end

-- HUD shortcuts: travel to the stall, then open the shop or sell.
function ShopClient.goToSeedShop()
	local result = ClientState.invoke("GoTo", "SeedShop")
	if result and result.ok then
		openShop()
	end
end

function ShopClient.goToMarket()
	local result = ClientState.invoke("GoTo", "Market")
	if result and result.ok then
		sell()
	end
end

function ShopClient.goToGarden()
	ClientState.invoke("GoTo", "Garden")
end

return ShopClient
