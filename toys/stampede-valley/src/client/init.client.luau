-- Toy test of Stampede Valley: only the 30-second action, in grey shapes.
-- A block runs down a 3-lane road. Everything it picks up piles on its back.
-- Fences end the run, low branches knock the top of the pile off, and a barn
-- gate banks the pile. No shop, no farm, no saving.
--
-- Controls: swipe or A/D to change lane, swipe up or W/Space to jump, swipe
-- down or S to slide. There are also four buttons at the bottom of the screen.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(script.Config)
local Run = require(script.Run)

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local GREY = {
	road = Color3.fromRGB(120, 120, 120),
	stripe = Color3.fromRGB(165, 165, 165),
	runner = Color3.fromRGB(60, 60, 60),
	pieceA = Color3.fromRGB(205, 205, 205),
	pieceB = Color3.fromRGB(150, 150, 150),
	pickup = Color3.fromRGB(235, 235, 235),
	fence = Color3.fromRGB(40, 40, 40),
	branch = Color3.fromRGB(85, 85, 85),
	gate = Color3.fromRGB(250, 250, 250),
	post = Color3.fromRGB(95, 95, 95),
}

local RUNNER_SIZE = Vector3.new(4, 4, 6)
local SLIDE_HEIGHT = 2
local PIECE_HEIGHT = 0.9
local FENCE_HEIGHT = 3.4
local LANE_HIT = 3 -- how close in X the runner must be to touch a lane's object

local world = Instance.new("Folder")
world.Name = "ToyWorld"
world.Parent = Workspace

local function makePart(size: Vector3, color: Color3, parent: Instance?): Part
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
	part.Parent = parent or world
	return part
end

-- The road runs toward -Z, so that "right" on the screen is +X.
local function at(x: number, y: number, progress: number): CFrame
	return CFrame.new(x, y, -progress)
end

local road = makePart(Vector3.new(34, 1, 900), GREY.road)
local stripes = {
	makePart(Vector3.new(0.5, 0.1, 900), GREY.stripe),
	makePart(Vector3.new(0.5, 0.1, 900), GREY.stripe),
}
local runnerPart = makePart(RUNNER_SIZE, GREY.runner)

local piecePool: { Part } = {}
for index = 1, Config.maxVisiblePieces do
	local piece = makePart(
		Vector3.new(3.4, PIECE_HEIGHT, 3.4),
		if index % 2 == 0 then GREY.pieceA else GREY.pieceB
	)
	piece.Transparency = 1
	piecePool[index] = piece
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
	label.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	label.BackgroundTransparency = 0.35
	label.BorderSizePixel = 0
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.Font = Enum.Font.GothamBold
	label.TextSize = textSize
	label.Position = position
	label.Size = size
	label.Text = ""
	label.Parent = gui
	return label
end

local stackLabel = makeLabel(UDim2.fromOffset(12, 48), UDim2.fromOffset(230, 44), 20)
local bankLabel = makeLabel(UDim2.new(1, -242, 0, 48), UDim2.fromOffset(230, 44), 20)
local infoLabel = makeLabel(UDim2.new(0.5, -150, 0, 48), UDim2.fromOffset(300, 30), 15)
local banner = makeLabel(UDim2.new(0.5, -190, 0, 100), UDim2.fromOffset(380, 50), 22)
banner.Visible = false
local toast = makeLabel(UDim2.new(0.5, -150, 0.3, 0), UDim2.fromOffset(300, 40), 20)
toast.Visible = false

local panel = Instance.new("Frame")
panel.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
panel.BackgroundTransparency = 0.15
panel.BorderSizePixel = 0
panel.Position = UDim2.new(0.5, -170, 0.5, -130)
panel.Size = UDim2.fromOffset(340, 260)
panel.Visible = false
panel.Parent = gui

local panelText = Instance.new("TextLabel")
panelText.BackgroundTransparency = 1
panelText.TextColor3 = Color3.fromRGB(255, 255, 255)
panelText.Font = Enum.Font.GothamBold
panelText.TextSize = 20
panelText.TextWrapped = true
panelText.Position = UDim2.fromOffset(16, 12)
panelText.Size = UDim2.new(1, -32, 0, 160)
panelText.Parent = panel

local againButton = Instance.new("TextButton")
againButton.BackgroundColor3 = Color3.fromRGB(235, 235, 235)
againButton.BorderSizePixel = 0
againButton.TextColor3 = Color3.fromRGB(20, 20, 20)
againButton.Font = Enum.Font.GothamBold
againButton.TextSize = 24
againButton.Text = "RUN AGAIN"
againButton.Position = UDim2.new(0.5, -120, 1, -76)
againButton.Size = UDim2.fromOffset(240, 60)
againButton.Parent = panel

