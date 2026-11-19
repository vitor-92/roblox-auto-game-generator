-- Toy test of Bait Buddy: only the 30-second action, in grey shapes, seen
-- from the side. One player fishes with a robot partner and can switch roles:
--
-- * BAIT (default): swim with the left thumb (or WASD), get in front of a fish,
--   tap GRAB when it opens its mouth. Once hooked, push the stick against the
--   way the fish swims to help the rod. If a big fish swallows you, tap
--   TICKLE fast. The robot holds the rod.
-- * ROD: hold REEL (or Space) to wind the line, let go when the tension bar
--   reaches the red, or the line snaps. The robot is the bait.
--
-- No shop, no aquarium, no saving. All rules live in Fishing.luau.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Bots = require(script.Bots)
local Fishing = require(script.Fishing)

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera
local WORLD = Fishing.WORLD

local random = Random.new()
local function rand(): number
	return random:NextNumber()
end

local sim = Fishing.new(rand)
local rodBot = Bots.newRod(rand)
local baitBot = Bots.newBait(rand)
local role = "bait" -- "bait" | "rod"

--------------------------------------------------------------------------------
-- Scene
--------------------------------------------------------------------------------

local world = Instance.new("Folder")
world.Name = "ToyWorld"
world.Parent = Workspace

local function makePart(size: Vector3, color: Color3, cframe: CFrame?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.Color = color
	part.CFrame = cframe or CFrame.new()
	part.Parent = world
	return part
end

local function makeEllipsoid(size: Vector3, color: Color3): Part
	local part = makePart(size, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function grey(value: number): Color3
	return Color3.fromRGB(value, value, value)
end

local width = WORLD.right - WORLD.left + 60
local depth = WORLD.surface - WORLD.bottom
makePart(Vector3.new(width, 60, 1), grey(235), CFrame.new(0, WORLD.surface + 30, -8)) -- sky
makePart(Vector3.new(width, depth, 1), grey(175), CFrame.new(0, WORLD.surface - depth / 2, -8)) -- water
makePart(Vector3.new(width, 0.4, 2), grey(250), CFrame.new(0, WORLD.surface, -6)) -- surface line
makePart(Vector3.new(width, 6, 4), grey(95), CFrame.new(0, WORLD.bottom - 3, -4)) -- sea floor
makePart(Vector3.new(20, 1.5, 6), grey(120), CFrame.new(-9, 2, -2)) -- pier deck
for _, x in { -17, -9, -1 } do
	makePart(Vector3.new(1, 8, 1), grey(110), CFrame.new(x, -2, -3)) -- pier posts
end
local fisher = makePart(Vector3.new(2.4, 4, 2), grey(70), CFrame.new(-4, 4.8, 0))
local fisherHead = makeEllipsoid(Vector3.new(2, 2, 2), grey(70))
fisherHead.CFrame = CFrame.new(-4, 7.8, 0)
local rodStart = Vector3.new(-3, 5, 0)
local rodTip = Vector3.new(WORLD.anchorX, WORLD.anchorY, 0)
makePart(
	Vector3.new(0.35, 0.35, (rodTip - rodStart).Magnitude),
	grey(40),
	CFrame.lookAt((rodStart + rodTip) / 2, rodTip, Vector3.zAxis)
)

local line = makePart(Vector3.new(0.12, 0.12, 1), grey(20))
local baitBody = makeEllipsoid(Vector3.new(2.2, 2.6, 2.2), grey(55))
local baitRing = makePart(Vector3.new(0.8, 3.4, 3.4), grey(250))
baitRing.Shape = Enum.PartType.Cylinder
local baitSnorkel = makePart(Vector3.new(0.4, 1.8, 0.4), grey(20))

type FishView = { body: Part, tail: Part, eye: Part, mouth: Part }
local fishViews: { [number]: FishView } = {}

local SIZE_GREY = { S = 205, M = 160, L = 120, XL = 80 }

local function viewFor(fish): FishView
	local view = fishViews[fish.id]
	if view then
		return view
	end
	local r = fish.size.radius
	local color = if fish.shiny then grey(255) else grey(SIZE_GREY[fish.size.id])
	view = {
		body = makeEllipsoid(Vector3.new(r * 2.6, r * 1.6, r * 1.4), color),
		tail = makePart(Vector3.new(r * 0.9, r * 0.9, r * 0.3), color),
		eye = makeEllipsoid(Vector3.new(r * 0.32, r * 0.32, r * 0.32), grey(15)),
		mouth = makePart(Vector3.new(r * 0.5, r * 0.15, r * 0.3), grey(25)),
	}
	if fish.shiny then
		view.body.Material = Enum.Material.Neon
		view.tail.Material = Enum.Material.Neon
	end
	fishViews[fish.id] = view
	return view
end

local function updateFish()
	local alive = {}
	for _, fish in sim.fish do
		alive[fish.id] = true
		local view = viewFor(fish)
		local r = fish.size.radius
		local facing = if fish.vx >= 0 then 1 else -1
		local wiggle = math.sin(sim.time * (if fish.state == "hooked" then 14 else 6) + fish.id)
			* 0.25
		local base = CFrame.new(fish.x, fish.y, 0) * CFrame.Angles(0, 0, wiggle * 0.3)
		local turn = if facing > 0 then CFrame.new() else CFrame.Angles(0, math.pi, 0)
		local origin = base * turn
		view.body.CFrame = origin
		view.tail.CFrame = origin
			* CFrame.new(-r * 1.55, 0, 0)
			* CFrame.Angles(0, 0, math.rad(45) + wiggle)
		view.eye.CFrame = origin * CFrame.new(r * 0.75, r * 0.3, r * 0.6)
		local open = fish.mouth
		view.mouth.Size = Vector3.new(r * 0.5, r * (0.15 + 0.9 * open), r * 0.3)
		view.mouth.CFrame = origin * CFrame.new(r * 1.15, -r * 0.15, r * 0.5)
	end
	for id, view in fishViews do
		if not alive[id] then
			view.body:Destroy()
			view.tail:Destroy()
			view.eye:Destroy()
			view.mouth:Destroy()
			fishViews[id] = nil
		end
	end
end

--------------------------------------------------------------------------------
-- HUD
--------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "ToyHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function makeLabel(position: UDim2, size: UDim2, textSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundColor3 = grey(20)
	label.BackgroundTransparency = 0.35
	label.BorderSizePixel = 0
	label.TextColor3 = grey(255)
	label.Font = Enum.Font.GothamBold
	label.TextSize = textSize
	label.TextWrapped = true
	label.Position = position
	label.Size = size
	label.Text = ""
	label.Parent = gui
	return label
end

local function makeBar(position: UDim2, size: UDim2, title: string)
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = grey(20)
	frame.BackgroundTransparency = 0.3
	frame.BorderSizePixel = 0
	frame.Position = position
	frame.Size = size
	frame.Parent = gui
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = grey(230)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = frame
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.TextColor3 = grey(255)
	label.TextStrokeTransparency = 0.4
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.Text = title
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = 3
	label.Parent = frame
	return frame, fill, label
end

local statsLabel = makeLabel(UDim2.new(1, -262, 0, 48), UDim2.fromOffset(250, 52), 15)
local roleButton = Instance.new("TextButton")
roleButton.BackgroundColor3 = grey(235)
roleButton.BorderSizePixel = 0
roleButton.TextColor3 = grey(20)
roleButton.Font = Enum.Font.GothamBold
roleButton.TextSize = 16
roleButton.Position = UDim2.fromOffset(12, 48)
roleButton.Size = UDim2.fromOffset(210, 52)
roleButton.Parent = gui

local breathFrame, breathFill, breathLabel =
	makeBar(UDim2.new(0.5, -150, 0, 52), UDim2.fromOffset(300, 22), "BREATH")
local tensionFrame, tensionFill, tensionLabel =
	makeBar(UDim2.new(0.5, -150, 0, 52), UDim2.fromOffset(300, 26), "TENSION")
local redZone = Instance.new("Frame")
redZone.BackgroundColor3 = grey(0)
redZone.BackgroundTransparency = 0.2
redZone.BorderSizePixel = 0
redZone.Position = UDim2.fromScale(0.85, 0)
redZone.Size = UDim2.fromScale(0.15, 1)
redZone.ZIndex = 2
redZone.Parent = tensionFrame
local lineFrame, lineFill, lineLabel =
	makeBar(UDim2.new(0.5, -150, 0, 82), UDim2.fromOffset(300, 18), "LINE")

local swallowLabel = makeLabel(UDim2.new(0.5, -170, 0.32, 0), UDim2.fromOffset(340, 70), 24)
swallowLabel.Visible = false
local toast = makeLabel(UDim2.new(0.5, -170, 0.2, 0), UDim2.fromOffset(340, 44), 20)
toast.Visible = false
local help = makeLabel(UDim2.new(0.5, -230, 1, -160), UDim2.fromOffset(460, 60), 15)

local actionButton = Instance.new("TextButton")
actionButton.BackgroundColor3 = grey(20)
actionButton.BackgroundTransparency = 0.3
actionButton.BorderSizePixel = 0
actionButton.TextColor3 = grey(255)
actionButton.Font = Enum.Font.GothamBold
actionButton.TextSize = 26
actionButton.Position = UDim2.new(1, -176, 1, -136)
actionButton.Size = UDim2.fromOffset(160, 120)
actionButton.Parent = gui

-- Floating thumbstick on the left half of the screen.
local stickBase = Instance.new("Frame")
stickBase.BackgroundColor3 = grey(20)
stickBase.BackgroundTransparency = 0.6
stickBase.BorderSizePixel = 0
stickBase.Size = UDim2.fromOffset(130, 130)
stickBase.AnchorPoint = Vector2.new(0.5, 0.5)
stickBase.Visible = false
stickBase.Parent = gui
local stickCorner = Instance.new("UICorner")
stickCorner.CornerRadius = UDim.new(0.5, 0)
stickCorner.Parent = stickBase
local stickKnob = Instance.new("Frame")
stickKnob.BackgroundColor3 = grey(240)
stickKnob.BackgroundTransparency = 0.2
stickKnob.BorderSizePixel = 0
stickKnob.Size = UDim2.fromOffset(56, 56)
stickKnob.AnchorPoint = Vector2.new(0.5, 0.5)
stickKnob.Position = UDim2.fromScale(0.5, 0.5)
stickKnob.Parent = stickBase
local knobCorner = Instance.new("UICorner")
knobCorner.CornerRadius = UDim.new(0.5, 0)
knobCorner.Parent = stickKnob

--------------------------------------------------------------------------------
-- Input
--------------------------------------------------------------------------------

local stickInput: InputObject? = nil
local stickOrigin = Vector2.zero
local stickVector = Vector2.zero -- x right, y up, length up to 1
local STICK_RADIUS = 60

local grabPressed = false
local tickleTaps = 0
local reelHeld = false
local reelKeyHeld = false

local function pressAction()
	if role == "bait" then
		if sim.phase == "hooked" and sim.swallowed then
			tickleTaps += 1
		elseif sim.phase == "free" then
			grabPressed = true
		end
	else
		reelHeld = true
	end
end

actionButton.InputBegan:Connect(function(input)
	if
		input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1
	then
		pressAction()
	end
end)
actionButton.InputEnded:Connect(function(input)
	if
		input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1
	then
		reelHeld = false
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if input.UserInputType == Enum.UserInputType.Touch then
		if
			not processed
			and stickInput == nil
			and input.Position.X < camera.ViewportSize.X * 0.5
		then
			stickInput = input
			stickOrigin = Vector2.new(input.Position.X, input.Position.Y)
			stickVector = Vector2.zero
			stickBase.Position = UDim2.fromOffset(stickOrigin.X, stickOrigin.Y)
			stickKnob.Position = UDim2.fromScale(0.5, 0.5)
			stickBase.Visible = true
		end
		return
	end
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E then
		if role == "rod" then
			reelKeyHeld = true
		else
			pressAction()
		end
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if input == stickInput then
		local delta = Vector2.new(input.Position.X, input.Position.Y) - stickOrigin
		if delta.Magnitude > STICK_RADIUS then
			delta = delta.Unit * STICK_RADIUS
		end
		stickKnob.Position = UDim2.new(0.5, delta.X, 0.5, delta.Y)
		stickVector = Vector2.new(delta.X, -delta.Y) / STICK_RADIUS
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input == stickInput then
		stickInput = nil
		stickVector = Vector2.zero
		stickBase.Visible = false
	end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E then
		reelKeyHeld = false
	end
end)

local function keyboardVector(): Vector2
	local x, y = 0, 0
	if
		UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left)
	then
		x -= 1
	end
	if
		UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right)
	then
		x += 1
	end
	if
		UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up)
	then
		y += 1
	end
	if
		UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
	then
		y -= 1
	end
	return Vector2.new(x, y)
