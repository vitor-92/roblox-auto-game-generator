-- Builds a place from the production place with only the Rojo-managed code swapped in,
-- so anything that exists only in production (sky, lighting effects, SpawnLocation, chat
-- settings) survives a publish. Prints the scripts that change.
-- Usage (from the repository root): lune run games/04-nonsenseauto/tools/merge-prod.luau <prod.rbxl> <rojo.rbxl> <out.rbxl>
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local prod = roblox.deserializePlace(fs.readFile(process.args[1]))
local built = roblox.deserializePlace(fs.readFile(process.args[2]))

-- Managed paths, as in games/04-nonsenseauto/default.project.json.
local managed = {
	{ "ReplicatedStorage", "Shared" },
	{ "ServerScriptService", "Server" },
	{ "StarterPlayer", "StarterPlayerScripts", "Client" },
	{ "ServerStorage", "MetricsCore" },
}

local function find(root, path)
	local node = root
	for _, name in path do
		node = node and node:FindFirstChild(name)
	end
	return node
end

-- Source per script path, to report what changes.
local function sources(root)
	local map = {}
	local all = root:GetDescendants()
	table.insert(all, root)
	for _, inst in all do
		if inst:IsA("LuaSourceContainer") then
			map[inst:GetFullName()] = inst.Source
		end
	end
	return map
end

local before, after = {}, {}
for _, path in managed do
	local old = find(prod, path)
	if old then
		for k, v in sources(old) do
			before[k] = v
		end
	end
end

for _, path in managed do
	local new = find(built, path)
	assert(new, "missing in Rojo build: " .. table.concat(path, "."))
	local parentPath = table.move(path, 1, #path - 1, 1, {})
	local parent = find(prod, parentPath)
	assert(parent, "missing parent in production: " .. table.concat(parentPath, "."))
	local old = parent:FindFirstChild(path[#path])
	if old then
		old.Parent = nil
	end
	new.Parent = parent
	for k, v in sources(new) do
		after[k] = v
	end
end

local changed, added, removed = {}, {}, {}
for k, v in after do
	if before[k] == nil then
		table.insert(added, k)
	elseif before[k] ~= v then
		table.insert(changed, k)
	end
end
for k in before do
	if after[k] == nil then
		table.insert(removed, k)
	end
end
table.sort(changed)
table.sort(added)
table.sort(removed)
print("changed: " .. #changed)
for _, k in changed do
	print("  " .. k)
end
print("added: " .. #added)
for _, k in added do
	print("  " .. k)
end
print("removed: " .. #removed)
for _, k in removed do
	print("  " .. k)
end

fs.writeFile(process.args[3], roblox.serializePlace(prod))
print("written " .. process.args[3])
