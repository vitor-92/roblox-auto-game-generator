--!strict
-- Animates Daily Tower's moving parts locally on each client, so a
-- character (simulated on its own client) rides them smoothly instead of
-- chasing stepped server updates.
--
-- Parts tagged "ClientMotion" carry:
--   MotionKind      "move" (oscillates) or "spin" (turns around its Y axis)
--   MotionBase      CFrame at the center of its travel
--   MotionAmplitude Vector3, "move" only: travel from center to each end
--   MotionPeriod    seconds per cycle
-- Positions come from the shared server clock, so every client and the
-- server's hitboxes agree.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Motion = require(ReplicatedStorage.Shared.Motion)

local TAG = "ClientMotion"

local MotionClient = {}

type Mover = {
	part: BasePart,
	kind: string,
	base: CFrame,
	amplitude: Vector3,
	period: number,
}

local movers: { [BasePart]: Mover } = {}

local function track(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local base = instance:GetAttribute("MotionBase")
	local period = instance:GetAttribute("MotionPeriod")
	local kind = instance:GetAttribute("MotionKind")
	if typeof(base) ~= "CFrame" or typeof(period) ~= "number" or typeof(kind) ~= "string" then
		return
	end
	local amplitude = instance:GetAttribute("MotionAmplitude")
	movers[instance] = {
		part = instance,
		kind = kind,
		base = base,
		amplitude = if typeof(amplitude) == "Vector3" then amplitude else Vector3.zero,
		period = period,
	}
end

local function untrack(instance: Instance)
	if instance:IsA("BasePart") then
		movers[instance] = nil
	end
end

function MotionClient.start()
	for _, instance in CollectionService:GetTagged(TAG) do
		track(instance)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(untrack)

	-- Before physics, so this frame's collisions use the new positions.
	RunService.PreSimulation:Connect(function()
		local now = Workspace:GetServerTimeNow()
		for part, mover in movers do
			if not part.Parent then
				movers[part] = nil
				continue
			end
			if mover.kind == "move" then
				local position, rate = Motion.oscillate(now, mover.period)
				part.CFrame = mover.base + mover.amplitude * position
				part.AssemblyLinearVelocity = mover.amplitude * rate
			elseif mover.kind == "spin" then
				part.CFrame = mover.base * CFrame.Angles(0, Motion.spin(now, mover.period), 0)
			end
		end
	end)
end

return MotionClient
