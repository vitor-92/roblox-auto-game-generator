--!nocheck
-- Port of packages/client/src/models/placeholder.ts
--
-- Capsule stand-in for characters without a real model yet.
-- Callable table: `require(script)(G, P, faction)` builds the model; `.FACTION_COLORS` by faction.

local M = {}

M.FACTION_COLORS = {
	veggie = 0x8bc34a,
	et = 0x7cfccf, -- PALETTE.alienMint
	robot = 0xb0bec5, -- PALETTE.robotSteel
}

local function create(G, _P, faction)
	local root = G.group()
	local capsule = G.part(G.capsule(0.45, 0.8), M.FACTION_COLORS[faction] or M.FACTION_COLORS.veggie)
	capsule.position.y = 0.85
	root:add(capsule)
	local nose = G.part(G.sphere(0.12), 0x222222)
	nose.position:set(0, 1.1, 0.42)
	root:add(nose)

	local function animate(state)
		local time, moving = state.time, state.moving
		capsule.position.y = 0.85 + math.abs(math.sin(time * (if moving then 10 else 2))) * (if moving then 0.12 else 0.03)
	end

	return { root = root, animate = animate }
end

return setmetatable(M, {
	__call = function(_, G, P, faction)
		return create(G, P, faction)
	end,
})