end

--------------------------------------------------------------------------------
-- Session
--------------------------------------------------------------------------------

local sessionSeconds = 0
local toastUntil = 0
local helpUntil = 10

local function showToast(text: string, seconds: number?)
	toast.Text = text
	toast.Visible = true
	toastUntil = os.clock() + (seconds or 1.6)
end

local function setRole(newRole: string)
	role = newRole
	reelHeld, reelKeyHeld, grabPressed, tickleTaps = false, false, false, 0
	sim:resetBait()
	helpUntil = sessionSeconds + 10
end

roleButton.Activated:Connect(function()
	setRole(if role == "bait" then "rod" else "bait")
end)

local function describe(fish): string
	return string.format(
		"%s%s fish, %.1f kg",
		if fish.shiny then "SHINY " else "",
		fish.size.name,
		fish.kg
	)
end

local ESCAPE_TEXT = {
	snap = "LINE SNAPPED",
	deep = "IT TOOK THE LINE TO THE DEEP",
	swallowed = "IT SWAM OFF WITH YOU... AND SPAT YOU OUT",
}

local function handleEvents(events)
	for _, event in events do
		if event.type == "grab" then
			showToast("HOOKED: " .. describe(event.fish), 1.2)
		elseif event.type == "miss" then
			showToast("MISSED - the fish got scared", 1)
		elseif event.type == "caught" then
			showToast(
				(if event.swallowed then "LANDED (with you inside!) " else "CAUGHT! ")
					.. describe(event.fish),
				2.4
			)
		elseif event.type == "escape" then
			showToast(ESCAPE_TEXT[event.reason] or "IT GOT AWAY", 2)
		elseif event.type == "breath" then
			showToast("OUT OF BREATH", 1.6)
		elseif event.type == "spit" then
			showToast("SPAT OUT! Hold on, it is dizzy", 1.6)
		elseif event.type == "swallow" then
			showToast("SWALLOWED!", 1)
		end
	end
