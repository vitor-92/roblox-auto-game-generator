--!strict
-- Daily Tower client: run HUD (timer, checkpoint, best time) and server
-- notifications. The clock runs locally from the server's start time, so it
-- stays smooth between "RaceState" updates.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MotionClient = require(script.Parent.MotionClient)
local RaceRules = require(ReplicatedStorage.Shared.RaceRules)
local ShopClient = require(script.Parent.ShopClient)
local UIKit = require(ReplicatedStorage.CommonClient.UIKit)

MotionClient.start()

type State = {
	state: string,
	startedAt: number?,
	checkpoint: number?,
	finishedMs: number?,
	suspicious: boolean?,
	best: number?,
	streak: number?,
	assisted: boolean?,
	skips: number?,
	vipBonus: number?,
}

UIKit.listenToServer()

local gui = UIKit.screen("Hud")
ShopClient.start(gui)

local panel = Instance.new("Frame")
panel.Name = "RunPanel"
panel.AnchorPoint = Vector2.new(0.5, 0)
panel.Position = UDim2.new(0.5, 0, 0, 12)
panel.Size = UDim2.fromOffset(340, 104)
panel.BackgroundColor3 = UIKit.theme.background
panel.BackgroundTransparency = 0.2
panel.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UIKit.theme.corner
corner.Parent = panel

local function textLabel(
	name: string,
	y: number,
	height: number,
	size: number,
	color: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(0, y)
	label.Size = UDim2.new(1, 0, 0, height)
	label.FontFace = UIKit.theme.font
	label.TextSize = size
	label.TextColor3 = color
	label.Text = ""
	label.Parent = panel
	return label
end

local timerLabel = textLabel("Timer", 4, 52, 44, UIKit.theme.text)
local statusLabel = textLabel("Status", 56, 22, 20, UIKit.theme.muted)
local bestLabel = textLabel("Best", 78, 22, 18, UIKit.theme.warning)

local current: State = { state = "idle" }

-- Skip to the next checkpoint: spends a stored skip, or offers to buy one.
local skipButton = UIKit.button(gui, {
	text = "Skip",
	color = UIKit.theme.primary,
	position = UDim2.new(1, -16, 0.5, 0),
	anchor = Vector2.new(1, 0.5),
	onClick = function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local remote = remotes and remotes:FindFirstChild("UseSkip")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer()
		end
	end,
})
skipButton.Visible = false

-- On the result screen: what VIP would have added to this run.
local vipButton = UIKit.button(gui, {
	text = "VIP",
	color = UIKit.theme.robux,
	size = UDim2.fromOffset(300, 56),
	-- Bottom center: clear of the run panel and of the toasts below it.
	position = UDim2.new(0.5, 0, 1, -110),
	anchor = Vector2.new(0.5, 1),
	onClick = function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local remote = remotes and remotes:FindFirstChild("OfferVip")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer()
		end
	end,
})
vipButton.Visible = false

local function bestText(best: number?, streak: number?): string
	local text = if best then "Best " .. RaceRules.formatTime(best) else "No time today yet"
	if streak and streak > 0 then
		text ..= `  ·  Streak {streak}d`
	end
	return text
end

local function render()
	local state = current
	bestLabel.Text = bestText(state.best, state.streak)
	local bonus = state.vipBonus or 0
	vipButton.Visible = state.state == "finished" and bonus > 0
	if vipButton.Visible then
		vipButton.Text = `VIP: +{UIKit.Layout.formatNumber(bonus)} coins this run`
	end
	local canSkip = state.state == "running" and (state.checkpoint or 0) < RaceRules.CHECKPOINTS
	skipButton.Visible = canSkip
	if canSkip then
		local skips = state.skips or 0
		skipButton.Text = if skips > 0 then `Skip ({skips})` else "Skip stage"
	end
	if state.state == "running" and state.startedAt then
		local elapsed = math.max(Workspace:GetServerTimeNow() - state.startedAt, 0)
		timerLabel.Text = RaceRules.formatTime(math.floor(elapsed * 1000))
		timerLabel.TextColor3 = UIKit.theme.text
		statusLabel.Text = `Checkpoint {state.checkpoint or 0}/{RaceRules.CHECKPOINTS}`
			.. (if state.assisted then " (assisted)" else "")
	elseif state.state == "finished" and state.finishedMs then
		timerLabel.Text = RaceRules.formatTime(state.finishedMs)
		timerLabel.TextColor3 = UIKit.theme.success
		statusLabel.Text = if state.suspicious or state.assisted
			then "Finished (not ranked)"
			else "Finished! Touch the start pad to go again"
	else
		timerLabel.Text = RaceRules.formatTime(0)
		timerLabel.TextColor3 = UIKit.theme.muted
		statusLabel.Text = "Step on the start pad to begin"
	end
end

task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local remote = remotes:WaitForChild("RaceState") :: RemoteEvent
	remote.OnClientEvent:Connect(function(state: any)
		if typeof(state) == "table" and typeof(state.state) == "string" then
			current = state
			render()
		end
	end)
end)

local coinPanel = Instance.new("Frame")
coinPanel.Name = "Coins"
-- Below the Roblox top bar (menu and chat buttons), which draws over
-- screens that ignore the GUI inset.
coinPanel.Position = UDim2.fromOffset(16, 64)
coinPanel.Size = UDim2.fromOffset(200, 52)
coinPanel.BackgroundColor3 = UIKit.theme.background
coinPanel.BackgroundTransparency = 0.2
coinPanel.Parent = gui
local coinCorner = Instance.new("UICorner")
coinCorner.CornerRadius = UIKit.theme.corner
coinCorner.Parent = coinPanel
local coinLabel = Instance.new("TextLabel")
coinLabel.BackgroundTransparency = 1
coinLabel.Size = UDim2.fromScale(1, 1)
coinLabel.FontFace = UIKit.theme.font
coinLabel.TextSize = 28
coinLabel.TextColor3 = UIKit.theme.warning
coinLabel.Text = "Coins: 0"
coinLabel.Parent = coinPanel

task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local remote = remotes:WaitForChild("Coins") :: RemoteEvent
	remote.OnClientEvent:Connect(function(amount: any)
		if typeof(amount) == "number" then
			coinLabel.Text = "Coins: " .. UIKit.Layout.formatNumber(amount)
		end
	end)
end)

RunService.RenderStepped:Connect(function()
	if current.state == "running" then
		render()
	end
end)

render()
