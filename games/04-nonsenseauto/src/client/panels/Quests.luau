-- Daily login, playtime gifts and daily quests.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Monetization = require(Shared.Config.Monetization)
local Retention = require(Shared.Config.Retention)

local Lang = require(script.Parent.Parent.Lang)
local Notify = require(script.Parent.Parent.Notify)
local Panels = require(script.Parent.Parent.Panels)
local Sound = require(script.Parent.Parent.Sound)
local Store = require(script.Parent.Parent.Store)
local Ui = require(script.Parent.Parent.Ui)

local function claim(action: string, payload: any?)
	local ok, result = Store.request(action, payload)
	if ok then
		Sound.play("Reward")
		if typeof(result) == "table" then
			Notify.key("Notify_Reward", { text = Lang.rewardText(result) }, "success")
		end
	elseif typeof(result) == "string" then
		Notify.key(result, nil, "error")
	end
end

type Row = { card: Frame, title: TextLabel, info: TextLabel, button: TextButton, bar: Frame? }

local function makeRow(parent: Instance, order: number, withBar: boolean, onClick: () -> ()): Row
	local card = Panels.card(parent, if withBar then 78 else 64, order)
	local title = Ui.label({
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(0.64, -12, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	local info = Ui.label({
		Position = UDim2.fromOffset(12, 34),
		Size = UDim2.new(0.64, -12, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Ui.colors.gold,
		Font = Ui.FONT_BODY,
		Parent = card,
	})
	local bar
	if withBar then
		local track = Ui.create("Frame", {
			Position = UDim2.fromOffset(12, 60),
			Size = UDim2.new(0.64, -12, 0, 10),
			BackgroundColor3 = Ui.colors.cardLight,
			Parent = card,
		}, { Ui.corner(5) })
		bar = Ui.create("Frame", {
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = Ui.colors.green,
			Parent = track,
		}, { Ui.corner(5) })
	end
	local button = Ui.button({
		Text = "",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.new(0.32, 0, 0, 44),
		Parent = card,
	}, onClick)
	return { card = card, title = title, info = info, button = button, bar = bar }
end

local function setButton(button: TextButton, text: string, enabled: boolean)
	button.Text = text
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.BackgroundColor3 = if enabled then Ui.colors.green else Ui.colors.gray
end

Panels.register("Quests", {
	titleKey = "Quests_Title",
	color = Ui.colors.green,
	build = function(content)
		Ui.create(
			"UIListLayout",
			{ Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = content }
		)

		local daily = makeRow(content, 1, false, function()
			claim("claimDaily")
		end)

		Panels.section(content, "🎁 " .. Lang.t("Hud_Gift"), 2)
		local gifts: { Row } = {}
		for i in Retention.PLAYTIME_GIFTS do
			gifts[i] = makeRow(content, 2 + i, false, function()
				claim("claimPlaytime", i)
			end)
		end

		Panels.section(content, "📜 " .. Lang.t("Button_Quests"), 20)
		local quests: { Row } = {}
		for i = 1, Retention.QUESTS_PER_DAY do
			quests[i] = makeRow(content, 20 + i, true, function()
				claim("claimQuest", i)
			end)
		end

		return function(state)
			local income = state.incomePerSecond
				/ (if state.boostRemaining > 0 then Monetization.BOOST_CASH_MULT else 1)

			local dailyState = state.daily or { streak = 0, canClaim = false, nextStreak = 1 }
			local day = if dailyState.canClaim then dailyState.nextStreak else dailyState.streak
			local rewardIndex = ((math.max(day, 1) - 1) % #Retention.DAILY_REWARDS) + 1
			daily.title.Text = "📅 " .. Lang.t("Quests_Daily", { day = math.max(day, 1) })
			daily.info.Text = if dailyState.canClaim
				then Lang.rewardDefText(Retention.DAILY_REWARDS[rewardIndex], income)
				else Lang.t("Quests_DailyDone")
			setButton(
				daily.button,
				if dailyState.canClaim then Lang.t("Button_Claim") else Lang.t("Button_Claimed"),
				dailyState.canClaim
			)

			local session = Store.sessionSeconds()
			local claimed = state.playtime and state.playtime.claimed or {}
			for i, gift in Retention.PLAYTIME_GIFTS do
				local row = gifts[i]
				local remaining = gift.minutes * 60 - session
				row.title.Text = `{gift.minutes} min`
				row.info.Text = Lang.rewardDefText(gift.reward, income)
				if claimed[i] or claimed[tostring(i)] then
					setButton(row.button, Lang.t("Button_Claimed"), false)
				elseif remaining > 0 then
					setButton(row.button, Lang.duration(remaining), false)
				else
					setButton(row.button, Lang.t("Button_Claim"), true)
				end
			end

			for i, row in quests do
				local quest = state.quests and state.quests[i]
				row.card.Visible = quest ~= nil
				if quest then
					row.title.Text = Lang.t("Quest_" .. quest.kind, { target = quest.target })
					row.info.Text = Lang.rewardDefText(quest.reward, income)
					if row.bar then
						row.bar.Size = UDim2.fromScale(math.clamp(quest.progress / quest.target, 0, 1), 1)
					end
					if quest.claimed then
						setButton(row.button, Lang.t("Button_Claimed"), false)
					elseif quest.progress >= quest.target then
						setButton(row.button, Lang.t("Button_Claim"), true)
					else
						setButton(row.button, `{quest.progress}/{quest.target}`, false)
					end
				end
			end
		end
	end,
})

return nil
