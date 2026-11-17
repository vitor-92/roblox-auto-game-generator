local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.Economy)
local Format = require(Shared.Format)

local Lang = require(script.Parent.Parent.Lang)
local Notify = require(script.Parent.Parent.Notify)
local Panels = require(script.Parent.Parent.Panels)
local Store = require(script.Parent.Parent.Store)
local Ui = require(script.Parent.Parent.Ui)

Panels.register("Rebirth", {
	titleKey = "Rebirth_Title",
	color = Ui.colors.purple,
	build = function(content)
		Ui.create("UIListLayout", {
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Parent = content,
		})
		local current = Ui.label({ Size = UDim2.new(1, -8, 0, 34), LayoutOrder = 1, Parent = content })
		Ui.label({
			Text = Lang.t("Rebirth_Desc"),
			Size = UDim2.new(1, -8, 0, 54),
			TextColor3 = Ui.colors.muted,
			Font = Ui.FONT_BODY,
			LayoutOrder = 2,
			Parent = content,
		})
		local next = Ui.label({
			Size = UDim2.new(1, -8, 0, 40),
			TextColor3 = Ui.colors.income,
			LayoutOrder = 3,
			Parent = content,
		})
		local cost =
			Ui.label({ Size = UDim2.new(1, -8, 0, 30), TextColor3 = Ui.colors.cash, LayoutOrder = 4, Parent = content })
		local track = Ui.create("Frame", {
			Size = UDim2.new(0.9, 0, 0, 18),
			BackgroundColor3 = Ui.colors.cardLight,
			LayoutOrder = 5,
			Parent = content,
		}, { Ui.corner(9) })
		local bar = Ui.create("Frame", {
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = Ui.colors.purple,
			Parent = track,
		}, { Ui.corner(9) })
		local button = Ui.button({
			Text = Lang.t("Button_Confirm"),
			Size = UDim2.new(0.6, 0, 0, 56),
			BackgroundColor3 = Ui.colors.purple,
			LayoutOrder = 6,
			Parent = content,
		}, function()
			local ok, reason = Store.request("rebirth")
			if ok then
				Panels.close()
			elseif typeof(reason) == "string" then
				local state = Store.state
				Notify.key(reason, { amount = state and Format.short(state.rebirthCost) or "?" }, "error")
			end
		end)

		return function(state)
			local mult = 1 + state.rebirths * EconomyConfig.REBIRTH_INCOME_BONUS
			local nextMult = 1 + (state.rebirths + 1) * EconomyConfig.REBIRTH_INCOME_BONUS
			current.Text = Lang.t("Rebirth_Current", { n = state.rebirths, mult = mult })
			next.Text = `x{mult} ➜ x{nextMult}`
			cost.Text = Lang.t("Rebirth_Cost", { amount = "💰" .. Format.short(state.rebirthCost) })
			bar.Size = UDim2.fromScale(math.clamp(state.coins / state.rebirthCost, 0, 1), 1)
			local can = state.coins >= state.rebirthCost
			button.BackgroundColor3 = if can then Ui.colors.purple else Ui.colors.gray
		end
	end,
})

return nil
