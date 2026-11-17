-- Runs the Render modules against @lune/roblox instances (no Studio here).
-- lune run <this> <repoRoot>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local ROOT = process.cwd
local Instance = roblox.Instance

local game = Instance.new("DataModel")
local workspace = game:GetService("Workspace")
local moves = 0
roblox.implementMethod("Workspace", "BulkMoveTo", function(_self, parts, cframes, _mode)
	assert(#parts == #cframes, "BulkMoveTo length mismatch")
	for i, p in parts do
		p.CFrame = cframes[i]
	end
	moves += #parts
end)
roblox.implementMethod("Instance", "IsDescendantOf", function(self, other)
	local p = self.Parent
	while p do
		if p == other then
			return true
		end
		p = p.Parent
	end
	return false
end)

local rs = game:GetService("ReplicatedStorage")
local shared = Instance.new("Folder")
shared.Name = "Shared"
shared.Parent = rs
local simModule = Instance.new("ModuleScript")
simModule.Name = "Sim"
simModule.Parent = shared

local base = {
	math = math, table = table, string = string, bit32 = bit32, utf8 = utf8, os = os, coroutine = coroutine,
	typeof = typeof, type = type, pairs = pairs, ipairs = ipairs, next = next, select = select,
	setmetatable = setmetatable, getmetatable = getmetatable, rawget = rawget, rawset = rawset, rawequal = rawequal,
	tostring = tostring, tonumber = tonumber, error = error, pcall = pcall, xpcall = xpcall, assert = assert,
	print = print, warn = print, unpack = table.unpack,
	game = game, workspace = workspace,
}
for _, k in { "Instance", "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "Enum", "BrickColor", "NumberRange", "NumberSequence", "ColorSequence", "Font", "NumberSequenceKeypoint", "ColorSequenceKeypoint", "Rect", "Ray", "TweenInfo", "Random", "DateTime", "PhysicalProperties", "Faces", "Axes", "Region3" } do
	base[k] = (roblox :: any)[k]
end
local baseMeta = { __index = base }
local function envWith(extra)
	local e = table.clone(base)
	for k, v in extra do
		e[k] = v
	end
	return e
end

-- Sim
local S = {}
local orderSrc = fs.readFile(ROOT .. "/src/shared/Sim/order.luau")
local order = luau.load(orderSrc, { environment = envWith({}) })()
for _, name in order do
	local path = ROOT .. "/src/shared/Sim/" .. name .. ".luau"
	if fs.isFile(path) then
		luau.load(fs.readFile(path), { debugName = name, environment = envWith({}) })()(S)
	end
end

-- Fake `script` objects over the filesystem
local Script = {}
local function node(path)
	return setmetatable({ __path = path }, Script)
end
Script.__index = function(self, key)
	local path = rawget(self, "__path")
	if key == "FindFirstChild" or key == "WaitForChild" then
		return function(_, name)
			local p = path .. "/" .. name
			if fs.isFile(p .. ".luau") or fs.isDir(p) then
				return node(p)
			end
			return nil
		end
	elseif key == "IsA" then
		return function(_, class)
			if class == "ModuleScript" or class == "LuaSourceContainer" then
				return fs.isFile(path .. ".luau") or fs.isFile(path .. "/init.luau")
			end
			return class == "Folder" and fs.isDir(path)
		end
	elseif key == "GetFullName" then
		return function()
			return path
		end
	elseif key == "Name" then
		return string.match(path, "[^/]+$")
	end
	if key == "Parent" then
		return node(string.match(path, "^(.*)/[^/]+$"))
	end
	return node(path .. "/" .. key)
end

local cache = {}
local function req(x)
	if typeof(x) == "Instance" then
		assert(x == simModule, "unexpected Instance require: " .. x:GetFullName())
		return S
	end
	local path = rawget(x, "__path")
	if cache[path] ~= nil then
		return cache[path]
	end
	local file = path .. ".luau"
	if not fs.isFile(file) then
		file = path .. "/init.luau"
	end
	local env = envWith({ script = x, require = req })
	-- Lune has no defaults for some layout properties: read them through test methods instead.
	local source = fs.readFile(file)
	source = string.gsub(source, "%.AbsoluteSize", ":__absSize()")
	source = string.gsub(source, "%.AbsolutePosition", ":__absPos()")
	source = string.gsub(source, "%.ViewportSize", ":__viewport()")
	source = string.gsub(source, "%.TextBounds", ":__textBounds()")
	local result = luau.load(source, { debugName = file, environment = env })()
	cache[path] = result
	return result
end


-- Extra mocks for client code.
-- Events: fake signals (Lune instances have no events).
local signals = setmetatable({}, { __mode = "k" })
local function fakeSignal()
	local handlers = {}
	local sig = {}
	function sig:Connect(fn)
		table.insert(handlers, fn)
		return { Disconnect = function() end, Connected = true }
	end
	sig.Once = sig.Connect
	function sig:Fire(...)
		for _, fn in handlers do
			fn(...)
		end
	end
	function sig:Wait() end
	return sig
end
local function eventProp(class, name)
	roblox.implementProperty(class, name, function(self)
		signals[self] = signals[self] or {}
		signals[self][name] = signals[self][name] or fakeSignal()
		return signals[self][name]
	end)
end
for _, name in { "Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up" } do
	eventProp("GuiButton", name)
end
for _, name in { "InputBegan", "InputEnded", "InputChanged", "MouseEnter", "MouseLeave" } do
	eventProp("GuiObject", name)
end
for _, name in { "FocusLost", "Focused" } do
	eventProp("TextBox", name)
end
for _, name in { "InputBegan", "InputEnded", "InputChanged", "TouchMoved", "TouchEnded", "TouchStarted", "WindowFocusReleased", "WindowFocused", "LastInputTypeChanged" } do
	eventProp("UserInputService", name)
end
for _, name in { "RenderStepped", "Heartbeat", "Stepped" } do
	eventProp("RunService", name)
end
eventProp("Instance", "Changed")
eventProp("Instance", "Destroying")
eventProp("Sound", "Ended")
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function()
	return fakeSignal()
end)
roblox.implementProperty("UserInputService", "TouchEnabled", function()
	return TOUCH == true
end)
roblox.implementProperty("UserInputService", "MouseEnabled", function()
	return true
end)
roblox.implementProperty("UserInputService", "KeyboardEnabled", function()
	return true
end)
roblox.implementProperty("UserInputService", "GamepadEnabled", function()
	return false
end)
roblox.implementProperty("Camera", "ViewportSize", function()
	return roblox.Vector2.new(1280, 720)
end)
roblox.implementProperty("GuiService", "TopbarInset", function()
	return roblox.Rect.new(0, 0, 200, 58)
end)
roblox.implementMethod("Instance", "__absSize", function()
	return roblox.Vector2.new(1280, 720)
end)
roblox.implementMethod("Instance", "__absPos", function()
	return roblox.Vector2.new(0, 0)
end)
roblox.implementMethod("Instance", "__viewport", function()
	return roblox.Vector2.new(1280, 720)
end)
roblox.implementMethod("Instance", "__textBounds", function()
	return roblox.Vector2.new(100, 20)
end)
roblox.implementProperty("GuiBase2d", "AbsoluteSize", function()
	return roblox.Vector2.new(1280, 720)
end)
roblox.implementProperty("GuiBase2d", "AbsolutePosition", function()
	return roblox.Vector2.new(0, 0)
end)
roblox.implementMethod("TweenService", "Create", function(_, inst, _info, props)
	return {
		Play = function()
			for k, v in props do
				pcall(function()
					inst[k] = v
				end)
			end
		end,
		Cancel = function() end,
		Pause = function() end,
		Completed = fakeSignal(),
	}
end)
roblox.implementMethod("GuiService", "GetGuiInset", function()
	return roblox.Vector2.new(0, 58), roblox.Vector2.new(0, 0)
end)
roblox.implementMethod("RunService", "IsStudio", function()
	return false
end)
roblox.implementMethod("RunService", "IsServer", function()
	return false
end)
roblox.implementMethod("RunService", "IsClient", function()
	return true
end)
roblox.implementMethod("Sound", "Play", function() end)
roblox.implementMethod("Sound", "Stop", function() end)
roblox.implementMethod("SocialService", "PromptGameInvite", function() end)
roblox.implementMethod("ContextActionService", "BindAction", function() end)
roblox.implementMethod("ContextActionService", "UnbindAction", function() end)
roblox.implementMethod("TextService", "GetTextSize", function(_, text, size)
	return roblox.Vector2.new(#text * size * 0.55, size)
end)
roblox.implementMethod("Instance", "Clone", function(self)
	return self
end)
local players = game:GetService("Players")
local uis = game:GetService("UserInputService")
for _, m in { "IsKeyDown" } do
	roblox.implementMethod("UserInputService", m, function()
		return false
	end)
end
roblox.implementMethod("UserInputService", "GetMouseLocation", function()
	return roblox.Vector2.new(400, 300)
end)
roblox.implementMethod("Camera", "WorldToViewportPoint", function(_self, v)
	return roblox.Vector3.new(400 + v.X, 300 + v.Z, 10), true
end)
roblox.implementMethod("Camera", "ViewportPointToRay", function(_self, x, y)
	return roblox.Ray.new(roblox.Vector3.new(0, 60, 40), roblox.Vector3.new((x - 400) / 400, -1, (y - 300) / 300 - 0.5))
end)
local camera = Instance.new("Camera")
camera.Parent = workspace
workspace.CurrentCamera = camera
-- UserInputService stand-in (its real properties have no defaults in Lune).
local fakeUIS = {
	TouchEnabled = false, MouseEnabled = true, KeyboardEnabled = true, GamepadEnabled = false,
	InputBegan = fakeSignal(), InputEnded = fakeSignal(), InputChanged = fakeSignal(),
	TouchMoved = fakeSignal(), TouchEnded = fakeSignal(), TouchStarted = fakeSignal(),
	WindowFocusReleased = fakeSignal(), WindowFocused = fakeSignal(), LastInputTypeChanged = fakeSignal(),
	MouseIconEnabled = true,
}
function fakeUIS:IsKeyDown()
	return false
end
function fakeUIS:IsMouseButtonPressed()
	return false
end
function fakeUIS:GetMouseLocation()
	return roblox.Vector2.new(400, 300)
end
function fakeUIS:GetLastInputType()
	return roblox.Enum.UserInputType.MouseMovement
end
local realGame = game
local gameProxy = setmetatable({}, {
	__index = function(_, key)
		if key == "GetService" then
			return function(_, name)
				if name == "UserInputService" then
					return fakeUIS
				end
				return realGame:GetService(name)
			end
		end
		local v = realGame[key]
		if type(v) == "function" then
			return function(_, ...)
				return v(realGame, ...)
			end
		end
		return v
	end,
})
base.game = gameProxy
-- task: spawned functions run in coroutines that park forever at their first wait (loops never spin).
local spawned = setmetatable({}, { __mode = "k" })
local function spawnFn(f, ...)
	local co = coroutine.create(f)
	spawned[co] = true
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		print("task error: " .. tostring(err))
	end
	return co
end
base.task = {
	spawn = spawnFn,
	defer = spawnFn,
	delay = function() end,
	cancel = function() end,
	wait = function()
		if spawned[coroutine.running()] then
			coroutine.yield()
		end
		return 0
	end,
}
base.tick = os.clock
base.Random = roblox.Random
base.TweenInfo = { new = function(...) return { ... } end }
base.Rect = roblox.Rect
base.Ray = roblox.Ray
base.DateTime = {
	now = function()
		return { UnixTimestampMillis = 1763200000000, UnixTimestamp = 1763200000, ToIsoDate = function() return "2026-11-15T00:00:00Z" end }
	end,
	fromUnixTimestampMillis = function(ms)
		return { UnixTimestampMillis = ms, UnixTimestamp = ms // 1000 }
	end,
}

-- Locale checks: every text on screen under `root` (rich text tags stripped).
local function textsOf(root)
	local out = {}
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
			local text = string.gsub(d.Text, "<[^>]*>", "")
			if text ~= "" then
				table.insert(out, { text = text, path = d:GetFullName() })
			end
		end
	end
	return out
end

-- Letters only Portuguese uses among our three languages (é, á... are Spanish too, but not English).
local PT_LETTERS = {}
for _, ch in { "ã", "õ", "ç", "â", "ê", "ô", "à", "á", "é", "í", "ó", "ú", "Ã", "Õ", "Ç", "Â", "Ê", "Ô", "À", "Á", "É", "Í", "Ó", "Ú" } do
	PT_LETTERS[utf8.codepoint(ch)] = true
end
-- Texts that may keep accents in any language.
local ACCENT_OK = { ["Português"] = true }

-- Whether a text shown to an English player still has Portuguese letters in it.
local function looksPortuguese(text)
	if ACCENT_OK[text] or not utf8.len(text) then
		return false
	end
	for _, cp in utf8.codes(text) do
		if PT_LETTERS[cp] then
			return true
		end
	end
	return false
end

-- Texts under `root` that look untranslated for an English player.
local function untranslated(root)
	local out = {}
	for _, t in textsOf(root) do
		if looksPortuguese(t.text) then
			table.insert(out, t.text)
		end
	end
	return out
end

return {
	textsOf = textsOf,
	looksPortuguese = looksPortuguese,
	untranslated = untranslated,
	S = S,
	req = req,
	node = node,
	game = game,
	workspace = workspace,
	Instance = Instance,
	roblox = roblox,
	ROOT = ROOT,
	envWith = envWith,
	moves = function()
		return moves
	end,
}