local function makeButton(text: string, position: UDim2): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	button.BackgroundTransparency = 0.45
	button.BorderSizePixel = 0
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 26
	button.Text = text
	button.Position = position
	button.Size = UDim2.fromOffset(84, 70)
	button.Parent = gui
	return button
end

local leftButton = makeButton("<", UDim2.new(0, 12, 1, -86))
local rightButton = makeButton(">", UDim2.new(0, 104, 1, -86))
local slideButton = makeButton("v", UDim2.new(1, -188, 1, -86))
local jumpButton = makeButton("^", UDim2.new(1, -96, 1, -86))

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

type RoadObject = {
	kind: string, -- "pickup" | "fence" | "branch" | "gate" | "post"
	lane: number,
	progress: number,
	parts: { Part },
	done: boolean,
}

local run = Run.new(Config)
local objects: { RoadObject } = {}
local random = Random.new()

local lane = 2
local runnerX = 0
local lateralVelocity = 0
local height = 0 -- feet above the road
local verticalVelocity = 0
local slideUntil = 0
local nextRowProgress = 0
local rowsSpawned = 0
local lastGateTime = 0
local gateAhead: RoadObject? = nil
local toastUntil = 0
local sessionSeconds = 0
local runs = 0

local LANE_NAMES = { "LEFT", "MIDDLE", "RIGHT" }

local function showToast(text: string)
	toast.Text = text
	toast.Visible = true
	toastUntil = os.clock() + 1.1
end

local function addObject(kind: string, objectLane: number, progress: number, parts: { Part })
	local object: RoadObject =
		{ kind = kind, lane = objectLane, progress = progress, parts = parts, done = false }
	table.insert(objects, object)
	return object
end

local function spawnPickup(objectLane: number, progress: number)
	local part = makePart(Vector3.new(2.4, 2.4, 2.4), GREY.pickup)
	part.Shape = Enum.PartType.Ball
	part.CFrame = at(Config.laneX[objectLane], 2.2, progress)
	addObject("pickup", objectLane, progress, { part })
end

local function spawnFence(objectLane: number, progress: number)
	local part = makePart(Vector3.new(7, FENCE_HEIGHT, 1), GREY.fence)
	part.CFrame = at(Config.laneX[objectLane], FENCE_HEIGHT / 2, progress)
	addObject("fence", objectLane, progress, { part })
end

local function spawnBranch(objectLane: number, progress: number)
	local bar = makePart(Vector3.new(7.6, 1.2, 1.2), GREY.branch)
	bar.CFrame = at(Config.laneX[objectLane], 3.6, progress)
	local trunk = makePart(Vector3.new(0.8, 9, 0.8), GREY.branch)
	trunk.CFrame = at(Config.laneX[objectLane] + 3.9, 4.5, progress)
	addObject("branch", objectLane, progress, { bar, trunk })
end

local function spawnGate(objectLane: number, progress: number): RoadObject
	local x = Config.laneX[objectLane]
	local left = makePart(Vector3.new(1, 14, 1.5), GREY.gate)
	left.CFrame = at(x - 3.6, 7, progress)
	local right = makePart(Vector3.new(1, 14, 1.5), GREY.gate)
	right.CFrame = at(x + 3.6, 7, progress)
	local top = makePart(Vector3.new(8.2, 1.5, 1.5), GREY.gate)
	top.CFrame = at(x, 14.5, progress)
	local floor = makePart(Vector3.new(7, 0.2, 10), GREY.gate)
	floor.CFrame = at(x, 0.1, progress)
	return addObject("gate", objectLane, progress, { left, right, top, floor })
end

local function spawnPosts(progress: number)
	local left = makePart(Vector3.new(1, 5, 1), GREY.post)
	left.CFrame = at(-18.5, 2.5, progress)
	local right = makePart(Vector3.new(1, 5, 1), GREY.post)
	right.CFrame = at(18.5, 2.5, progress)
	addObject("post", 0, progress, { left, right })
end

local function otherLanes(excluded: number): { number }
	local result = {}
	for index = 1, 3 do
		if index ~= excluded then
			table.insert(result, index)
		end
	end
	return result
end

