-- Settings, Codes and the offline earnings popup.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Format)
local Monetization = require(Shared.Config.Monetization)

local Juice = require(script.Parent.Parent.Juice)
local Lang = require(script.Parent.Parent.Lang)
local Notify = require(script.Parent.Parent.Notify)
local Panels = require(script.Parent.Parent.Panels)
local Sound = require(script.Parent.Parent.Sound)
local Store = require(script.Parent.Parent.Store)
local Ui = require(script.Parent.Parent.Ui)

local player = Players.LocalPlayer

Panels.register("Settings", {
	titleKey = "Settings_Title",
	color = Ui.colors.gray,
	build = function(content)
		Ui.create(
			"UIListLayout",
			{ Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = content }
		)
		local toggles = {}
		for i, key in { "music", "sfx", "lowFx" } do
			local card = Panels.card(content, 60, i)
			Ui.label({
				Text = Lang.t("Settings_" .. string.upper(string.sub(key, 1, 1)) .. string.sub(key, 2)),
				Position = UDim2.fromOffset(12, 10),
				Size = UDim2.new(0.6, -12, 0, 40),
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = card,
			})
			toggles[key] = Ui.button({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.new(0.3, 0, 0, 42),
				Parent = card,
			}, function()
				local state = Store.state
				if not state then
					return
				end
				local settings = table.clone(state.settings)
				settings[key] = not settings[key]
				state.settings = settings
				Store.request("settings", settings)
				Sound.setMusic(settings.music)
				Sound.setSfx(settings.sfx)
				Juice.lowFx = settings.lowFx
				Panels.open("Settings")
			end)
		end
		return function(state)
			for key, button in toggles do
				local on = state.settings[key]
				button.Text = if on then Lang.t("On") else Lang.t("Off")
				button.BackgroundColor3 = if on then Ui.colors.green else Ui.colors.gray
			end
		end
	end,
})

Panels.register("Codes", {
	titleKey = "Codes_Title",
	color = Ui.colors.blue,
	build = function(content)
		Ui.create("UIListLayout", {
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Parent = content,
		})
		local box = Ui.create("TextBox", {
			PlaceholderText = Lang.t("Codes_Placeholder"),
			Text = "",
			Size = UDim2.new(0.85, 0, 0, 54),
			BackgroundColor3 = Ui.colors.cardLight,
			TextColor3 = Ui.colors.text,
			PlaceholderColor3 = Ui.colors.muted,
			Font = Ui.FONT,
			TextScaled = true,
			ClearTextOnFocus = false,
			LayoutOrder = 1,
			Parent = content,
		}, { Ui.corner(10), Ui.stroke(2), Ui.padding(8) })
		Ui.button({
			Text = Lang.t("Button_Redeem"),
			Size = UDim2.new(0.5, 0, 0, 52),
			LayoutOrder = 2,
			Parent = content,
		}, function()
			local ok, result = Store.request("redeemCode", box.Text)
			if ok then
				Sound.play("Reward")
				Notify.key("Notify_CodeOk", nil, "success")
				if typeof(result) == "table" then
					Notify.key("Notify_Reward", { text = Lang.rewardText(result) }, "success")
				end
				box.Text = ""
			else
				Notify.key(if typeof(result) == "string" then result else "Notify_CodeInvalid", nil, "error")
			end
		end)
		Ui.label({
			Text = Lang.t("Codes_Hint"),
			Size = UDim2.new(1, -8, 0, 26),
			TextColor3 = Ui.colors.muted,
			Font = Ui.FONT_BODY,
			LayoutOrder = 3,
			Parent = content,
		})
		return function() end
	end,
})

local function doubleOfflineProduct(): number
	for _, product in Monetization.PRODUCTS do
		if product.doubleOffline then
			return product.id
		end
	end
	return 0
end

Panels.register("Offline", {
	titleKey = "Offline_Title",
	color = Ui.colors.gold,
	build = function(content)
		Ui.create("UIListLayout", {
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Parent = content,
		})
		local desc = Ui.label({
			Size = UDim2.new(1, -8, 0, 60),
			Font = Ui.FONT_BODY,
			LayoutOrder = 1,
			Parent = content,
		})
		local amount = Ui.label({
			Size = UDim2.new(1, -8, 0, 60),
			TextColor3 = Ui.colors.cash,
			LayoutOrder = 2,
			Parent = content,
		})
		Ui.button({
			Text = Lang.t("Button_Claim"),
			Size = UDim2.new(0.6, 0, 0, 52),
			LayoutOrder = 3,
			Parent = content,
		}, function()
			if Store.request("claimOffline") then
				Sound.play("Reward")
			end
			Panels.close()
		end)
		local productId = doubleOfflineProduct()
		if productId > 0 then
			Ui.button({
				Text = Lang.t("Button_Double") .. " ⏩",
				Size = UDim2.new(0.6, 0, 0, 52),
				BackgroundColor3 = Ui.colors.gold,
				LayoutOrder = 4,
				Parent = content,
			}, function()
				MarketplaceService:PromptProductPurchase(player, productId)
			end)
		end
		return function(state)
			if state.offlinePending <= 0 then
				Panels.close()
				return
			end
			desc.Text = Lang.t("Offline_Desc", { amount = Format.short(state.offlinePending) })
			amount.Text = "💰 " .. Format.short(state.offlinePending)
		end
	end,
})

return nil
