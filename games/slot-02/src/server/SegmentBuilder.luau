--!strict
-- Turns a SegmentLayouts layout into Instances and runs their behaviors.
--
--   local result = SegmentBuilder.build(layout, theme, origin, parent)
--   -- result.model, result.landing (last path part), result.exit (CFrame)
--
-- `origin` is the top-center of the landing the segment starts from; local
-- +Z is the direction of travel.
--
-- Characters are simulated on their own client, and anchored parts moved by
-- the server replicate in steps, which makes riders stutter and slip. So
-- moving platforms and spinner visuals are animated on each client
-- (MotionClient), from attributes set here and the shared server clock.
-- The server only animates what its own logic needs: an invisible spinner
-- hitbox. Conveyors set AssemblyLinearVelocity so characters are carried.
-- Hazards (spinner hitboxes, active lasers) carry the "Hazard" tag; touching
-- them is handled by the run logic, not here.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Motion = require(ReplicatedStorage.Shared.Motion)
local SegmentLayouts = require(ReplicatedStorage.Shared.SegmentLayouts)

local SegmentBuilder = {}

SegmentBuilder.HAZARD_TAG = "Hazard"
-- Parts animated by each client; see MotionClient for the attributes.
SegmentBuilder.CLIENT_MOTION_TAG = "ClientMotion"

type Behavior = (now: number, dt: number) -> boolean -- returns false when finished

local behaviors: { Behavior } = {}
local connection: RBXScriptConnection? = nil

local function ensureRunning()
	if connection then
		return
	end
	connection = RunService.Heartbeat:Connect(function(dt: number)
		-- Same clock as the clients, so server hitboxes match what they see.
		local now = Workspace:GetServerTimeNow()
		local index = 1
		while index <= #behaviors do
			if behaviors[index](now, dt) then
				index += 1
			else
				table.remove(behaviors, index)
			end
		end
	end)
end

local function addBehavior(behavior: Behavior)
	table.insert(behaviors, behavior)
	ensureRunning()
end

