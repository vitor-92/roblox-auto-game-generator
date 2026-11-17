-- Loads the Sim modules from disk for Lune, same order as Sim/init.luau.
local fs = require("@lune/fs")

local S = {}
for _, name in require("../../src/shared/Sim/order") do
	if fs.isFile("src/shared/Sim/" .. name .. ".luau") then
		require("../../src/shared/Sim/" .. name)(S)
	end
end
return S
