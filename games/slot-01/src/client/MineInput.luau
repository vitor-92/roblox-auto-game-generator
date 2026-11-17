--!strict
-- Hold a click or touch to keep swinging the pickaxe. The target is the
-- meteor under the pointer, or (with the pickaxe out) the nearest landed
-- meteor in reach. The server checks reach and rate; this only aims,
-- repeats, explains misses and plays the hit feedback.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local MeteorRules = require(ReplicatedStorage.Shared.MeteorRules)
local UIKit = require(ReplicatedStorage.CommonClient.UIKit)

local MineInput = {}

local TAG = "Meteor"
local PICKAXE = "Pickaxe"
local HINT_COOLDOWN = 2.5

local player = Players.LocalPlayer
local lastHint = 0

local function hint(text: string)
	local now = os.clock()
	if now - lastHint >= HINT_COOLDOWN then
		lastHint = now
		UIKit.notify(text, "info", 2)
	end
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function equippedPickaxe(): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChild(PICKAXE)
	return if tool and tool:IsA("Tool") then tool else nil
end

local function inReach(meteor: BasePart): boolean
	local root = rootPart()
	return root ~= nil
		and MeteorRules.inReach(
			(root.Position - meteor.Position).Magnitude,
			meteor.Size.X,
			Config.mining.reach
		)
end

local function meteorAt(position: Vector2): BasePart?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	-- Input positions are screen coordinates (below the top bar inset), so
	-- ScreenPointToRay; ViewportPointToRay aimed above the click.
	local ray = camera:ScreenPointToRay(position.X, position.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = CollectionService:GetTagged(TAG)
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	local hit = result and result.Instance
	if hit and hit:IsA("BasePart") and CollectionService:HasTag(hit, TAG) then
		return hit
	end
	return nil
end

local function nearestInReach(): BasePart?
	local root = rootPart()
	if not root then
		return nil
	end
	local best, bestDistance = nil, math.huge
	for _, meteor in CollectionService:GetTagged(TAG) do
		if meteor:IsA("BasePart") and meteor:GetAttribute("Landed") == true and inReach(meteor) then
			local distance = (root.Position - meteor.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = meteor, distance
			end
		end
	end
	return best
end

-- Short pickaxe swing and a white flash on the meteor.
local function swingFeedback(meteor: BasePart)
	local tool = equippedPickaxe()
	if tool then
		local rest = CFrame.new(0, -1.2, 0)
		tool.Grip = rest * CFrame.Angles(math.rad(-70), 0, 0)
		task.delay(0.12, function()
			if tool.Parent then
				tool.Grip = rest
			end
		end)
	end
	local flash = Instance.new("Highlight")
	flash.FillColor = Color3.new(1, 1, 1)
	flash.FillTransparency = 0.4
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.Parent = meteor
	TweenService:Create(flash, TweenInfo.new(0.15), { FillTransparency = 1 }):Play()
	task.delay(0.2, function()
		flash:Destroy()
	end)
end

-- Why a meteor cannot be mined right now, or nil if it can.
local function blocker(meteor: BasePart): string?
	if meteor:GetAttribute("Landed") ~= true then
		return "Wait for it to land!"
	end
	if not inReach(meteor) then
		return "Get closer to mine it."
	end
	return nil
end

function MineInput.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Mine") :: RemoteEvent
	local holding = false
	local swinging = false

	local function pickTarget(position: Vector2): BasePart?
		local pointed = meteorAt(position)
		if pointed then
			local reason = blocker(pointed)
			if reason then
				hint(reason)
				return nil
			end
			return pointed
		end
		if equippedPickaxe() then
			local nearest = nearestInReach()
			if not nearest then
				hint("Walk up to a fallen meteor to mine it.")
			end
			return nearest
		end
		return nil
	end

	local function begin(position: Vector2)
		holding = true
		if swinging then
			return
		end
		local target = pickTarget(position)
		if not target then
			return
		end
		-- Clicking a meteor with empty hands takes the pickaxe out.
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local backpack = player:FindFirstChildOfClass("Backpack")
		local stored = backpack and backpack:FindFirstChild(PICKAXE)
		if humanoid and stored and stored:IsA("Tool") then
			humanoid:EquipTool(stored)
		end

		swinging = true
		task.spawn(function()
			local current: BasePart? = target
			while
				holding
				and current
				and current.Parent
				and CollectionService:HasTag(current, TAG)
			do
				if not inReach(current) then
					hint("Get closer to mine it.")
					break
				end
				remote:FireServer(current)
				swingFeedback(current)
				task.wait(Config.mining.swingSeconds)
				-- Broken meteor while still holding: move on to the next one.
				if not (current.Parent and CollectionService:HasTag(current, TAG)) then
					current = if equippedPickaxe() then nearestInReach() else nil
				end
			end
			swinging = false
		end)
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			begin(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			holding = false
		end
	end)
end

return MineInput
