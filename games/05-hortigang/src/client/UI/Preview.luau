--!nocheck
-- Animated 3D portrait of a character for the menus (port of packages/client/src/menu-preview.ts):
-- the model (with its skin) on a round patch of grass, idling and swaying, in a ViewportFrame.
--
--   local preview = Preview.new(parentFrame, { icon = "🥕" })   -- fills the parent
--   preview:set("carrot-sniper", "carrot-pirate")              -- who and what is shown (skin optional)
--   preview:destroy()                                          -- stops the frame loop, frees the parts
--
-- Models come from Client.Models (`Models.create(kind, team, skinId) -> { root, animate(state) }`);
-- when that is missing or fails, the preview shows a big emoji instead.
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent
local G = require(Client.Render.Scene3)

local Preview = {}
Preview.__index = Preview

local Models -- nil: not tried yet; false: not available
local function getModels()
	if Models == nil then
		local module = Client:FindFirstChild("Models")
		local ok, result = false, nil
		if module and module:IsA("ModuleScript") then
			ok, result = pcall(require, module)
		end
		if ok and type(result) == "table" and type(result.create) == "function" then
			Models = result
		else
			if module then
				warn("[Preview] character models unavailable: " .. tostring(result))
			end
			Models = false
		end
	end
	return Models or nil
end

-- Same as idleState(time) in models/types.ts.
local function idleState(time)
	return {
		time = time,
		moving = false,
		attackAge = math.huge,
		dashing = false,
		spinning = false,
		form = "normal",
		heat = 0,
		dizzy = false,
		cloaked = false,
	}
end

-- opts: { icon = fallback emoji, Size, Position, AnchorPoint, ZIndex, floor = false to hide the grass }
function Preview.new(parent, opts)
	opts = opts or {}
	local self = setmetatable({}, Preview)
	self.key = nil
	self.model = nil
	self.animateFailed = false
	self.started = os.clock()

	local vf = Instance.new("ViewportFrame")
	vf.Name = "Preview"
	vf.BackgroundTransparency = 1
	vf.Size = opts.Size or UDim2.fromScale(1, 1)
	vf.Position = opts.Position or UDim2.fromScale(0, 0)
	vf.AnchorPoint = opts.AnchorPoint or Vector2.zero
	vf.ZIndex = opts.ZIndex or 2
	vf.Ambient = Color3.fromRGB(170, 166, 150)
	vf.LightColor = Color3.fromRGB(255, 248, 232)
	vf.LightDirection = Vector3.new(-0.45, -1, -0.55)
	self.frame = vf

	local world = Instance.new("WorldModel")
	world.Parent = vf
	self.world = world

	-- Same framing as the web: PerspectiveCamera(30), at (0, 2.2, 7.2) looking at (0, 1.25, 0).
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 2.2, 7.2), Vector3.new(0, 1.25, 0))
	camera.Parent = vf
	vf.CurrentCamera = camera

	if opts.floor ~= false then
		local floor = Instance.new("Part")
		floor.Name = "Floor"
		floor.Shape = Enum.PartType.Cylinder
		floor.Anchored = true
		floor.CanCollide = false
		floor.CanQuery = false
		floor.CanTouch = false
		floor.Material = Enum.Material.SmoothPlastic
		floor.Color = Color3.fromHex("86c94f")
		floor.Size = Vector3.new(0.1, 2.9, 2.9)
		floor.CFrame = CFrame.new(0, -0.05, 0) * CFrame.Angles(0, 0, math.pi / 2)
		floor.Parent = world
	end

	-- Shown when there is no model.
	local fallback = Instance.new("TextLabel")
	fallback.Name = "Fallback"
	fallback.BackgroundTransparency = 1
	fallback.Size = UDim2.fromScale(1, 0.8)
	fallback.Position = UDim2.fromScale(0, 0.05)
	fallback.TextScaled = true
	fallback.Font = Enum.Font.FredokaOne
	fallback.Text = opts.icon or ""
	fallback.Visible = false
	fallback.ZIndex = vf.ZIndex + 1
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 140
	limit.Parent = fallback
	fallback.Parent = vf
	self.fallback = fallback

	vf.Parent = parent

	self.connection = RunService.RenderStepped:Connect(function()
		self:_step()
	end)
	return self
end

function Preview:_clear()
	if self.model then
		pcall(G.destroy, self.model.root)
		self.model = nil
	end
end

-- Shows `character` wearing `skin` (nil/false: the original look). `icon` replaces the fallback emoji.
function Preview:set(character, skin, icon)
	if skin == false then
		skin = nil
	end
	if icon then
		self.fallback.Text = icon
	end
	local key = tostring(character) .. "|" .. tostring(skin)
	if key == self.key then
		return
	end
	self.key = key
	self:_clear()
	self.animateFailed = false
	local M = getModels()
	local model
	if M then
		local ok, result = pcall(M.create, character, "blue", skin)
		if ok and type(result) == "table" and result.root then
			local mounted = pcall(G.mount, result.root, self.world, tostring(character))
			if mounted then
				model = result
			else
				pcall(G.destroy, result.root)
			end
		elseif not ok then
			warn("[Preview] Models.create(" .. tostring(character) .. ") failed: " .. tostring(result))
		end
	end
	self.model = model
	self.fallback.Visible = model == nil
	self:_step()
end

function Preview:_step()
	local model = self.model
	if not model or not self.frame.Parent then
		return
	end
	local time = os.clock() - self.started
	if not self.animateFailed and model.animate then
		local ok, err = pcall(model.animate, idleState(time))
		if not ok then
			self.animateFailed = true
			warn("[Preview] animate failed: " .. tostring(err))
		end
	end
	local yaw = -0.18 + math.sin(time * 0.65) * 0.12
	local ok, err = pcall(G.render, model.root, CFrame.Angles(0, yaw, 0), 1, true)
	if not ok then
		warn("[Preview] render failed: " .. tostring(err))
		self:_clear()
		self.fallback.Visible = true
	end
end

function Preview:destroy()
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
	self:_clear()
	if self.frame then
		self.frame:Destroy()
	end
end

return Preview
