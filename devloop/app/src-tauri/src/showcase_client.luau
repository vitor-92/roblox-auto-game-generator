-- PilotBlox showcase runtime, client side. PilotBlox puts this LocalScript in
-- the local player's PlayerScripts during a Roblox Studio play test it records
-- (never in a published game), with the game's own showcase driver in place
-- of the marker below. Running as a LocalScript, the driver shares the game's
-- client modules and can direct the camera after the game's own camera code.
--
-- The driver is a chunk that receives this table as `...` and returns itself:
--
--   local PilotBlox = ...
--   local driver = { version = 2, scenes = { { id = "giant", title = "...",
--     hook = "...", weight = 3, seconds = 18 } } }
--   function driver.ready(): boolean   -- in the game and able to start a take
--   function driver.begin(id) end      -- a take of this scene starts
--   function driver.step(): string?    -- an action, "done" or nil
--   function driver.finish(id) end     -- the take ended (reset what it changed)
--   return driver
--
-- Before each take PilotBlox calls `step()` and performs its actions until
-- `ready()` is true (spawning, walking to the action), off camera.
--
-- Camera and movement helpers (use them instead of raw keys and the game's
-- own camera whenever the scene allows):
--
--   PilotBlox.focus(target, { distance = 14, height = 0.35, yaw = nil, seconds = 0.6 })
--     keeps the camera on target (a part, model, player, humanoid, Vector3,
--     a function returning one, or a list of them: all stay in frame), from
--     the side the camera is on, never through a wall; focus(nil) releases it.
--   PilotBlox.player({ distance = 12, height = 0.32 })
--     the camera a phone player has: behind the avatar, turning towards
--     where it walks after a human beat; player(nil) releases it.
--   PilotBlox.glance(target, seconds) -- that player camera looks at target
--   PilotBlox.subject(target)  -- what the take is about, when not focused
--   PilotBlox.walkTo(target, { within = 4 }) -- pathfinding walk, around walls
--   PilotBlox.walking(), PilotBlox.arrived(), PilotBlox.stopWalking()
--   PilotBlox.place(cframe)   -- the avatar there at once (off camera only)
--
-- During a take PilotBlox measures, 10 times a second, whether the subject
-- (focus target, else subject, else the avatar) is on screen, unhidden and
-- near the middle, and how long the avatar pushed against something without
-- moving. Takes whose subject leaves the screen or whose avatar gets stuck
-- fail the bar. It also keeps where the subject was on screen (5 times a
-- second) and where the game drew big text or buttons (once a second): the
-- edit zooms around the subject and puts its own text away from the game's.
--
-- Actions PilotBlox performs for `step()`: "key:E" presses E, "hold:W:600"
-- holds W for 600 ms ("hold:W+A:600" holds both), "tap:Space:8" presses Space 8 times (real input, as a
-- player's), "stage:<cue>" runs the cue in the server stage
-- (pilotblox/stage.server.luau), "done" ends the take.
-- A version 1 driver (step() only, no scenes) is recorded as one long take.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local PathfindingService = game:GetService("PathfindingService")

local bridge = script:WaitForChild("Bridge")
local camera = workspace.CurrentCamera

local PilotBlox = {}

-- Prints the marker the clips are cut around. hook: the text on the clip.
function PilotBlox.mark(label: string, hook: string?)
	local text = label:gsub("%s+", "_")
	if hook and hook ~= "" then
		text ..= " | " .. hook
	end
	print(string.format("AUTOGAMING_CLIP %d %s", DateTime.now().UnixTimestampMillis, text))
end

function PilotBlox.player(): Player
	return Players.LocalPlayer
end

-- Camera direction on top of the game's own camera, applied every frame after
-- the game has placed it: dolly moves it along its view (positive = closer),
-- fov sets the field of view, and an override gets the final word.
local function tween(): any
	return { from = 0, to = 0, started = 0, seconds = 0 }
end
local dolly = tween()
local fov = tween()
local fovActive = false
local override: ((CFrame, number) -> (CFrame?, number?))? = nil

local function value(t): number
	if t.seconds <= 0 then
		return t.to
	end
	local alpha = math.clamp((os.clock() - t.started) / t.seconds, 0, 1)
	alpha = alpha * alpha * (3 - 2 * alpha)
	return t.from + (t.to - t.from) * alpha
end

local function move(t, to: number, seconds: number?)
	t.from = value(t)
	t.to = to
	t.started = os.clock()
	t.seconds = seconds or 0
end

function PilotBlox.dolly(studs: number, seconds: number?)
	move(dolly, studs, seconds)
end

function PilotBlox.fov(degrees: number, seconds: number?)
	if not fovActive then
		fov.to = camera.FieldOfView
		fovActive = true
	end
	move(fov, degrees, seconds)
end

function PilotBlox.camera(fn: ((CFrame, number) -> (CFrame?, number?))?)
	override = fn
end

-- Where a target is now: parts, models, players, humanoids, attachments,
-- points, functions returning a point, or lists of them (their middle).
local function positionOf(target: any): Vector3?
	if typeof(target) == "Vector3" then
		return target
	elseif typeof(target) == "CFrame" then
		return target.Position
	elseif type(target) == "function" then
		local ok, result = pcall(target)
		return if ok then positionOf(result) else nil
	elseif typeof(target) == "Instance" then
		if not target.Parent then
			return nil
		elseif target:IsA("Player") then
			return positionOf(target.Character)
		elseif target:IsA("Humanoid") then
			return positionOf(target.Parent)
		elseif target:IsA("Model") then
			local root = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
			if root and root:IsA("BasePart") then
				return root.Position
			end
			return if target:FindFirstChildWhichIsA("BasePart", true)
				then target:GetBoundingBox().Position
				else nil
		elseif target:IsA("BasePart") then
			return target.Position
		elseif target:IsA("Attachment") then
			return target.WorldPosition
		end
	elseif type(target) == "table" then
		local sum, count = Vector3.zero, 0
		for _, item in target do
			local point = positionOf(item)
			if point then
				sum += point
				count += 1
			end
		end
		return if count > 0 then sum / count else nil
	end
	return nil
end

-- How far the points of a list target are from their middle (0 for one target).
local function spreadOf(target: any, middle: Vector3): number
	if type(target) ~= "table" then
		return 0
	end
	local spread = 0
	for _, item in target do
		local point = positionOf(item)
		if point then
			spread = math.max(spread, (point - middle).Magnitude)
		end
	end
	return spread
end

-- The models a target is made of: kept out of the camera's wall check and the
-- visibility check (the subject never hides itself).
local function modelsOf(target: any, into: { Instance }): { Instance }
	if typeof(target) == "Instance" then
		local model: Instance? = target
		if target:IsA("Player") then
			model = target.Character
		elseif not target:IsA("Model") then
			model = target:FindFirstAncestorOfClass("Model") or target
		end
		if model then
			table.insert(into, model)
		end
	elseif type(target) == "table" then
		for _, item in target do
			modelsOf(item, into)
		end
	end
	return into
end

local function avatar(): Model?
	return Players.LocalPlayer.Character
end

-- Parts a camera looks through: invisible walls, triggers, glass.
local function seeThrough(part: BasePart): boolean
	return part.Transparency > 0.7 or (not part.CanCollide and part.Transparency > 0.3)
end

-- The first solid part between two points, ignoring the given models, every
-- avatar and what the camera can see through.
local function blocker(from: Vector3, to: Vector3, ignore: { Instance }): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excluded = table.clone(ignore)
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(excluded, player.Character)
		end
	end
	for _ = 1, 6 do
		params.FilterDescendantsInstances = excluded
		local hit = workspace:Raycast(from, to - from, params)
		if
			not hit
			or not hit.Instance:IsA("BasePart")
			or not seeThrough(hit.Instance :: BasePart)
		then
			return hit
		end
		table.insert(excluded, hit.Instance)
	end
	return nil
end

local focus = {
	target = nil :: any,
	distance = tween(),
	height = 0.35,
	yaw = nil :: number?,
	position = nil :: Vector3?,
	look = nil :: Vector3?,
	previousType = nil :: Enum.CameraType?,
}
local subjectTarget: any = nil

-- Keeps the camera on target until focus(nil): see the header.
function PilotBlox.focus(
	target: any,
	options: { distance: number?, height: number?, yaw: number?, seconds: number? }?
)
	local settings = options or {}
	if target == nil then
		if focus.target ~= nil and focus.previousType then
			camera.CameraType = focus.previousType
		end
		focus.target = nil
		focus.position = nil
		focus.look = nil
		return
	end
	local fresh = focus.target == nil
	if fresh then
		focus.previousType = camera.CameraType
		focus.position = camera.CFrame.Position
		focus.look = camera.CFrame.Position + camera.CFrame.LookVector * 10
	end
	focus.target = target
	focus.height = math.clamp(settings.height or 0.35, -0.2, 1.4)
	focus.yaw = settings.yaw
	move(focus.distance, settings.distance or 14, if fresh then 0 else settings.seconds or 0.6)
	camera.CameraType = Enum.CameraType.Scriptable
end

-- What the take is about, for the measurements, when the camera is not focused on it.
function PilotBlox.subject(target: any)
	subjectTarget = target
end

local function focusFrame(dt: number): CFrame?
	local middle = positionOf(focus.target)
	if not middle then
		return nil
	end
	local distance = math.max(value(focus.distance), spreadOf(focus.target, middle) * 2.2 + 6)
	local current = camera.CFrame
	local yaw = focus.yaw
	if not yaw then
		-- Keep the side the camera is on: no swing around the subject.
		local flat = Vector3.new(current.Position.X - middle.X, 0, current.Position.Z - middle.Z)
		yaw = if flat.Magnitude > 0.1 then math.atan2(flat.X, flat.Z) else 0
	end
	local direction =
		Vector3.new(math.sin(yaw :: number), focus.height, math.cos(yaw :: number)).Unit
	local look = middle + Vector3.new(0, 1.5, 0)
	local wanted = look + direction * distance
	-- From 3 studs out: a subject given as a point must not block its own camera.
	local hit =
		blocker(look + direction * math.min(3, distance * 0.5), wanted, modelsOf(focus.target, {}))
	if hit then
		wanted = hit.Position + (look - hit.Position).Unit * 1.2
	end
	local alpha = 1 - math.exp(-dt * 7)
	local position = if focus.position
		then (focus.position :: Vector3):Lerp(wanted, alpha)
		else wanted
	local aim = if focus.look
		then (focus.look :: Vector3):Lerp(look, math.min(1, alpha * 1.6))
		else look
	focus.position, focus.look = position, aim
	return CFrame.lookAt(position, aim)
end

-- The camera a phone player has: behind the avatar, turning towards where it
-- walks a moment after it turns (a thumb on the screen is not instant), with
-- the small drift of a hand, glancing at what matters, never through a wall.
local player = {
	active = false,
	distance = 12,
	height = 0.32,
	yaw = 0,
	aim = 0, -- the heading the camera is turning towards
	heading = nil :: Vector3?,
	since = 0, -- when the heading last changed a lot
	glance = nil :: any,
	glanceUntil = 0,
	glancePoint = nil :: Vector3?,
	weight = 0, -- how far the look has turned towards a glanced target
	position = nil :: Vector3?,
	look = nil :: Vector3?,
	previousType = nil :: Enum.CameraType?,
	clock = 0,
}

local function angleTo(from: number, to: number): number
	return (to - from + math.pi) % (2 * math.pi) - math.pi
end

function PilotBlox.player(options: { distance: number?, height: number? }?)
	if options == nil then
		if player.active and player.previousType then
			camera.CameraType = player.previousType
		end
		player.active = false
		player.glance = nil
		return
	end
	if not player.active then
		player.previousType = camera.CameraType
		local look = camera.CFrame.LookVector
		player.yaw = math.atan2(-look.X, -look.Z)
		player.aim = player.yaw
		player.position, player.heading, player.glancePoint, player.weight = nil, nil, nil, 0
	end
	player.active = true
	player.distance = options.distance or 12
	player.height = math.clamp(options.height or 0.32, 0, 1)
	camera.CameraType = Enum.CameraType.Scriptable
end

-- The player looks at `target` for a moment, keeping the avatar in frame.
function PilotBlox.glance(target: any, seconds: number?)
	player.glance = target
	player.glanceUntil = os.clock() + (seconds or 1.5)
end

local function playerFrame(dt: number): CFrame?
	local character = avatar()
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	player.clock += dt
	local at = root.Position
	local velocity = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	-- Where the avatar goes; a new heading is followed only after it holds for a beat.
	if velocity.Magnitude > 3 then
		local heading = velocity.Unit
		if not player.heading or (player.heading :: Vector3):Dot(heading) < 0.94 then
			player.heading = heading
			player.since = os.clock()
		end
	end
	local glancing = player.glance ~= nil and os.clock() < player.glanceUntil
	local glancePoint = if glancing then positionOf(player.glance) else nil
	if glancePoint then
		-- From behind the avatar, looking past it at the target.
		local away = (at - glancePoint) * Vector3.new(1, 0, 1)
		if away.Magnitude > 0.5 then
			player.aim = math.atan2(away.X, away.Z)
		end
	elseif player.heading and os.clock() - player.since > 0.28 then
		local heading = player.heading :: Vector3
		player.aim = math.atan2(-heading.X, -heading.Z)
	end
	-- Ease towards it like a thumb dragging: quick to start, slowing as it arrives.
	local turn = angleTo(player.yaw, player.aim)
	player.yaw += turn * (1 - math.exp(-dt * (if glancing then 3.2 else 2.4)))
	local drift = math.sin(player.clock * 0.7) * 0.035 + math.sin(player.clock * 1.9 + 1) * 0.015
	local yaw = player.yaw + drift
	local lift = player.height + math.sin(player.clock * 0.9 + 2) * 0.02
	local direction = Vector3.new(math.sin(yaw), lift, math.cos(yaw)).Unit
	-- The look eases towards a glanced target and back; otherwise the avatar stays dead centre,
	-- as Roblox's own camera keeps it.
	player.weight += ((if glancePoint then 0.35 else 0) - player.weight) * (1 - math.exp(-dt * 4))
	local look = at + Vector3.new(0, 1.8, 0)
	if glancePoint then
		player.glancePoint = glancePoint
	end
	if player.glancePoint and player.weight > 0.01 then
		look = look:Lerp(player.glancePoint :: Vector3, player.weight)
	end
	local wanted = look + direction * player.distance
	local hit = blocker(look, wanted, { character :: Instance })
	if hit then
		-- A wall behind: pull in front of it, as Roblox's own camera does.
		wanted = hit.Position + (look - hit.Position).Unit * 1
	end
	local alpha = 1 - math.exp(-dt * 10)
	local position = if player.position
		then (player.position :: Vector3):Lerp(wanted, alpha)
		else wanted
	player.position = position
	return CFrame.lookAt(position, look)
end

-- Back to the game's own camera, easing out of the dolly.
function PilotBlox.resetCamera(seconds: number?)
	move(dolly, 0, seconds)
	fovActive = false
	override = nil
	PilotBlox.focus(nil)
	PilotBlox.player(nil)
end

-- Walking by pathfinding (around walls, jumping where the path says).
local walk = { token = 0, active = false, arrived = false }

function PilotBlox.walkTo(target: any, options: { within: number? }?)
	walk.token += 1
	local token = walk.token
	local within = (options and options.within) or 4
	walk.active = true
	walk.arrived = false
	task.spawn(function()
		local character = avatar()
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local goal = positionOf(target)
		if not humanoid or not root or not goal then
			walk.active = false
			return
		end
		local path = PathfindingService:CreatePath({
			AgentRadius = 2,
			AgentHeight = 5,
			AgentCanJump = true,
			WaypointSpacing = 4,
		})
		local ok = pcall(function()
			path:ComputeAsync(root.Position, goal)
		end)
		local points = {}
		if ok and path.Status == Enum.PathStatus.Success then
			for _, waypoint in path:GetWaypoints() do
				table.insert(points, {
					position = waypoint.Position,
					jump = waypoint.Action == Enum.PathWaypointAction.Jump,
				})
			end
		else
			table.insert(points, { position = goal, jump = false })
		end
		local flat = Vector3.new(1, 0, 1)
		for _, point in points do
			if walk.token ~= token then
				return
			end
			if point.jump then
				humanoid.Jump = true
			end
			humanoid:MoveTo(point.position)
			local started, moved, last = os.clock(), os.clock(), root.Position
			while (flat * (root.Position - point.position)).Magnitude > 2.5 do
				task.wait(0.1)
				if walk.token ~= token or not root.Parent then
					return
				end
				if (root.Position - last).Magnitude > 0.4 then
					last, moved = root.Position, os.clock()
				elseif os.clock() - moved > 0.6 then
					humanoid.Jump = true
					moved = os.clock()
				end
				if os.clock() - started > 6 then
					break
				end
				humanoid:MoveTo(point.position)
			end
		end
		if walk.token == token then
			walk.arrived = (flat * (root.Position - goal)).Magnitude <= within
			walk.active = false
		end
	end)
end

function PilotBlox.walking(): boolean
	return walk.active
end

function PilotBlox.arrived(): boolean
	return walk.arrived
end

function PilotBlox.stopWalking()
	walk.token += 1
	walk.active = false
	local character = avatar()
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:Move(Vector3.zero)
	end
end

-- The avatar there at once, standing (only off camera: in ready() or before a take).
function PilotBlox.place(where: CFrame)
	local character = avatar()
	if character then
		character:PivotTo(where + Vector3.new(0, 3, 0))
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

-- Measurements of the take in progress (see the header).
local measure = {
	active = false,
	samples = 0,
	visible = 0,
	centered = 0,
	hidden = 0,
	longestHidden = 0,
	pushing = 0,
	stuck = 0,
	-- {unix ms, x, y} of the subject on screen, 0 to 1 from the top left.
	track = {} :: { { number } },
	-- {x, y, width, height} of the game's big text and buttons, 0 to 1.
	gameUi = {} :: { { number } },
	seenUi = {} :: { [string]: boolean },
}

local function resetMeasure()
	measure.samples, measure.visible, measure.centered = 0, 0, 0
	measure.hidden, measure.longestHidden, measure.pushing, measure.stuck = 0, 0, 0, 0
	measure.track, measure.gameUi, measure.seenUi = {}, {}, {}
end

local function shown(object: GuiObject): boolean
	local node: Instance? = object
	while node and not node:IsA("LayerCollector") do
		if node:IsA("GuiObject") and not (node :: GuiObject).Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and (node :: LayerCollector).Enabled
end

-- The game's own big text and buttons on screen now (where the clip's text must not go).
local function sampleGameUi()
	local me = Players.LocalPlayer
	local gui = me and me:FindFirstChildOfClass("PlayerGui")
	local size = camera.ViewportSize
	if not gui or size.X <= 0 or #measure.gameUi >= 60 then
		return
	end
	local inset = GuiService:GetGuiInset()
	for _, object in gui:GetDescendants() do
		if not object:IsA("GuiObject") or not object.Visible then
			continue
		end
		local big = false
		if object:IsA("TextLabel") or object:IsA("TextButton") then
			big = object.Text ~= ""
				and object.TextTransparency < 0.5
				and object.TextBounds.Y >= size.Y * 0.03
		end
		if object:IsA("GuiButton") then
			big = big or object.AbsoluteSize.X * object.AbsoluteSize.Y >= size.X * size.Y * 0.008
		end
		if not big or not shown(object) then
			continue
		end
		local screenGui = object:FindFirstAncestorWhichIsA("ScreenGui")
		local top = if screenGui and not screenGui.IgnoreGuiInset then inset.Y else 0
		local x, y = object.AbsolutePosition.X / size.X, (object.AbsolutePosition.Y + top) / size.Y
		local w, h = object.AbsoluteSize.X / size.X, object.AbsoluteSize.Y / size.Y
		x, y = math.max(0, x), math.max(0, y)
		w, h = math.min(1 - x, w), math.min(1 - y, h)
		if w <= 0.01 or h <= 0.01 or w * h > 0.6 then
			continue
		end
		local key = string.format("%d:%d:%d:%d", x * 20, y * 20, w * 20, h * 20)
		if not measure.seenUi[key] then
			measure.seenUi[key] = true
			table.insert(measure.gameUi, { x, y, w, h })
			if #measure.gameUi >= 60 then
				return
			end
		end
	end
