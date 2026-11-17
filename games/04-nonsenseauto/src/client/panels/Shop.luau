-- Robux shop: passes and products. Items with id = 0 (not created yet) are hidden.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Format)
local Monetization = require(Shared.Config.Monetization)

local Lang = require(script.Parent.Parent.Lang)
local Panels = require(script.Parent.Parent.Panels)
local Ui = require(script.Parent.Parent.Ui)

local player = Players.LocalPlayer
local priceCache: { [number]: number } = {}

local function robuxPrice(id: number, infoType: Enum.InfoType, fallback: number): number
	if priceCache[id] then
		return priceCache[id]
	end
	local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, infoType)
	local price = if ok and info and info.PriceInRobux then info.PriceInRobux else fallback
	priceCache[id] = price
	return price
end

Panels.register("Shop", {
	titleKey = "Shop_Title",
	color = Ui.colors.gold,
	build = function(content)
		Ui.create(
			"UIListLayout",
			{ Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = content }
		)

		local rows: { [string]: { card: Frame, button: TextButton, desc: TextLabel?, isPass: boolean, key: string } } =
			{}
		local order = 0
		local any = false

		local function row(key: string, id: number, isPass: boolean, fallbackPrice: number)
			order += 1
			any = true
			local card = Panels.card(content, 74, order)
			Ui.label({
				Text = Lang.t((if isPass then "Pass_" else "Product_") .. key),
				Position = UDim2.fromOffset(12, 6),
				Size = UDim2.new(0.62, -12, 0, 30),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = if isPass then Ui.colors.gold else Ui.colors.text,
				Parent = card,
			})
			local desc = Ui.label({
				Text = "",
				Position = UDim2.fromOffset(12, 40),
				Size = UDim2.new(0.62, -12, 0, 24),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Ui.colors.muted,
				Font = Ui.FONT_BODY,
				Parent = card,
			})
			local button = Ui.button({
				Text = "...",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.new(0.34, 0, 0, 50),
				BackgroundColor3 = Ui.colors.green,
				Parent = card,
			}, function()
				if isPass then
					MarketplaceService:PromptGamePassPurchase(player, id)
				else
					MarketplaceService:PromptProductPurchase(player, id)
				end
			end)
			task.spawn(function()
				local price =
					robuxPrice(id, if isPass then Enum.InfoType.GamePass else Enum.InfoType.Product, fallbackPrice)
				button.Text = "R$ " .. price
			end)
			rows[key] = { card = card, button = button, desc = desc, isPass = isPass, key = key }
		end

		order += 1
		Panels.section(content, Lang.t("Shop_Passes"), order)
		for _, pass in Monetization.PASSES do
			if pass.id > 0 then
				row(pass.key, pass.id, true, pass.suggestedPrice)
			end
		end
		order += 1
		Panels.section(content, Lang.t("Shop_Products"), order)
		for _, product in Monetization.PRODUCTS do
			if product.id > 0 and not product.doubleOffline then
				row(product.key, product.id, false, product.suggestedPrice)
			end
		end
		if not any then
			order += 1
			Ui.label({
				Text = Lang.t("Shop_Empty"),
				Size = UDim2.new(1, -8, 0, 40),
				LayoutOrder = order,
				Parent = content,
			})
		end

		return function(state)
			for key, r in rows do
				if r.isPass then
					r.desc.Text = Lang.t("Pass_" .. key .. "_Desc")
					local owned = state.passes and state.passes[key]
					r.button.Active = not owned
					r.button.AutoButtonColor = not owned
					r.button.BackgroundColor3 = if owned then Ui.colors.gray else Ui.colors.green
					if owned then
						r.button.Text = Lang.t("Button_Owned")
					end
				else
					local product
					for _, p in Monetization.PRODUCTS do
						if p.key == key then
							product = p
						end
					end
					if product and product.coinsSeconds then
						local income = state.incomePerSecond
							/ (if state.boostRemaining > 0 then Monetization.BOOST_CASH_MULT else 1)
						local amount = math.max(product.minCoins or 0, income * product.coinsSeconds)
						r.desc.Text = Lang.t("Product_Coins_Desc", { amount = Format.short(amount) })
					else
						r.desc.Text = Lang.t("Product_" .. key .. "_Desc")
					end
					if key == "StarterPack" then
						r.card.Visible = not state.starterPack
					end
				end
			end
		end
	end,
})

return nil