local function spawnRow(progress: number)
	rowsSpawned += 1
	spawnPosts(progress)

	-- The first rows only hand out pieces, so the pile starts growing at once.
	if rowsSpawned <= 4 then
		spawnPickup(random:NextInteger(1, 3), progress)
		return
	end

	if run.time - lastGateTime >= Config.gateEverySeconds and gateAhead == nil then
		lastGateTime = run.time
		gateAhead = spawnGate(random:NextInteger(1, 3), progress)
		return
	end

	local roll = random:NextNumber()
	local chosen = random:NextInteger(1, 3)
	local others = otherLanes(chosen)
	if roll < 0.4 then
		spawnPickup(chosen, progress)
		spawnPickup(chosen, progress + 8)
	elseif roll < 0.62 then
		-- One fence: change lane or jump it. A piece waits in another lane.
		spawnFence(chosen, progress)
		spawnPickup(others[random:NextInteger(1, 2)], progress)
	elseif roll < 0.74 then
		-- Two fences: one lane stays open, and jumping is still possible.
		spawnFence(others[1], progress)
		spawnFence(others[2], progress)
		spawnPickup(chosen, progress + 6)
	elseif roll < 0.9 then
		-- A low branch with a piece under it: slide to take it, or lose the top of the pile.
		spawnBranch(chosen, progress)
		spawnPickup(chosen, progress)
		if random:NextNumber() < 0.5 then
			spawnBranch(others[1], progress)
		end
	else
		-- A fence with a piece behind it: jump for it.
		spawnFence(chosen, progress)
		spawnPickup(chosen, progress + 10)
	end
end

local function destroyObject(object: RoadObject)
	for _, part in object.parts do
		part:Destroy()
	end
end

local function clearObjects()
	for _, object in objects do
		destroyObject(object)
	end
	table.clear(objects)
end

local function startRun()
	clearObjects()
	run:reset()
	runs += 1
	lane = 2
	runnerX = 0
	lateralVelocity = 0
	height = 0
	verticalVelocity = 0
	slideUntil = 0
	nextRowProgress = 70
	rowsSpawned = 0
	lastGateTime = 0
	gateAhead = nil
	banner.Visible = false
	panel.Visible = false
end

local function endRun(lostPieces: number)
	banner.Visible = false
	panelText.Text = string.format(
		"CRASHED\n\nLost: %d pieces\nBanked this run: %d\nDistance: %d m\nBiggest pile ever: %d\nTotal banked: %d",
		lostPieces,
		run.runBanked,
		math.floor(run.distance / 4),
		run.bestStack,
		run.banked
	)
	panel.Visible = true
end

--------------------------------------------------------------------------------
-- Input
--------------------------------------------------------------------------------

local function isSliding(): boolean
	return run.time < slideUntil
end

local function moveLane(direction: number)
	if not run.alive then
		return
	end
	local target = math.clamp(lane + direction, 1, 3)
	if target == lane then
		return
	end
	lane = target
	local lost = run:laneChanged()
	if lost > 0 then
		showToast(string.format("ZIGZAG  -%d", lost))
	end
end

local function jump()
	if run.alive and height <= 0 and not isSliding() then
		verticalVelocity = Config.jumpVelocity
	end
end

local function slide()
	if not run.alive then
		return
	end
	-- Sliding in the air pulls the runner down fast instead.
	if height > 0 then
		verticalVelocity = math.min(verticalVelocity, -Config.jumpVelocity)
	end
	slideUntil = run.time + Config.slideTime
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.A or key == Enum.KeyCode.Left then
		moveLane(-1)
	elseif key == Enum.KeyCode.D or key == Enum.KeyCode.Right then
		moveLane(1)
	elseif key == Enum.KeyCode.W or key == Enum.KeyCode.Up or key == Enum.KeyCode.Space then
		jump()
	elseif key == Enum.KeyCode.S or key == Enum.KeyCode.Down then
		slide()
	elseif key == Enum.KeyCode.Return and not run.alive then
		startRun()
	end
end)

UserInputService.TouchSwipe:Connect(function(direction, _touches, processed)
	if processed then
		return
	end
	if direction == Enum.SwipeDirection.Left then
		moveLane(-1)
	elseif direction == Enum.SwipeDirection.Right then
		moveLane(1)
	elseif direction == Enum.SwipeDirection.Up then
		jump()
	elseif direction == Enum.SwipeDirection.Down then
		slide()
	end
end)

leftButton.Activated:Connect(function()
	moveLane(-1)
end)
rightButton.Activated:Connect(function()
	moveLane(1)
end)
jumpButton.Activated:Connect(jump)
slideButton.Activated:Connect(slide)
againButton.Activated:Connect(startRun)

--------------------------------------------------------------------------------
-- Frame loop
--------------------------------------------------------------------------------

