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
-- Actions PilotBlox performs for `step()`: "key:E" presses E, "hold:W:600"
-- holds W for 600 ms ("hold:W+A:600" holds both), "tap:Space:8" presses Space 8 times (real input, as a
-- player's), "stage:<cue>" runs the cue in the server stage
-- (pilotblox/stage.server.luau), "done" ends the take.
-- A version 1 driver (step() only, no scenes) is recorded as one long take.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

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

-- Back to the game's own camera, easing out of the dolly.
function PilotBlox.resetCamera(seconds: number?)
	move(dolly, 0, seconds)
	fovActive = false
	override = nil
end

local function apply(dt: number)
	local cf = camera.CFrame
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
		call("begin", arg)
		return "ok"
	elseif command == "finish" then
		call("finish", arg)
		PilotBlox.resetCamera(0.4)
		return "ok"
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
