--!nocheck
-- Port of packages/client/src/game/chaos-view.ts.
-- Chaos events on screen (sim: chaos.luau): a red mark on the ground fills up during the
-- 3 s warning, then a pumpkin drops on it, or the farmer's giant boot comes down. The impact
-- itself (explosion event) is drawn by the game. Visual only: positions and timing come from
-- `world.chaos`.
--
--   local chaos = ChaosView.new(folder)
--   chaos:sync(world, alpha, time)   -- every frame
--   chaos:destroy()
local G = require(script.Parent.Scene3)
local Util = require(script.Parent.Util)

local ChaosView = {}
ChaosView.__index = ChaosView

local SCALE = Util.SCALE
local PALETTE = G.PALETTE
local IDENTITY = CFrame.new()

local PUMPKIN = 0xf57c00
local PUMPKIN_DARK = 0xd35400
local STEM = 0x5d7a2a
local BOOT = 0x6d4c41
local BOOT_DARK = 0x4e342e
local SOLE = 0x2b2b2b
local DENIM = 0x3b5b92
local DENIM_DARK = 0x2f4a78

-- How long before impact the falling thing shows up, and where it starts.
local FALL_SECONDS = { ["pumpkin-rain"] = 0.55, ["farmer-stomp"] = 0.6 }
local FALL_HEIGHT = { ["pumpkin-rain"] = 14, ["farmer-stomp"] = 9 }

-- A chunky faceted pumpkin with a stem and a leaf.
local function pumpkin()
	local g = G.group("pumpkin")
	local body = G.part(G.sphere(0.85), PUMPKIN)
	body.scale:set(1, 0.72, 1)
	g:add(body)
	-- Ribs: slightly darker wedges around the body.
	for i = 0, 4 do
		local rib = G.part(G.sphere(0.42), PUMPKIN_DARK)
		local a = i / 5 * math.pi * 2
		rib.position:set(math.cos(a) * 0.55, 0, math.sin(a) * 0.55)
		rib.scale:set(0.8, 1.2, 0.8)
		g:add(rib)
	end
	local stem = G.part(G.cylinder(0.1, 0.14, 0.45, 6), STEM)
	stem.position.y = 0.72
	stem.rotation.z = 0.25
	local leaf = G.part(G.sphere(0.22), PALETTE.leaf500)
	leaf.scale:set(1.4, 0.35, 0.8)
	leaf.position:set(0.25, 0.68, 0)
	g:add(stem, leaf)
	return g
end

-- The farmer's giant work boot (and a bit of jeans going up out of view).
local function boot(radius)
	local g = G.group("boot")
	local s = radius / 3.6
	local sole = G.part(G.box(3 * s, 0.45 * s, 5.4 * s), SOLE)
	sole.position.y = 0.22 * s
	local foot = G.part(G.box(2.8 * s, 1.4 * s, 5 * s), BOOT)
	foot.position.y = 1.1 * s
	local toe = G.part(G.sphere(1.4 * s), BOOT)
	toe.scale:set(1, 0.6, 0.7)
	toe.position:set(0, 1 * s, 2.3 * s)
	local shaft = G.part(G.box(2.6 * s, 3.4 * s, 2.6 * s), BOOT_DARK)
	shaft.position:set(0, 3.2 * s, -1.1 * s)
	local leg = G.part(G.cylinder(1.15 * s, 1.25 * s, 5 * s, 8), DENIM)
	leg.position:set(0, 7.3 * s, -1.1 * s)
	local cuff = G.part(G.cylinder(1.35 * s, 1.35 * s, 0.5 * s, 8), DENIM_DARK)
	cuff.position:set(0, 5 * s, -1.1 * s)
	g:add(sole, foot, toe, shaft, leg, cuff)
	return g
end

function ChaosView.new(parent)
	local folder = Instance.new("Folder")
	folder.Name = "Chaos"
	folder.Parent = parent
	return setmetatable({
		folder = folder,
		anchor = Util.anchor(folder, "ChaosAnchor"),
		views = {},
		fallerPool = {},
		flatPool = {},
	}, ChaosView)
end

local function strikeKey(strike)
	return tostring(strike.at) .. string.format(":%.2f:%.2f", strike.pos.x, strike.pos.y)
end

function ChaosView:flat(color, transparency)
	local a = table.remove(self.flatPool) or Util.flat(self.anchor, color, transparency, 2)
	a.Color3 = Util.color(color)
	a.Transparency = transparency
	a.Visible = true
	return a
