--!nocheck
-- Input for the local player: keyboard + mouse (port of input.ts / game/controls.ts) and
-- touch (port of touch.ts: floating joystick on the left, attack and super buttons on the
-- right; tap = auto-aim, drag = manual aim, release fires). Also draws the aim line.
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local S = require(ReplicatedStorage.Shared.Sim)
local Coords = require(script.Parent.Render.Coords)
local Kit = require(script.Parent.UI.Kit)
local Locale = require(script.Parent.Locale)

local Controls = {}
Controls.__index = Controls

local JOYSTICK_RADIUS = 60
local AIM_DRAG_RADIUS = 80
local TAP_PIXELS = 14
local FIRE_HOLD = 0.15

-- Keys the game already uses (the super key can't be one of them).
Controls.RESERVED = {
	W = true, A = true, S = true, D = true, Up = true, Down = true, Left = true, Right = true,
	Space = true, Escape = true, One = true, Two = true, Three = true, Four = true, Five = true, Six = true,
}

-- The default Roblox character controls (thumbstick, jump) are not used.
task.spawn(function()
	local ok, playerModule = pcall(function()
		return require(Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
	end)
	if ok and playerModule then
		pcall(function()
			playerModule:GetControls():Disable()
		end)
	end
end)

local function abilityRange(ability)
	if S.abilityRange then
		return S.abilityRange(ability)
	end
	return ability.range or ability.distance or 6
end

-- game: the Game renderer (player(), screenToSim(v), playerScreenPosition(), camera, menuOpen(), superKey)
function Controls.new(gameView, gui, superKeyName, superButton)
	local self = setmetatable({}, Controls)
	self.game = gameView
	self.superKey = Enum.KeyCode[superKeyName or "Q"] or Enum.KeyCode.Q
	self.left = false
	self.right = false
	self.superClick = false
	self.superClickUntil = 0
	self.connections = {}
	self.touchActive = false
	self.move = { x = 0, y = 0 }
	self.drags = {}
	self.fireUntil = { attack = 0, super = 0 }
	self.fireAim = { attack = { x = 0, y = 0 }, super = { x = 0, y = 0 } }

	-- Aim line: a flat neon strip on the ground.
	local line = Instance.new("Part")
	line.Name = "AimLine"
	line.Anchored = true
	line.CanCollide = false
	line.CanQuery = false
	line.CanTouch = false
	line.CastShadow = false
	line.Material = Enum.Material.Neon
	line.Color = Color3.new(1, 1, 1)
	line.Transparency = 1
	line.Size = Vector3.new(0.35 * Coords.SCALE, 0.05, 1)
	line.Parent = workspace
	self.aimLine = line

	local function on(signal, fn)
		table.insert(self.connections, signal:Connect(fn))
	end

	on(UserInputService.InputBegan, function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then
			local player = self.game:player()
			local ready = player and player.superCharge >= 1
			if UserInputService:IsKeyDown(self.superKey) and ready then
				self.superClick = true
			else
				self.left = true
			end
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 and not processed then
			self.right = true
		end
	end)
	on(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			self.left = false
			self.superClick = false
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			self.right = false
		end
	end)
	on(UserInputService.WindowFocusReleased, function()
		self.left, self.right, self.superClick = false, false, false
	end)

	if UserInputService.TouchEnabled then
		self:buildTouch(gui, superButton)
	end
	return self
end

---------------------------------------------------------------------------
-- Touch
---------------------------------------------------------------------------
function Controls:buildTouch(gui, superButton)
	local root = Kit.new("Frame", { Name = "TouchControls", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = gui })
	self.touchRoot = root
	local zone = Kit.new("TextButton", {
		Name = "JoyZone",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.new(0.45, 0, 0.7, 0),
		Position = UDim2.fromScale(0, 0.3),
		BackgroundTransparency = 1,
		ZIndex = 1,
		Parent = root,
	})
	local base = Kit.new("Frame", {
		Name = "JoyBase",
		Size = UDim2.fromOffset(JOYSTICK_RADIUS * 2, JOYSTICK_RADIUS * 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.6,
		Visible = false,
		ZIndex = 2,
		Parent = root,
	}, { Kit.corner(JOYSTICK_RADIUS), Kit.stroke(3, Color3.new(1, 1, 1)) })
	local knob = Kit.new("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(52, 52),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.15,
		ZIndex = 3,
		Parent = base,
	}, { Kit.corner(26) })
	self.joyBase, self.joyKnob = base, knob

	local attack = Kit.new("TextButton", {
		Name = "Attack",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromOffset(110, 110),
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -40, 1, -50),
		BackgroundColor3 = Kit.COLORS.tomato,
		BackgroundTransparency = 0.1,
		ZIndex = 5,
		Parent = root,
	}, { Kit.corner(55), Kit.stroke(4) })
	Kit.label({ Text = "🎯", TextSize = 40, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = attack })
	self.attackButton = attack

	if not superButton then
		superButton = Kit.new("TextButton", {
			Name = "Super",
			Text = "",
			AutoButtonColor = false,
			Size = UDim2.fromOffset(84, 84),
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -170, 1, -30),
			BackgroundColor3 = Kit.COLORS.gold,
			BackgroundTransparency = 0.1,
			ZIndex = 5,
			Parent = root,
		}, { Kit.corner(42), Kit.stroke(4) })
		Kit.label({ Text = Locale.t("SUPER"), TextSize = 16, Size = UDim2.fromScale(1, 1), ZIndex = 6, TextColor3 = Kit.COLORS.white, stroke = 2, Parent = superButton })
		self.ownSuper = superButton
	end
	self.superButton = superButton

	local function begin(input, ability)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		self.touchActive = true
		self.drags[ability] = { input = input, start = input.Position, dx = 0, dy = 0 }
	end
	table.insert(self.connections, attack.InputBegan:Connect(function(input)
		begin(input, "attack")
	end))
	table.insert(self.connections, superButton.InputBegan:Connect(function(input)
		begin(input, "super")
	end))
	table.insert(self.connections, zone.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch or self.joyInput then
			return
		end
		self.touchActive = true
		self.joyInput = input
		self.joyOrigin = input.Position
		base.Visible = true
		base.Position = UDim2.fromOffset(input.Position.X, input.Position.Y)
		knob.Position = UDim2.fromScale(0.5, 0.5)
	end))
	table.insert(self.connections, UserInputService.TouchMoved:Connect(function(input)
		if input == self.joyInput then
			local dx = input.Position.X - self.joyOrigin.X
			local dy = input.Position.Y - self.joyOrigin.Y
			local len = math.sqrt(dx * dx + dy * dy)
			local k = if len > JOYSTICK_RADIUS then JOYSTICK_RADIUS / len else 1
			knob.Position = UDim2.new(0.5, dx * k, 0.5, dy * k)
			self.move = if len < 6 then { x = 0, y = 0 } else { x = dx * k / JOYSTICK_RADIUS, y = dy * k / JOYSTICK_RADIUS }
		end
		for _, drag in self.drags do
			if drag.input == input then
				drag.dx = input.Position.X - drag.start.X
				drag.dy = input.Position.Y - drag.start.Y
			end
		end
	end))
	table.insert(self.connections, UserInputService.TouchEnded:Connect(function(input)
		if input == self.joyInput then
			self.joyInput = nil
			self.move = { x = 0, y = 0 }
			base.Visible = false
		end
		for ability, drag in self.drags do
			if drag.input == input then
				local tap = math.sqrt(drag.dx ^ 2 + drag.dy ^ 2) < TAP_PIXELS
				self.fireAim[ability] = if tap then { x = 0, y = 0 } else self:dragAim(drag)
				self.fireUntil[ability] = os.clock() + FIRE_HOLD
				self.drags[ability] = nil
			end
		end
	end))
