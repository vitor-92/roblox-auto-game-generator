-- Game feel: camera shake, particle bursts, floating world text and screen flashes.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Ui)

local Juice = {}

local player = Players.LocalPlayer
Juice.lowFx = false

local shakeIntensity = 0
local shakeUntil = 0

function Juice.shake(intensity: number, duration: number)
	if Juice.lowFx then
		intensity *= 0.4
	end
	shakeIntensity = math.max(shakeIntensity, intensity)
	shakeUntil = math.max(shakeUntil, os.clock() + duration)
end

RunService.RenderStepped:Connect(function()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local now = os.clock()
	if now < shakeUntil then
		local remaining = (shakeUntil - now)
		local strength = shakeIntensity * math.min(1, remaining * 3)
		humanoid.CameraOffset = Vector3.new(
			(math.random() - 0.5) * strength,
			(math.random() - 0.5) * strength,
			(math.random() - 0.5) * strength
		)
	elseif shakeIntensity > 0 then
		shakeIntensity = 0
		humanoid.CameraOffset = Vector3.zero
	end
end)

local function anchorPart(position: Vector3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = CFrame.new(position)
	part.Parent = workspace
	return part
end

-- Burst of particles at a world position.
function Juice.burst(position: Vector3, color: Color3, amount: number, kind: string?)
	if Juice.lowFx then
		amount = math.ceil(amount / 3)
	end
	local part = anchorPart(position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, color:Lerp(Color3.new(1, 1, 1), 0.5))
	emitter.LightEmission = 0.6
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if kind == "big" then 1.4 else 0.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Speed = NumberRange.new(if kind == "big" then 25 else 14, if kind == "big" then 45 else 24)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Drag = 2
	emitter.Rate = 0
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Parent = part
	emitter:Emit(amount)
	Debris:AddItem(part, 2)
end

-- Rising text above a world position (e.g. "+1.2K").
function Juice.floatText(position: Vector3, text: string, color: Color3, size: number?)
	local part = anchorPart(position)
	local gui = Ui.create("BillboardGui", {
		Size = UDim2.fromScale(size or 8, (size or 8) / 3),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 150,
		Parent = part,
	})
	local label = Ui.label({ Text = text, TextColor3 = color, Size = UDim2.fromScale(1, 1), Parent = gui })
	Ui.pop(label, 0.6)
	TweenService:Create(part, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = part.CFrame + Vector3.new(0, 6, 0),
	}):Play()
	TweenService:Create(label, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
	}):Play()
	Debris:AddItem(part, 1.3)
end

local flashGui: ScreenGui? = nil

function Juice.flash(color: Color3, duration: number?)
	if not flashGui then
		flashGui = Ui.create("ScreenGui", {
			Name = "Flash",
			IgnoreGuiInset = true,
			ResetOnSpawn = false,
			DisplayOrder = 50,
			Parent = player:WaitForChild("PlayerGui"),
		})
	end
	local frame = Ui.create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Parent = flashGui,
	})
	TweenService:Create(frame, TweenInfo.new(duration or 0.6), { BackgroundTransparency = 1 }):Play()
	Debris:AddItem(frame, (duration or 0.6) + 0.1)
end

return Juice