end

local function sample()
	local target = if focus.target ~= nil then focus.target else subjectTarget or avatar()
	local point = positionOf(target)
	measure.samples += 1
	local seen, centered = false, false
	if point then
		local screen, onScreen = camera:WorldToViewportPoint(point)
		local size = camera.ViewportSize
		if onScreen and screen.Z > 0 and size.X > 0 then
			local x, y = screen.X / size.X, screen.Y / size.Y
			if measure.samples % 2 == 1 and #measure.track < 600 then
				table.insert(measure.track, { DateTime.now().UnixTimestampMillis, x, y })
			end
			local inside = x > 0.04 and x < 0.96 and y > 0.04 and y < 0.96
			-- A hit within 3 studs of the point is the subject itself (a point inside its model).
			local hit = blocker(camera.CFrame.Position, point, modelsOf(target, {}))
			seen = inside and (hit == nil or (hit.Position - point).Magnitude < 3)
			centered = seen and math.abs(x - 0.5) < 0.3 and math.abs(y - 0.5) < 0.3
		end
	end
	if seen then
		measure.visible += 1
		measure.hidden = 0
	else
		measure.hidden += 0.1
		measure.longestHidden = math.max(measure.longestHidden, measure.hidden)
	end
	if centered then
		measure.centered += 1
	end
	if measure.samples % 10 == 1 then
		pcall(sampleGameUi)
	end
	-- Stuck: the avatar is told to move (keys or walkTo) but stays in place.
	local character = avatar()
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid and root and humanoid.MoveDirection.Magnitude > 0.1 and not humanoid.Sit then
		local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		measure.pushing = if speed < 1.5 then measure.pushing + 0.1 else 0
		if measure.pushing >= 0.5 then
			measure.stuck += 0.1
		end
	else
		measure.pushing = 0
	end