end

function Controls:dragAim(drag)
	local len = math.sqrt(drag.dx ^ 2 + drag.dy ^ 2)
	local k = math.min(1, len / AIM_DRAG_RADIUS) / (if len > 0 then len else 1)
	return { x = drag.dx * k, y = drag.dy * k }
end

function Controls:touchAiming()
	for _, ability in { "super", "attack" } do
		local drag = self.drags[ability]
		if drag and math.sqrt(drag.dx ^ 2 + drag.dy ^ 2) >= TAP_PIXELS then
			return ability, self:dragAim(drag)
		end
	end
	return nil
end

function Controls:readTouch(ranges)
	local now = os.clock()
	local fireAttack = now < self.fireUntil.attack
	local fireSuper = now < self.fireUntil.super
	local slot = if fireSuper then "super" else "attack"
	local aim = if fireSuper or fireAttack then self.fireAim[slot] else { x = 0, y = 0 }
	local simAim = self.game:screenToSim({ x = aim.x * ranges[slot], y = aim.y * ranges[slot] })
	return { move = self.game:screenToSim(self.move), aim = simAim, attack = fireAttack, super = fireSuper }
end

---------------------------------------------------------------------------
-- Keyboard / mouse
---------------------------------------------------------------------------
local function down(...)
	for _, key in { ... } do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return false