end

local function updateHud()
	roleButton.Text = if role == "bait"
		then "YOU: BAIT  (switch to rod)"
		else "YOU: ROD  (switch to bait)"
	local stats = sim.stats
	statsLabel.Text = string.format(
		"caught %d   lost %d\nbiggest %s   played %d:%02d",
		stats.caught,
		stats.escaped,
		if stats.biggestKg > 0 then string.format("%.1f kg", stats.biggestKg) else "-",
		math.floor(sessionSeconds / 60),
		math.floor(sessionSeconds % 60)
	)

	local hooked = sim.phase == "hooked"
	breathFrame.Visible = sim.phase == "free"
	breathFill.Size = UDim2.fromScale(sim.breath, 1)
	breathLabel.Text = "BREATH"
	tensionFrame.Visible = hooked
	lineFrame.Visible = hooked
	if hooked then
		tensionFill.Size = UDim2.fromScale(sim.tension, 1)
		tensionFill.BackgroundColor3 = if sim.tension > 0.85 then grey(255) else grey(170)
		tensionLabel.Text = if sim.tension > 0.85 then "TENSION - LET GO!" else "TENSION"
		lineFill.Size = UDim2.fromScale(math.clamp(sim.line / WORLD.lineMax, 0, 1), 1)
		lineLabel.Text = string.format("LINE OUT %d m", math.floor(sim.line))
	end

	swallowLabel.Visible = hooked and sim.swallowed
	if swallowLabel.Visible then
		local need = sim.hooked.size.tickles
		swallowLabel.Text = string.format(
			"%s  %d/%d   %.1fs",
			if role == "bait" then "SWALLOWED! TAP TICKLE" else "YOUR BUDDY WAS SWALLOWED",
			math.min(sim.tickles, need),
			need,
			math.max(0, sim.swallowTimer)
		)
	end

	if role == "bait" then
		if hooked and sim.swallowed then
			actionButton.Text = "TICKLE!"
		elseif hooked then
			actionButton.Text = "HOLD ON\n(stick against it)"
		elseif sim.phase == "free" and sim:grabbable() then
			actionButton.Text = "GRAB!"
		else
			actionButton.Text = "GRAB"
		end
		actionButton.BackgroundTransparency = if sim.phase == "free" and sim:grabbable()
			then 0
			else 0.3
		help.Text =
			"Swim with your left thumb (or WASD). Get in front of a fish, and when it opens its mouth, tap GRAB. Bigger fish live deeper."
	else
		actionButton.Text = if reelHeld or reelKeyHeld then "REELING" else "REEL\n(hold)"
		actionButton.BackgroundTransparency = if reelHeld or reelKeyHeld then 0 else 0.3
		help.Text =
			"Your buddy is the bait. When a fish bites, hold REEL (or Space) and let go before the tension hits the black zone."
	end
	help.Visible = sessionSeconds < helpUntil

	if toast.Visible and os.clock() > toastUntil then
		toast.Visible = false
	end