end

task.spawn(function()
	while true do
		task.wait(0.1)
		if measure.active then
			pcall(sample)
		end
	end
end)

local function apply(dt: number)
	local cf = camera.CFrame
	if focus.target ~= nil then
		local framed = focusFrame(dt)
		if framed then
			cf = framed
		end
	elseif player.active then
		local framed = playerFrame(dt)
		if framed then
			cf = framed
		end
	end
	local d = value(dolly)
	if d ~= 0 then
		cf *= CFrame.new(0, 0, -d)
	end
	if fovActive then
		camera.FieldOfView = value(fov)
	end
	if override then
		local ok, newCf, newFov = pcall(override, cf, dt)
		if ok and typeof(newCf) == "CFrame" then
			cf = newCf
		end
		if ok and type(newFov) == "number" then
			camera.FieldOfView = newFov
		end
	end
	if cf ~= camera.CFrame then
		-- Only this frame's placement: the game's camera code places it again next frame.
		camera.CFrame = cf
	end
end

-- Deferred: it runs after the game's own RenderStepped handlers, before the frame is drawn.
RunService.RenderStepped:Connect(function(dt)
	task.defer(apply, dt)
end)

-- The driver loads after the bridge answers (below), so a driver that errors
-- or waits while it loads is reported instead of leaving the bridge silent.
local driver: any = nil
local loaded = false
local loadError: string? = nil

