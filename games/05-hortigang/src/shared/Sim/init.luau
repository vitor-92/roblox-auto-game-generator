--!nocheck
-- HortiGang simulation: pure, deterministic Luau port of packages/sim.
-- No Roblox APIs here, so the same code runs on the server, on clients (prediction)
-- and in Lune tests (`lune run tests/run`).
local S = {}
for _, name in require(script.order) do
	local module = script:FindFirstChild(name)
	if module then
		require(module)(S)
	end
end
return S
