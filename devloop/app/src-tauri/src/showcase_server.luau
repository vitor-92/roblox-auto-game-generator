-- PilotBlox showcase runtime, server side. PilotBlox puts this Script in
-- ServerScriptService during a Roblox Studio play test it records (never in a
-- published game), with the game's pilotblox/stage.server.luau in place of the
-- marker below. As a Script it shares the game's server modules, so a stage
-- can reach the live game state through them and set up a scene: spawn the
-- rare fish, call the boss, move the player next to the action.
--
-- The stage is a chunk that receives this table as `...` and returns itself:
--
--   local PilotBlox = ...
--   local stage = {}
--   function stage.prepare(id) end   -- before a take of scene `id` starts
--   function stage.cue(name) end     -- when the client driver returns "stage:<name>"
--   function stage.reset(id) end     -- after the take, undo what prepare did
--   return stage
--
-- Only states the real game can reach: making the rare happen now is fine,
-- showing what the game does not have is not.

local Players = game:GetService("Players")

local bridge = script:WaitForChild("Bridge")

local PilotBlox = {}

-- The player being recorded (a Studio play test has one).
function PilotBlox.player(): Player?
	return Players:GetPlayers()[1]
end

-- The objects that call `module[method]` from now on, as a weak set: the way
-- to reach live state a game keeps in local variables (its sessions, rounds,
-- bosses), as long as it calls the method through the module table.
function PilotBlox.track(module: any, method: string): { [any]: boolean }
	local seen = setmetatable({}, { __mode = "k" })
	local original = module[method]
	assert(type(original) == "function", "no method " .. method)
	module[method] = function(self, ...)
		seen[self] = true
		return original(self, ...)
	end
	return seen
end

-- The stage loads after the bridge answers (below), so a stage that errors or
-- waits while it loads is reported instead of leaving the bridge silent.
local stage: any = nil
local loaded = false
local loadError: string? = nil

local function call(name: string, ...): string
	local fn = type(stage) == "table" and stage[name]
	if type(fn) ~= "function" then
		return "ok"
	end
	local ok, result = pcall(fn, ...)
	if not ok then
		warn("[PilotBlox stage] " .. name .. ": " .. tostring(result))
		return "error: " .. tostring(result)
	end
	return if type(result) == "string" then result else "ok"
end

bridge.OnInvoke = function(command: string, arg: any): string
	if loadError then
		return "error: the stage failed to load: " .. loadError
	end
	if not loaded then
		return if command == "ping" then "loading" else "error: the stage is still loading"
	end
	if command == "ping" then
		return "ok"
	elseif command == "prepare" or command == "cue" or command == "reset" or command == "start" then
		return call(command, arg)
	end
	return "error: unknown command " .. tostring(command)
end

-- selene: allow(unused_variable)
local ok, result = pcall(function(...)
	--PILOTBLOX_STAGE--
end, PilotBlox)
if ok then
	stage = result
else
	loadError = tostring(result)
	warn("[PilotBlox stage] the stage failed to load: " .. loadError)
end
loaded = true
