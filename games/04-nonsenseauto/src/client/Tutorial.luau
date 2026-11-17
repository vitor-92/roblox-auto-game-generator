-- First-session guidance: hint text + a beam arrow pointing at the belt, then the vault.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Layout = require(ReplicatedStorage:WaitForChild("Shared").Layout)

local Lang = require(script.Parent.Lang)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)
local WorldFx = require(script.Parent.WorldFx)

local Tutorial = {}

local player = Players.LocalPlayer

local gui = Ui.create("ScreenGui", {
	Name = "Tutorial",
	ResetOnSpawn = false,
	DisplayOrder = 8,
	Parent = player:WaitForChild("PlayerGui"),
})
local box = Ui.create("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -90),
	Size = UDim2.fromOffset(520, 70),
	BackgroundColor3 = Ui.colors.panel,
	BackgroundTransparency = 0.1,
	Visible = false,
	Parent = gui,
}, { Ui.corner(12), Ui.stroke(3, Ui.colors.gold), Ui.create("UISizeConstraint", { MaxSize = Vector2.new(520, 70) }) })
local text = Ui.label({
	Size = UDim2.new(1, -90, 1, -12),
	Position = UDim2.fromOffset(10, 6),
	Font = Ui.FONT_BODY,
	Parent = box,
})
Ui.button({
	Text = "⏭",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Size = UDim2.fromOffset(60, 50),
	BackgroundColor3 = Ui.colors.gray,
	Parent = box,
}, function()
	Store.request("skipTutorial")
end)

local beam: Beam? = nil
local targetAttachment: Attachment? = nil
local targetPart: Part? = nil

local function ensureBeam(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	if not targetPart then
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.Transparency = 1
		part.Size = Vector3.one
		part.Parent = workspace
		targetPart = part
		targetAttachment = Instance.new("Attachment")
		targetAttachment.Parent = part
	end
	local from = root:FindFirstChild("TutorialAttachment") or Instance.new("Attachment")
	from.Name = "TutorialAttachment"
	from.Parent = root
	if not beam or not beam.Parent then
		local newBeam = Instance.new("Beam")
		newBeam.Attachment0 = from :: Attachment
		newBeam.Attachment1 = targetAttachment
		newBeam.Color = ColorSequence.new(Ui.colors.gold)
		newBeam.Width0 = 1.2
		newBeam.Width1 = 1.2
		newBeam.FaceCamera = true
		newBeam.LightEmission = 1
		newBeam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		newBeam.TextureMode = Enum.TextureMode.Wrap
		newBeam.TextureLength = 3
		newBeam.TextureSpeed = 2
		newBeam.Parent = root
		beam = newBeam
	end
end

local function update()
	local state = Store.state
	local step = state and state.tutorialStep or 3
	box.Visible = step < 3
	if step < 3 then
		text.Text = Lang.t("Tutorial_" .. (step + 1))
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local target: Vector3? = nil
	if step == 0 and root then
		local x = math.clamp(root.Position.X, Layout.BELT_START.X, Layout.BELT_END.X)
		target = Vector3.new(x, 3, 0)
	elseif step == 1 then
		target = WorldFx.vaultPosition()
	end
	if target and character then
		ensureBeam(character)
		if targetPart then
			targetPart.CFrame = CFrame.new(target)
		end
		if beam then
			beam.Enabled = true
		end
	elseif beam then
		beam.Enabled = false
	end
end

function Tutorial.init()
	RunService.Heartbeat:Connect(update)
end

return Tutorial
