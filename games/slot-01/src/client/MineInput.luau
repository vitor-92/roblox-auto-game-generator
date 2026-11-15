--!strict
-- Hold a click or touch on a meteor to keep swinging at it. The server
-- checks reach and rate; this only aims and repeats.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local MineInput = {}

local TAG = "Meteor"

local function meteorAt(position: Vector2): BasePart?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local ray = camera:ViewportPointToRay(position.X, position.Y)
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

function MineInput.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Mine") :: RemoteEvent
	local target: BasePart? = nil
	local holding = false

	local function begin(position: Vector2)
		target = meteorAt(position)
		if not target or holding then
			return
		end
		holding = true
		task.spawn(function()
			while holding and target and target.Parent and CollectionService:HasTag(target, TAG) do
				remote:FireServer(target)
				task.wait(Config.mining.swingSeconds)
			end
			holding = false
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