local function color(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function vector(values: { number }): Vector3
	return Vector3.new(values[1], values[2], values[3])
end

local function material(name: string): Enum.Material
	local ok, value = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	return if ok and value then value else Enum.Material.SmoothPlastic
end

local function newPart(spec: SegmentLayouts.Part, theme: any, origin: CFrame): BasePart
	local part: BasePart
	if spec.kind == "truss" then
		local truss = Instance.new("TrussPart")
		truss.Style = Enum.Style.AlternatingSupports
		part = truss
	else
		part = Instance.new("Part")
	end
	part.Anchored = true
	part.Size = vector(spec.size)
	part.CFrame = origin * CFrame.new(vector(spec.position))
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Name = spec.kind
	part.Material = material(theme.material)
	part.Color = color(theme.primary)
	return part
end

local function setupMoving(part: BasePart, spec: SegmentLayouts.Part, origin: CFrame)
	part.Color = part.Color:Lerp(Color3.new(1, 1, 1), 0.25)
	part:SetAttribute("MotionKind", "move")
	part:SetAttribute("MotionBase", part.CFrame)
	part:SetAttribute(
		"MotionAmplitude",
		origin:VectorToWorldSpace(vector(spec.motion or { 0, 0, 0 }))
	)
	part:SetAttribute("MotionPeriod", spec.period or 4)
	CollectionService:AddTag(part, SegmentBuilder.CLIENT_MOTION_TAG)
end

local function setupConveyor(part: BasePart, spec: SegmentLayouts.Part, origin: CFrame)
	local direction = origin:VectorToWorldSpace(vector(spec.direction or { 0, 0, -1 }))
	part.AssemblyLinearVelocity = direction * (spec.speed or 8)
	part.Material = Enum.Material.DiamondPlate
	-- Chevron decal would go here; arrows are left to the client-side polish pass.
end

local function setupVanishing(part: BasePart, spec: SegmentLayouts.Part, theme: any)
	local delay = spec.delay or 0.6
	local downtime = spec.period or 3
	local busy = false
	part.Color = color(theme.accent)
	part.Touched:Connect(function(hit: BasePart)
		if busy or not Players:GetPlayerFromCharacter(hit.Parent) then
			return
		end
		busy = true
		part.Transparency = 0.4
		task.delay(delay, function()
			part.Transparency = 0.9
			part.CanCollide = false
			task.delay(downtime, function()
				part.Transparency = 0
				part.CanCollide = true
				busy = false
			end)
		end)
	end)
end

-- The visible bar spins on clients; an invisible copy spins on the server
-- with the same clock and is the actual hazard.
local function setupSpinner(part: BasePart, spec: SegmentLayouts.Part, theme: any, model: Model)
	local base = part.CFrame
	local period = spec.period or 3
	part.Color = color(theme.hazard)
	part.Material = Enum.Material.Neon
	part.CanCollide = false
	part:SetAttribute("MotionKind", "spin")
	part:SetAttribute("MotionBase", base)
	part:SetAttribute("MotionPeriod", period)
	CollectionService:AddTag(part, SegmentBuilder.CLIENT_MOTION_TAG)

	local hitbox = Instance.new("Part")
	hitbox.Name = "SpinnerHitbox"
	hitbox.Anchored = true
	hitbox.CanCollide = false
	hitbox.CanQuery = true
	hitbox.Transparency = 1
	hitbox.Size = part.Size
	hitbox.CFrame = base
	CollectionService:AddTag(hitbox, SegmentBuilder.HAZARD_TAG)
	hitbox.Parent = model
	addBehavior(function(now)
		if not hitbox.Parent then
			return false
		end
		hitbox.CFrame = base * CFrame.Angles(0, Motion.spin(now, period), 0)
		return true
	end)
end

local function setupLaser(part: BasePart, spec: SegmentLayouts.Part, theme: any)
	local period = spec.period or 2.5
	local phase = spec.phase or 0
	part.Color = color(theme.hazard)
	part.Material = Enum.Material.Neon
	part.CanCollide = false
	local active = nil :: boolean?
	addBehavior(function(now)
		if not part.Parent then
			return false
		end
		-- On for 60% of each cycle, with a dim warning before it turns on.
		local on, warning = Motion.laser(now, period, phase)
		if on ~= active then
			active = on
			if on then
				CollectionService:AddTag(part, SegmentBuilder.HAZARD_TAG)
			else
				CollectionService:RemoveTag(part, SegmentBuilder.HAZARD_TAG)
			end
		end
		part.Transparency = if on then 0 elseif warning then 0.5 else 0.9
		return true
	end)
end

export type Result = { model: Model, landing: BasePart, exit: CFrame }

function SegmentBuilder.build(
	layout: SegmentLayouts.Layout,
	theme: any,
	origin: CFrame,
	parent: Instance
): Result
	local model = Instance.new("Model")
	model.Name = "Segment"

	local landingIndex = layout.path[#layout.path]
	local landing: BasePart? = nil

	for index, spec in layout.parts do
		local part = newPart(spec, theme, origin)
		if spec.kind == "moving" then
			setupMoving(part, spec, origin)
		elseif spec.kind == "conveyor" then
			setupConveyor(part, spec, origin)
		elseif spec.kind == "vanishing" then
			setupVanishing(part, spec, theme)
		elseif spec.kind == "spinner" then
			setupSpinner(part, spec, theme, model)
		elseif spec.kind == "laser" then
			setupLaser(part, spec, theme)
		end
		if index == landingIndex then
			part.Name = "Landing"
			part.Color = color(theme.accent)
			landing = part
		end
		part.Parent = model
	end

	assert(landing, "layout has no landing")
	model.PrimaryPart = landing
	model.Parent = parent
	return {
		model = model,
		landing = landing,
		exit = origin * CFrame.new(vector(layout.exit)),
	}
end

return SegmentBuilder
