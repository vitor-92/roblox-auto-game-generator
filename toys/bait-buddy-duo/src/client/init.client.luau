-- Duo toy test of Bait Buddy, client side. Same scene and controls as the
-- solo toy (toys/bait-buddy), but the fishing runs on the server: this script
-- sends the stick, taps and reel button, and draws the snapshots it receives,
-- Net.INTERP seconds behind so the fish move smoothly. Only the player's own
-- swimming is predicted locally, so the stick answers at once.
--
-- Buttons: SWAP (trade roles with the partner or the robot), JOIN (take the
-- robot's seat next to another player), LEAVE (back to fishing alone) and
-- LAG (add a fake round trip to feel a slow connection).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fishing = require(Shared:WaitForChild("Fishing"))
local Net = require(Shared:WaitForChild("Net"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local snapshotRemote = Remotes:WaitForChild("Snapshot") :: UnreliableRemoteEvent
local eventRemote = Remotes:WaitForChild("Event") :: RemoteEvent
local inputRemote = Remotes:WaitForChild("Input") :: RemoteEvent
local pingRemote = Remotes:WaitForChild("Ping") :: RemoteFunction

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera
local WORLD = Fishing.WORLD

--------------------------------------------------------------------------------
-- Network state
--------------------------------------------------------------------------------

local mySession = 0
local myRole: string? = nil -- "bait" | "rod"
local partnerName = "" -- empty: the robot
local lobby = {}

local snaps = {} -- decoded snapshots of my session, oldest first
local latest = nil
local renderT: number? = nil
local predicted = nil -- my own bait while I swim: { x, y }
local predHistory: { [number]: { x: number, y: number } } = {}
local moveSeq = 0
local rtt = 0.1
local lagIndex = 1
local netStats = nil

local function resetView()
	table.clear(snaps)
	latest, renderT, predicted = nil, nil, nil
	table.clear(predHistory)
end

local function reconcile(snap)
	if myRole ~= "bait" or snap.phase ~= "free" then
		predicted = nil
		return
	end
	if not predicted then
		predicted = { x = snap.bait.x, y = snap.bait.y }
		table.clear(predHistory)
		return
	end
	local past = predHistory[snap.ackSeq]
	if not past then
		return
	end
	local ex, ey = snap.bait.x - past.x, snap.bait.y - past.y
	local drift = math.sqrt(ex * ex + ey * ey)
	local share = if drift > 8 then 1 elseif drift > 1 then 0.25 else 0
	if share > 0 then
		predicted.x += ex * share
		predicted.y += ey * share
		for seq, entry in predHistory do
			if seq >= snap.ackSeq then
				entry.x += ex * share
				entry.y += ey * share
			end
		end
	end
	for seq in predHistory do
		if seq < snap.ackSeq then
			predHistory[seq] = nil
		end
	end
end

snapshotRemote.OnClientEvent:Connect(function(packet)
	if typeof(packet) ~= "buffer" then
		return
	end
	local snap = Net.decode(packet, Fishing.SIZES)
	if snap.session ~= mySession then
		return
	end
	if latest and snap.t <= latest.t then
		return -- arrived out of order
	end
	snap.received = os.clock()
	table.insert(snaps, snap)
	latest = snap
	while #snaps > 30 do
		table.remove(snaps, 1)
	end
	reconcile(snap)
end)

local function lerp(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

-- The world as it was at renderT: fish and bait interpolated between the two
-- snapshots around it.
local function viewAt(t: number)
	local b = #snaps
	while b > 1 and snaps[b - 1].t >= t do
		b -= 1
	end
	local after = snaps[b]
	local before = snaps[b - 1]
	if not before or t >= after.t then
		return { fish = after.fish, bait = after.bait }
	end
	local alpha = math.clamp((t - before.t) / math.max(after.t - before.t, 1e-3), 0, 1)
	local old = {}
	for _, fish in before.fish do
		old[fish.id] = fish
	end
	local fishList = {}
	for _, fish in after.fish do
		local prev = old[fish.id]
		if prev then
			table.insert(fishList, {
				id = fish.id,
				size = fish.size,
				shiny = fish.shiny,
				kg = fish.kg,
				state = if alpha < 0.5 then prev.state else fish.state,
				vx = if alpha < 0.5 then prev.vx else fish.vx,
				x = lerp(prev.x, fish.x, alpha),
				y = lerp(prev.y, fish.y, alpha),
				mouth = lerp(prev.mouth, fish.mouth, alpha),
			})
		else
			table.insert(fishList, fish)
		end
	end
	return {
		fish = fishList,
		bait = {
			x = lerp(before.bait.x, after.bait.x, alpha),
			y = lerp(before.bait.y, after.bait.y, alpha),
		},
	}
end

--------------------------------------------------------------------------------
-- Scene (same grey shapes as the solo toy)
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

local clock = 0

local function drawFish(fishList)
	local alive = {}
	for _, fish in fishList do
		alive[fish.id] = true
		local view = viewFor(fish)
		local r = fish.size.radius
		local facing = if fish.vx >= 0 then 1 else -1
		local wiggle = math.sin(clock * (if fish.state == "hooked" then 14 else 6) + fish.id) * 0.25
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

local function makeButton(position: UDim2, size: UDim2, textSize: number): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = grey(235)
	button.BorderSizePixel = 0
	button.TextColor3 = grey(20)
	button.Font = Enum.Font.GothamBold
	button.TextSize = textSize
	button.TextWrapped = true
	button.Position = position
	button.Size = size
	button.Parent = gui
	return button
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

local roleButton = makeButton(UDim2.fromOffset(12, 48), UDim2.fromOffset(210, 52), 15)
local leaveButton = makeButton(UDim2.fromOffset(12, 106), UDim2.fromOffset(210, 40), 14)
local lagButton = makeButton(UDim2.fromOffset(12, 152), UDim2.fromOffset(210, 36), 13)
local statsLabel = makeLabel(UDim2.new(1, -262, 0, 48), UDim2.fromOffset(250, 52), 15)
local netLabel = makeLabel(UDim2.new(1, -262, 0, 104), UDim2.fromOffset(250, 52), 12)

-- Up to three JOIN buttons for players fishing with a robot.
local joinButtons = {}
for index = 1, 3 do
	local button =
		makeButton(UDim2.new(1, -262, 0, 160 + (index - 1) * 46), UDim2.fromOffset(250, 40), 14)
	button.BackgroundColor3 = grey(255)
	button.Visible = false
	table.insert(joinButtons, button)
end

local breathFrame, breathFill =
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

local toastUntil = 0
local helpUntil = 12
local sessionSeconds = 0

local function showToast(text: string, seconds: number?)
	toast.Text = text
	toast.Visible = true
	toastUntil = os.clock() + (seconds or 1.6)
end

--------------------------------------------------------------------------------
-- Input
--------------------------------------------------------------------------------

local stickInput: InputObject? = nil
local stickOrigin = Vector2.zero
local stickVector = Vector2.zero -- x right, y up, length up to 1
local STICK_RADIUS = 60

local reelHeld = false
local reelKeyHeld = false
local reelSent = false

-- The view drawn this frame, used to pick the fish a GRAB means.
local drawnFish = {}
local drawnBait = { x = 0, y = 0 }

local function grabTarget(): number
	local best, bestDistance = 0, math.huge
	for _, fish in drawnFish do
		local distance = Fishing.reachDistance(fish, drawnBait)
		if distance and distance < bestDistance then
			best, bestDistance = fish.id, distance
		end
	end
	return best
end

local function pressAction()
	if not latest then
		return
	end
	if myRole == "bait" then
		if latest.phase == "hooked" and latest.swallowed then
			inputRemote:FireServer("tickle")
		elseif latest.phase == "free" then
			inputRemote:FireServer("grab", grabTarget(), rtt + Net.INTERP)
		end
	elseif myRole == "rod" then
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
		if myRole == "rod" then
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

local function stickMove(): Vector2
	local move = stickVector + keyboardVector()
	return if move.Magnitude > 1 then move.Unit else move
end

roleButton.Activated:Connect(function()
	if latest and latest.phase == "hooked" then
		showToast("Not while a fish is on the line", 1.2)
		return
	end
	inputRemote:FireServer("swap")
end)

leaveButton.Activated:Connect(function()
	inputRemote:FireServer("leave")
end)

lagButton.Activated:Connect(function()
	lagIndex = lagIndex % #Net.LAG_STEPS + 1
	inputRemote:FireServer("lag", Net.LAG_STEPS[lagIndex])
end)

for _, button in joinButtons do
	button.Activated:Connect(function()
		local id = button:GetAttribute("SessionId")
		if id then
			inputRemote:FireServer("join", id)
		end
	end)
end

--------------------------------------------------------------------------------
-- Server messages
--------------------------------------------------------------------------------

local function describe(event): string
	return string.format(
		"%s%s fish, %.1f kg",
		if event.shiny then "SHINY " else "",
		event.size or "?",
		event.kg or 0
	)
end

local ESCAPE_TEXT = {
	snap = "LINE SNAPPED",
	deep = "IT TOOK THE LINE TO THE DEEP",
	swallowed = "IT SWAM OFF WITH THE BAIT... AND SPAT IT OUT",
}

local function handleEvents(events)
	for _, event in events do
		if event.type == "grab" then
			showToast("HOOKED: " .. describe(event), 1.2)
		elseif event.type == "miss" then
			showToast("MISSED - the fish got scared", 1)
		elseif event.type == "caught" then
			showToast(
				(if event.swallowed then "LANDED (bait inside!) " else "CAUGHT! ")
					.. describe(event),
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

local function applyLobby(list)
	lobby = list
	local me = player.UserId
	local session, role, partner = 0, nil, ""
	for _, entry in list do
		if entry.bait == me then
			session, role, partner = entry.id, "bait", entry.rodName
		elseif entry.rod == me then
			session, role, partner = entry.id, "rod", entry.baitName
		end
	end
	if session ~= mySession then
		mySession = session
		resetView()
		helpUntil = sessionSeconds + 12
	end
	if role ~= myRole then
		myRole = role
		predicted = nil
		reelHeld, reelKeyHeld = false, false
		helpUntil = sessionSeconds + 12
	end
	if partner ~= partnerName then
		if partner ~= "" then
			showToast(partner .. " is fishing with you!", 2)
		elseif partnerName ~= "" then
			showToast(partnerName .. " left - the robot is back", 2)
		end
		partnerName = partner
	end
end

eventRemote.OnClientEvent:Connect(function(kind, payload)
	if kind == "lobby" then
		applyLobby(payload)
	elseif kind == "events" then
		handleEvents(payload)
	elseif kind == "net" then
		netStats = payload
	end
end)

task.spawn(function()
	local first = true -- the first ping includes the join hitch; skip it
	while true do
		local started = os.clock()
		local ok = pcall(function()
			pingRemote:InvokeServer()
		end)
		if ok and first then
			first = false
		elseif ok then
			local measured = os.clock() - started
			rtt = rtt * 0.5 + measured * 0.5
			inputRemote:FireServer("rtt", rtt)
		end
		task.wait(2)
	end
end)

--------------------------------------------------------------------------------
-- HUD update
--------------------------------------------------------------------------------

local function updateHud()
	local partner = if partnerName ~= "" then partnerName else "robot"
	roleButton.Text = if myRole == "bait"
		then "YOU: BAIT  (swap)\nrod: " .. partner
		else "YOU: ROD  (swap)\nbait: " .. partner
	leaveButton.Visible = partnerName ~= ""
	leaveButton.Text = "LEAVE " .. partnerName .. " (fish alone)"
	lagButton.Text = string.format("FAKE LAG +%d ms (tap)", Net.LAG_STEPS[lagIndex])

	-- JOIN buttons: other players fishing with a robot.
	local slot = 0
	for _, entry in lobby do
		if entry.id ~= mySession and slot < #joinButtons then
			local host, free = nil, nil
			if entry.bait ~= 0 and entry.rod == 0 then
				host, free = entry.baitName, "rod"
			elseif entry.rod ~= 0 and entry.bait == 0 then
				host, free = entry.rodName, "bait"
			end
			if host then
				slot += 1
				local button = joinButtons[slot]
				button.Visible = true
				button.Text = string.format("JOIN %s (be the %s)", host, free)
				button:SetAttribute("SessionId", entry.id)
			end
		end
	end
	for index = slot + 1, #joinButtons do
		joinButtons[index].Visible = false
	end

	if netStats then
		netLabel.Text = string.format(
			"ping %d ms   grabs %d (late-saved %d, empty %d)\nas a duo: caught %d lost %d  %d:%02d",
			math.floor(rtt * 1000),
			netStats.grabs,
			netStats.rewound,
			netStats.misses,
			netStats.caughtDuo,
			netStats.lostDuo,
			math.floor(netStats.duoSeconds / 60),
			math.floor(netStats.duoSeconds % 60)
		)
	else
		netLabel.Text = string.format("ping %d ms", math.floor(rtt * 1000))
	end

	if not latest then
		statsLabel.Text = "connecting..."
		breathFrame.Visible, tensionFrame.Visible, lineFrame.Visible = false, false, false
		return
	end
	statsLabel.Text = string.format(
		"caught %d   lost %d\nbiggest %s   played %d:%02d",
		latest.caught,
		latest.escaped,
		if latest.biggestKg > 0 then string.format("%.1f kg", latest.biggestKg) else "-",
		math.floor(sessionSeconds / 60),
		math.floor(sessionSeconds % 60)
	)

	local hooked = latest.phase == "hooked"
	breathFrame.Visible = latest.phase == "free"
	breathFill.Size = UDim2.fromScale(latest.breath, 1)
	tensionFrame.Visible = hooked
	lineFrame.Visible = hooked
	if hooked then
		tensionFill.Size = UDim2.fromScale(latest.tension, 1)
		tensionFill.BackgroundColor3 = if latest.tension > 0.85 then grey(255) else grey(170)
		tensionLabel.Text = if latest.tension > 0.85 then "TENSION - LET GO!" else "TENSION"
		lineFill.Size = UDim2.fromScale(math.clamp(latest.line / WORLD.lineMax, 0, 1), 1)
		lineLabel.Text = string.format("LINE OUT %d m", math.floor(latest.line))
	end

	swallowLabel.Visible = hooked and latest.swallowed
	if swallowLabel.Visible then
		swallowLabel.Text = string.format(
			"%s  %d/%d   %.1fs",
			if myRole == "bait" then "SWALLOWED! TAP TICKLE" else "YOUR BUDDY WAS SWALLOWED",
			math.min(latest.tickles, latest.need),
			latest.need,
			latest.swallowTimer
		)
	end

	local canGrab = myRole == "bait" and latest.phase == "free" and grabTarget() ~= 0
	if myRole == "bait" then
		if hooked and latest.swallowed then
			actionButton.Text = "TICKLE!"
		elseif hooked then
			actionButton.Text = "HOLD ON\n(stick against it)"
		else
			actionButton.Text = if canGrab then "GRAB!" else "GRAB"
		end
		actionButton.BackgroundTransparency = if canGrab then 0 else 0.3
		help.Text =
			"You are the BAIT. Swim with your left thumb (or WASD). In front of a fish, when it opens its mouth, tap GRAB."
	else
		local reeling = reelHeld or reelKeyHeld
		actionButton.Text = if reeling then "REELING" else "REEL\n(hold)"
		actionButton.BackgroundTransparency = if reeling then 0 else 0.3
		help.Text =
			"You are the ROD. When a fish bites, hold REEL (or Space) and let go before the tension hits the black zone."
	end
	help.Visible = sessionSeconds < helpUntil

	if toast.Visible and os.clock() > toastUntil then
		toast.Visible = false
	end
end

local function drawBait(bait, swallowed: boolean, rodReeling: boolean)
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

	-- The fisher leans back while reeling; my own button counts at once.
	local reeling = if myRole == "rod" then (reelHeld or reelKeyHeld) else rodReeling
	local lean = if reeling then math.rad(-12) else 0
	fisher.CFrame = CFrame.new(-4, 4.8, 0) * CFrame.Angles(0, 0, lean)
	fisherHead.CFrame = fisher.CFrame * CFrame.new(0, 3, 0)
end

local cameraFocus = Vector3.new(0, -20, 0)

local function updateCamera(dt: number, bait)
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	camera.FieldOfView = 50
	local want = Vector3.new(math.clamp(bait.x, -40, 40), math.clamp(bait.y, -46, -8), 0)
	cameraFocus = cameraFocus:Lerp(want, math.min(1, dt * 3))
	camera.CFrame = CFrame.lookAt(cameraFocus + Vector3.new(0, 4, 82), cameraFocus)
end

--------------------------------------------------------------------------------
-- Frame loop
--------------------------------------------------------------------------------

camera.CameraType = Enum.CameraType.Scriptable

local SEND_EVERY = 1 / Net.SEND_HZ
local sendClock = 0

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 20)
	clock += dt
	sessionSeconds += dt

	-- Input to the server.
	local move = stickMove()
	sendClock += dt
	if sendClock >= SEND_EVERY then
		sendClock = math.min(sendClock - SEND_EVERY, SEND_EVERY)
		if myRole == "bait" then
			moveSeq += 1
			inputRemote:FireServer("move", move.X, move.Y, moveSeq)
			if predicted then
				predHistory[moveSeq] = { x = predicted.x, y = predicted.y }
			end
		end
	end
	local reeling = myRole == "rod" and (reelHeld or reelKeyHeld)
	if reeling ~= reelSent then
		reelSent = reeling
		inputRemote:FireServer("reel", reeling)
	end

	-- Predict my own swimming.
	if predicted and latest and latest.phase == "free" and myRole == "bait" then
		Fishing.moveBait(predicted, move.X, move.Y, dt)
	end

	if latest then
		local target = latest.t + (os.clock() - latest.received) - Net.INTERP
		if not renderT or math.abs(renderT - target) > 0.5 then
			renderT = target
		else
			renderT += dt + (target - renderT) * math.min(1, dt * 2)
		end
		local view = viewAt(renderT :: number)
		local bait = predicted or view.bait
		drawnFish, drawnBait = view.fish, bait
		drawFish(view.fish)
		drawBait(bait, latest.phase == "hooked" and latest.swallowed, latest.rodReeling)
		updateCamera(dt, bait)
	end
	updateHud()
end)