end

local function updateBait()
	local bait = sim.bait
	local swallowed = sim.phase == "hooked" and sim.swallowed
	local transparency = if swallowed then 1 else 0
	baitBody.Transparency = transparency
	baitRing.Transparency = transparency
	baitSnorkel.Transparency = transparency
	local origin = CFrame.new(bait.x, bait.y, 1)
	baitBody.CFrame = origin
	baitRing.CFrame = origin * CFrame.new(0, -0.2, 0) * CFrame.Angles(0, 0, math.rad(90))
	baitSnorkel.CFrame = origin * CFrame.new(0.9, 1.4, 0)

	local tip = Vector3.new(WORLD.anchorX, WORLD.anchorY, 0)
	local hook = Vector3.new(bait.x, bait.y + 1.2, 0.5)
	local distance = (hook - tip).Magnitude
	line.Size = Vector3.new(0.12, 0.12, math.max(distance, 0.1))
	line.CFrame = CFrame.lookAt((tip + hook) / 2, hook, Vector3.zAxis)

	-- The fisher leans back while reeling.
	local reeling = sim.phase == "hooked"
		and (if role == "rod" then reelHeld or reelKeyHeld else rodBot.reel)
	local lean = if reeling then math.rad(-12) else 0
	fisher.CFrame = CFrame.new(-4, 4.8, 0) * CFrame.Angles(0, 0, lean)
	fisherHead.CFrame = fisher.CFrame * CFrame.new(0, 3, 0)