local function call(name: string, ...): any
	local fn = type(driver) == "table" and driver[name]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, result = pcall(fn, ...)
	if not ok then
		warn("[PilotBlox showcase] " .. name .. ": " .. tostring(result))
		return nil
	end
	return result
end

bridge.OnInvoke = function(command: string, arg: any): any
	if loadError then
		return "error: the showcase driver failed to load: " .. loadError
	end
	if not loaded then
		return if command == "ping"
			then "loading"
			else "error: the showcase driver is still loading"
	end
	if command == "ping" then
		return "ok"
	end
	if type(driver) ~= "table" or type(driver.step) ~= "function" then
		return "error: the showcase driver must return a table with step()"
	end
	if command == "meta" then
		local scenes = {}
		if type(driver.scenes) == "table" then
			for _, scene in driver.scenes do
				if type(scene) == "table" and type(scene.id) == "string" then
					table.insert(scenes, {
						id = scene.id,
						title = tostring(scene.title or scene.id),
						hook = tostring(scene.hook or ""),
						weight = tonumber(scene.weight) or 1,
						seconds = tonumber(scene.seconds) or 18,
						subject = tostring(scene.subject or ""),
						promise = tostring(scene.promise or ""),
					})
				end
			end
		end
		return HttpService:JSONEncode({ version = tonumber(driver.version) or 1, scenes = scenes })
	elseif command == "start" or command == "stop" then
		call(command)
		if command == "stop" then
			PilotBlox.resetCamera(0)
		end
		return "ok"
	elseif command == "ready" then
		if type(driver.ready) ~= "function" then
			return "yes"
		end
		return if call("ready") then "yes" else "no"
	elseif command == "begin" then
		resetMeasure()
		measure.active = true
		call("begin", arg)
		return "ok"
	elseif command == "finish" then
		measure.active = false
		call("finish", arg)
		PilotBlox.stopWalking()
		PilotBlox.subject(nil)
		PilotBlox.resetCamera(0.4)
		return "ok"
	elseif command == "metrics" then
		local n = math.max(1, measure.samples)
		return HttpService:JSONEncode({
			samples = measure.samples,
			visible = measure.visible / n,
			centered = measure.centered / n,
			longestHidden = measure.longestHidden,
			stuck = measure.stuck,
			track = measure.track,
			gameUi = measure.gameUi,
		})
	elseif command == "step" then
		local result = call("step")
		return if type(result) == "string" then result else ""
	end
	return "error: unknown command " .. tostring(command)
end

-- selene: allow(unused_variable)
local ok, result = pcall(function(...)
	--PILOTBLOX_DRIVER--
end, PilotBlox)
if ok then
	driver = result
else
	loadError = tostring(result)
	warn("[PilotBlox showcase] the driver failed to load: " .. loadError)
end
loaded = true
