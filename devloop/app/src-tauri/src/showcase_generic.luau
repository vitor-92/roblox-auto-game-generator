-- PilotBlox's generic showcase driver: used when the game has no
-- `pilotblox/showcase.luau` of its own. It runs in the play test's client
-- (Studio only, never in the published game), walks the avatar to the
-- game's ProximityPrompts, asks PilotBlox to press their key, and wanders
-- and jumps in between so the recording always has movement.
--
-- Version 1 (this driver): the chunk returns a table with `step()`, called
-- again and again while the video is recorded in segments of about 26 s, and
-- optional `start()` and `stop()`. `step()` should return within a second or
-- two. It may return an action for PilotBlox to perform with real input:
-- "key:E" presses a key, "hold:E:1500" holds it for 1.5 seconds ("hold:W+A:500"
-- holds both), "tap:Space:8" presses it 8 times. Good moments are marked by
-- printing
--   AUTOGAMING_CLIP <DateTime.now().UnixTimestampMillis> <label>[ | <hook text>]
-- and the clips are cut around them.
--
-- Version 2 (directed scenes, what the agent's study writes): the chunk starts
-- with `local PilotBlox = ...` (the runtime's helpers) and returns
--   { version = 2, scenes = { { id, title, hook, weight, seconds } ... },
--     ready(), begin(id), step(), finish(id) }
-- PilotBlox plans which scenes to record from their weights; for each take it
-- calls `step()` until `ready()` (off camera), runs the server stage's
-- `prepare(id)` (pilotblox/stage.server.luau, a Script that shares the game's
-- server modules), `begin(id)`, starts the capture, performs `step()`'s
-- actions until it returns "done" ("stage:<cue>" runs the stage's `cue`), then
-- `finish(id)` and the stage's `reset(id)`. `PilotBlox.mark(label, hook)`
-- prints the marker; `PilotBlox.dolly`, `fov`, `camera` and `resetCamera`
-- direct the camera. A take without a marker with a hook is recorded again.
-- Only scenes the game really has: the rare may happen now, nothing else.

local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")

local player = Players.LocalPlayer
local driver = {}
local visits = {}
local steps = 0
-- The last place the avatar stood on dry ground: it goes back there from water.
local lastGround: Vector3? = nil

local function mark(label: string)
	print(string.format("AUTOGAMING_CLIP %d %s", DateTime.now().UnixTimestampMillis, label))
end

local function body()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return humanoid, root :: BasePart
	end
	return nil, nil
end

local function promptPosition(prompt: ProximityPrompt): Vector3?
	local parent = prompt.Parent
	if parent and parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent and parent:IsA("BasePart") then
		return parent.Position
	elseif parent and parent:IsA("Model") then
		return parent:GetPivot().Position
	end
	return nil
end

local function prompts()
	local found = {}
	for _, item in workspace:GetDescendants() do
		if item:IsA("ProximityPrompt") and item.Enabled then
			local position = promptPosition(item)
			if position then
				table.insert(found, { prompt = item, position = position })
			end
		end
	end
	return found
end

local function swimming(humanoid: Humanoid): boolean
	return humanoid:GetState() == Enum.HumanoidStateType.Swimming
end

local function noteGround(humanoid: Humanoid, root: BasePart)
	if
		humanoid.FloorMaterial ~= Enum.Material.Air
		and humanoid.FloorMaterial ~= Enum.Material.Water
		and not swimming(humanoid)
	then
		lastGround = root.Position
	end
end

local function walk(
	humanoid: Humanoid,
	root: BasePart,
	goal: Vector3,
	budget: number,
	reach: number
): number
	-- Paths avoid water; the avatar never goes swimming on its own.
	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = true,
		WaypointSpacing = 6,
		Costs = { Water = math.huge },
	})
	local computed = pcall(function()
		path:ComputeAsync(root.Position, goal)
	end)
	local waypoints = if computed and path.Status == Enum.PathStatus.Success
		then path:GetWaypoints()
		else { { Position = goal, Action = Enum.PathWaypointAction.Walk } }
	local deadline = os.clock() + budget
	for _, waypoint in waypoints do
		if os.clock() > deadline or (root.Position - goal).Magnitude <= reach then
			break
		end
		if waypoint.Action == Enum.PathWaypointAction.Jump then
			humanoid.Jump = true
		end
		humanoid:MoveTo(waypoint.Position)
		local started = os.clock()
		while
			(root.Position - waypoint.Position).Magnitude > 4
			and os.clock() - started < 2.5
			and os.clock() < deadline
		do
			if (root.Position - goal).Magnitude <= reach then
				break
			end
			task.wait(0.05)
			noteGround(humanoid, root)
			if swimming(humanoid) then
				humanoid:MoveTo(root.Position)
				return math.huge
			end
			local flat = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			if flat.Magnitude < 1 and os.clock() - started > 0.6 then
				humanoid.Jump = true
			end
		end
	end
	humanoid:MoveTo(root.Position)
	return (root.Position - goal).Magnitude
end

function driver.start()
	mark("start")
end

function driver.step(): string?
	local humanoid, root = body()
	if not humanoid or not root then
		task.wait(1)
		return nil
	end
	steps += 1
	noteGround(humanoid, root)
	if swimming(humanoid) and lastGround then
		-- Back to dry land: straight to where it last stood, jumping out of the water.
		humanoid:MoveTo(lastGround)
		local started = os.clock()
		while swimming(humanoid) and os.clock() - started < 6 do
			humanoid.Jump = true
			task.wait(0.2)
		end
		return nil
	end
	local found = prompts()
	table.sort(found, function(a, b)
		local va, vb = visits[a.prompt] or 0, visits[b.prompt] or 0
		if va ~= vb then
			return va < vb
		end
		return (a.position - root.Position).Magnitude < (b.position - root.Position).Magnitude
	end)
	local target = found[1]
	if target and steps % 4 ~= 0 then
		local prompt: ProximityPrompt = target.prompt
		visits[prompt] = (visits[prompt] or 0) + 1
		local reach = math.max(3, prompt.MaxActivationDistance - 2)
		local distance = walk(humanoid, root, target.position, 7, reach)
		if distance <= prompt.MaxActivationDistance then
			local action = if prompt.ActionText ~= "" then prompt.ActionText else "interact"
			mark(action)
			local key = prompt.KeyboardKeyCode.Name
			if prompt.HoldDuration > 0 then
				return string.format("hold:%s:%d", key, math.ceil(prompt.HoldDuration * 1000) + 150)
			end
			return "key:" .. key
		end
		return nil
	end
	-- Wander: a short walk somewhere nearby, with a jump, so the shot moves.
	local offset = Vector3.new(math.random(-40, 40), 0, math.random(-40, 40))
	walk(humanoid, root, root.Position + offset, 5, 4)
	humanoid.Jump = true
	return nil
end

function driver.stop()
	local humanoid, root = body()
	if humanoid and root then
		humanoid:MoveTo(root.Position)
	end
end

return driver