end

local cameraFocus = Vector3.new(0, -20, 0)

local function updateCamera(dt: number)
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	camera.FieldOfView = 50
	local bait = sim.bait
	local want = Vector3.new(math.clamp(bait.x, -40, 40), math.clamp(bait.y, -46, -8), 0)
	cameraFocus = cameraFocus:Lerp(want, math.min(1, dt * 3))
	camera.CFrame = CFrame.lookAt(cameraFocus + Vector3.new(0, 4, 82), cameraFocus)
end

--------------------------------------------------------------------------------
-- Frame loop
--------------------------------------------------------------------------------

camera.CameraType = Enum.CameraType.Scriptable

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 20)
	sessionSeconds += dt

	local input
	if role == "bait" then
		local move = stickVector + keyboardVector()
		if move.Magnitude > 1 then
			move = move.Unit
		end
		input = {
			moveX = move.X,
			moveY = move.Y,
			grab = grabPressed,
			tickles = tickleTaps,
			reel = Bots.rod(rodBot, sim, dt),
		}
	else
		input = Bots.bait(baitBot, sim, dt)
		input.reel = reelHeld or reelKeyHeld
	end
	grabPressed = false
	tickleTaps = 0

	handleEvents(sim:step(dt, input))
	updateFish()
	updateBait()
	updateCamera(dt)
	updateHud()
end)
