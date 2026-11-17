-- Runs the Lune specs: `lune run tests/run [filter]`
-- Every tests/**/<name>.spec.luau is a `function(t, S)` (t = harness, S = Sim namespace).
local fs = require("@lune/fs")
local process = require("@lune/process")

local T = require("./lib/test")
local S = require("./lib/loadSim")

local filter = process.args[1]
local files = {}
for _, dir in { "sim" } do
	if fs.isDir("tests/" .. dir) then
		for _, name in fs.readDir("tests/" .. dir) do
			if string.sub(name, -10) == ".spec.luau" and (not filter or string.find(name, filter, 1, true)) then
				table.insert(files, dir .. "/" .. string.sub(name, 1, -6))
			end
		end
	end
end
table.sort(files)

for _, file in files do
	T.setFile(file)
	local ok, err = pcall(function()
		require("./" .. file)(T, S)
	end)
	if not ok then
		T.results.failed += 1
		table.insert(T.results.failures, file .. ": failed to load\n    " .. tostring(err))
	end
end

for _, f in T.results.failures do
	print("FAIL " .. f)
end
print(`{T.results.passed} passed, {T.results.failed} failed ({#files} files)`)
process.exit(if T.results.failed > 0 then 1 else 0)