end

function ChaosView:create(kind, strike)
	local fallerKey = if kind == "farmer-stomp" then string.format("boot:%.3f", strike.radius) else "pumpkin"
	local pool = self.fallerPool[fallerKey]
	local faller = pool and table.remove(pool)
	if not faller then
		faller = if kind == "farmer-stomp" then boot(strike.radius) else pumpkin()
		faller.userData.key = fallerKey
		G.mount(faller, self.folder)
	end
	faller.visible = false
	faller.rotation:set(0, 0, 0)
	faller.position:set(strike.pos.x, 100, strike.pos.y)
	G.render(faller, IDENTITY, SCALE)
	return {
		fill = self:flat(PALETTE.tomato500, 0.75),
		ring = self:flat(PALETTE.tomato500, 0.1),
		shadow = self:flat(0x000000, 0.7),
		faller = faller,
		wasVisible = false,
	}
end

function ChaosView:remove(view)
	for _, a in { view.fill, view.ring, view.shadow } do
		a.Visible = false
		table.insert(self.flatPool, a)
	end
	local faller = view.faller
	faller.visible = false
	G.render(faller, IDENTITY, SCALE)
	local key = faller.userData.key
	self.fallerPool[key] = self.fallerPool[key] or {}
	table.insert(self.fallerPool[key], faller)
end

function ChaosView:place(view, kind, strike, tick, time)
	local tickRate = Util.simConst("TICK_RATE", 30)
	local warning = Util.simConst("CHAOS_WARNING_SECONDS", 3)
	local x, z, r = strike.pos.x, strike.pos.y, strike.radius
	local left = math.max(0, (strike.at - tick) / tickRate)
	-- The mark fills in as the impact nears and blinks faster at the end.
	local progress = 1 - math.min(1, left / warning)
	Util.placeFlat(view.fill, x, 0.06, z, r * (0.15 + 0.85 * progress))
	view.fill.Transparency = 1 - (0.18 + 0.22 * progress)
	Util.placeFlat(view.ring, x, 0.065, z, r, r - 0.18)
	local blink = 0.55 + 0.45 * math.sin(time * (8 + 16 * progress))
	view.ring.Visible = left > 0.6 or blink > 0.2

	local fall = FALL_SECONDS[kind] or 0.55
	local height = FALL_HEIGHT[kind] or 14
	local faller = view.faller
	local k = 1 - left / fall
	faller.visible = left < fall
	if kind == "farmer-stomp" then
		-- The boot's shadow grows over the whole warning (the boot itself would hide who is under
		-- it), then it drops in fast at the end.
		faller.position.y = height * (1 - k * k)
		Util.placeFlat(view.shadow, x, 0.07, z, r * 0.8 * (0.3 + 0.7 * progress))
		view.shadow.Transparency = 1 - (0.15 + 0.3 * progress)
		view.shadow.Visible = true
	else
		faller.position.y = height * (1 - k * k) + 0.7
		faller.rotation.y = time * 4
		view.shadow.Visible = left < fall * 2
		Util.placeFlat(view.shadow, x, 0.07, z, 0.8 * (0.5 + 0.8 * math.max(0, 1 - left / (fall * 2))))
		view.shadow.Transparency = 0.7
	end
	-- Hidden fallers are placed once (parked far away), not every frame.
	if faller.visible or view.wasVisible then
		G.render(faller, IDENTITY, SCALE)
	end
	view.wasVisible = faller.visible
end

-- `alpha` is how far the render is between the last two sim ticks.
function ChaosView:sync(world, alpha, time)
	local chaos = world.chaos
	local alive = {}
	local tick = world.tick - 1 + alpha
	if chaos and chaos.kind then
		for _, strike in chaos.strikes do
			local key = strikeKey(strike)
			alive[key] = true
			local view = self.views[key]
			if not view then
				view = self:create(chaos.kind, strike)
				self.views[key] = view
			end
			self:place(view, chaos.kind, strike, tick, time)
		end
	end
	for key, view in self.views do
		if not alive[key] then
			self:remove(view)
			self.views[key] = nil
		end
	end
end

function ChaosView:destroy()
	self.folder:Destroy()
	table.clear(self.views)
	table.clear(self.fallerPool)
	table.clear(self.flatPool)
end

return ChaosView