end

function Controls:readMouseAim(origin)
	local camera = workspace.CurrentCamera
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	if math.abs(ray.Direction.Y) < 1e-4 then
		return { x = 0, y = 0 }
	end
	local t = -ray.Origin.Y / ray.Direction.Y
	if t <= 0 then
		return { x = 0, y = 0 }
	end
	local hit = ray.Origin + ray.Direction * t
	local hx, hy = Coords.toSim(hit)
	return { x = hx - origin.x, y = hy - origin.y }
end

function Controls:readDesktop()
	local mx = (if down(Enum.KeyCode.D, Enum.KeyCode.Right) then 1 else 0) - (if down(Enum.KeyCode.A, Enum.KeyCode.Left) then 1 else 0)
	local my = (if down(Enum.KeyCode.S, Enum.KeyCode.Down) then 1 else 0) - (if down(Enum.KeyCode.W, Enum.KeyCode.Up) then 1 else 0)
	local at = self.game:playerSimPosition()
	local aim = if at and UserInputService.MouseEnabled then self:readMouseAim(at) else { x = 0, y = 0 }
	return {
		move = self.game:screenToSim({ x = mx, y = my }),
		aim = aim,
		attack = self.left or down(Enum.KeyCode.Space),
		super = self.right or self.superClick,
	}
end

-- Super key held: the super's aim line shows (and a click fires it).
function Controls:superAiming()
	return UserInputService:IsKeyDown(self.superKey)
end

function Controls:read()
	local player = self.game:player()
	if self.touchActive and player then
		local kit = S.KITS[player.character]
		local ranges = { attack = abilityRange(kit.attack), super = abilityRange(kit.super) }
		local ability, aim = self:touchAiming()
		if ability and player.alive then
			self:placeLine(self.game:screenToSim(aim), ranges[ability], ability, false)
		else
			self:hideAim()
		end
		return self:readTouch(ranges)
	end
	local input = self:readDesktop()
	if player then
		local kit = S.KITS[player.character]
		local ready = player.superCharge >= 1
		local ability = if self:superAiming() or input.super then "super" else "attack"
		local len = math.sqrt(input.aim.x ^ 2 + input.aim.y ^ 2)
		if not player.alive or len < 0.01 or self.game:menuOpen() then
			self:hideAim()
		else
			self:placeLine({ x = input.aim.x / len, y = input.aim.y / len }, abilityRange(kit[ability]), ability, ability == "super" and not ready)
		end
	end
	if os.clock() < self.superClickUntil then
		input.super = true
		input.aim = { x = 0, y = 0 }
	end
	return input
end

-- The desktop SUPER button (HUD) was clicked: fire the super auto-aimed.
function Controls:pressSuper()
	self.superClickUntil = os.clock() + 0.15
end

-- Touch buttons hide when the match is over.
function Controls:setVisible(visible)
	if self.touchRoot and self.touchRoot.Visible ~= visible then
		self.touchRoot.Visible = visible
	end
end

function Controls:hideAim()
	self.aimLine.Transparency = 1
end

function Controls:placeLine(direction, range, ability, faint)
	-- Studio recording autopilot (Room:applyAutopilot): the bot AI aims, not the mouse, so no guide.
	if Players.LocalPlayer and Players.LocalPlayer:GetAttribute("Autopilot") then
		return self:hideAim()
	end
	local at = self.game:playerSimPosition()
	if not at then
		return self:hideAim()
	end
	local length = math.sqrt(direction.x ^ 2 + direction.y ^ 2) * range
	if length <= 0.05 then
		return self:hideAim()
	end
	local dx, dy = direction.x, direction.y
	local dl = math.sqrt(dx * dx + dy * dy)
	dx, dy = dx / dl, dy / dl
	local s = Coords.SCALE
	local from = Coords.toWorld(at.x, at.y, 0.06)
	local mid = from + Vector3.new(dx, 0, dy) * (length * s / 2)
	self.aimLine.Size = Vector3.new((if ability == "super" then 0.56 else 0.35) * s, 0.05, length * s)
	self.aimLine.CFrame = CFrame.lookAt(mid, mid + Vector3.new(dx, 0, dy))
	self.aimLine.Color = if ability == "super" then Color3.fromHex("ffb300") else Color3.new(1, 1, 1)
	self.aimLine.Transparency = if faint then 0.82 else 0.5
end

function Controls:destroy()
	for _, c in self.connections do
		c:Disconnect()
	end
	self.aimLine:Destroy()
	if self.touchRoot then
		self.touchRoot:Destroy()
	end
end

return Controls