local function touchObject(object: RoadObject)
	object.done = true
	if object.kind == "post" then
		return
	end
	if math.abs(runnerX - Config.laneX[object.lane]) > LANE_HIT then
		if object == gateAhead then
			gateAhead = nil
			banner.Visible = false
			showToast("SKIPPED THE BARN")
		end
		return
	end

	if object.kind == "pickup" then
		-- Out of reach while high in a jump.
		if height < 4.5 then
			run:pickUp(1)
			destroyObject(object)
			table.clear(object.parts)
		end
	elseif object.kind == "fence" then
		if height < FENCE_HEIGHT - 0.4 then
			endRun(run:crash())
		end
	elseif object.kind == "branch" then
		if not isSliding() then
			local lost = run:knockTop()
			showToast(if lost > 0 then string.format("BRANCH  -%d", lost) else "BRANCH")
		end
	elseif object.kind == "gate" then
		local value = run:bank()
		gateAhead = nil
		banner.Visible = false
		showToast(string.format("BANKED  +%d", value))
	end
end

local function updateStackVisual(now: number, baseY: number)
	local visible = math.min(run.stack, Config.maxVisiblePieces)
	for index = 1, Config.maxVisiblePieces do
		local piece = piecePool[index]
		if index <= visible then
			-- Taller piles sway more, and lean away from a lane change.
			local share = index / math.max(visible, 1)
			local sway = math.sin(now * 3.2 + index * 0.22) * math.min(2.4, 0.035 * visible) * share
			local lean = -lateralVelocity * 0.012 * index
			piece.Transparency = 0
			piece.CFrame = at(
				runnerX + sway + lean,
				baseY + (index - 0.5) * PIECE_HEIGHT,
				run.distance - index * 0.04
			)
		elseif piece.Transparency ~= 1 then
			piece.Transparency = 1
		end
	end
end

local function updateHud()
	stackLabel.Text = string.format("PILE %d   worth %d", run.stack, run:stackValue())
	bankLabel.Text = string.format("BANKED %d", run.banked)
	infoLabel.Text = string.format(
		"%d m   run %d   played %d:%02d",
		math.floor(run.distance / 4),
		runs,
		math.floor(sessionSeconds / 60),
		math.floor(sessionSeconds % 60)
	)
	if gateAhead then
		banner.Text = string.format("BARN: %s LANE  (bank the pile)", LANE_NAMES[gateAhead.lane])
		banner.Visible = true
	end
	if toast.Visible and os.clock() > toastUntil then
		toast.Visible = false
	end
end

camera.CameraType = Enum.CameraType.Scriptable
startRun()

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 20)
	sessionSeconds += dt
	-- The default camera scripts may take the camera back when they load.
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	local now = os.clock()

	if run.alive then
		run:advance(dt)

		-- Sideways: ease toward the lane.
		local targetX = Config.laneX[lane]
		local previousX = runnerX
		runnerX += (targetX - runnerX) * math.min(1, dt / Config.laneChangeTime)
		lateralVelocity = (runnerX - previousX) / dt

		-- Up and down.
		if height > 0 or verticalVelocity > 0 then
			verticalVelocity -= Config.gravity * dt
			height += verticalVelocity * dt
			if height <= 0 then
				height = 0
				verticalVelocity = 0
			end
		end

		while nextRowProgress < run.distance + Config.spawnAhead do
			spawnRow(nextRowProgress)
			nextRowProgress += Config.rowGap
		end

		-- Touch what the front of the runner has reached; drop what is behind.
		local front = run.distance + RUNNER_SIZE.Z / 2
		for index = #objects, 1, -1 do
			local object = objects[index]
			if not object.done and object.progress <= front then
				touchObject(object)
				if not run.alive then
					break
				end
			end
			if object.progress < run.distance - Config.despawnBehind then
				destroyObject(object)
				table.remove(objects, index)
			end
		end
	else
		lateralVelocity = 0
	end

	local bodyHeight = if run.alive and isSliding() then SLIDE_HEIGHT else RUNNER_SIZE.Y
	runnerPart.Size = Vector3.new(RUNNER_SIZE.X, bodyHeight, RUNNER_SIZE.Z)
	runnerPart.CFrame = at(runnerX, height + bodyHeight / 2, run.distance)
	updateStackVisual(now, height + bodyHeight)

	road.CFrame = at(0, -0.5, run.distance + 300)
	stripes[1].CFrame = at(-4, 0.05, run.distance + 300)
	stripes[2].CFrame = at(4, 0.05, run.distance + 300)

	local pileHeight = math.min(run.stack, Config.maxVisiblePieces) * PIECE_HEIGHT
	local eye =
		Vector3.new(runnerX * 0.5, 13 + pileHeight * 0.45, -(run.distance - 26 - pileHeight * 0.35))
	local target = Vector3.new(runnerX * 0.7, 4 + pileHeight * 0.4, -(run.distance + 16))
	camera.CFrame = CFrame.lookAt(eye, target)

	updateHud()
end)
