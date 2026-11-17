--!nocheck
-- Port of packages/client/src/game/arena-view.ts.
-- Arena scenery, following design/concepts/arena-concept.png: painted grass with dirt paths
-- and an emblem, picket fence, hay bales, veggie crates, giant lettuces, team homes (cabbage /
-- tomato), farm, river, barn, windmill and a UFO. Visual only; collisions live in the sim.
--
--   local arena = ArenaView.build(folder, world, MODES[world.match.mode].layout)
--   arena.update(time)            -- every frame: windmill, UFO, banners, water, doors
--   for _, view in arena.bushes do view:fade(inside) end   -- or the game.ts loop over view.materials
--   arena.decor                   -- Folder with the small decorations (low quality: decor.Parent = nil)
--   arena.destroy()
--
-- Three space (model units) -> studs: x Coords.SCALE. Everything is anchored, non-colliding and
-- placed once, except the few animated pieces.
local Lighting = game:GetService("Lighting")

local Render = script.Parent
local Util = require(Render.Util)
local Common = require(Render.Arena.Common)
local Ground = require(Render.Arena.Ground)
local Props = require(Render.Arena.Props)
local Scenery = require(Render.Arena.Scenery)

local ArenaView = {}

local SCALE = Util.SCALE
local LAWN_TOP = -0.09 -- studs: the lawn around the arena sits just below the arena floor

-- Returns { bushes = {BushView}, decor = Folder, root = Folder, update(time), destroy() }.
-- BushView: { bush, group, model, materials, opacity, setOpacity(alpha), fade(inside), destroy() }.
function ArenaView.build(parent, world, layout)
	layout = layout or "horta"
	local width, height = world.arena.width, world.arena.height
	local animations = {}

	local root = Instance.new("Folder")
	root.Name = "Arena"
	root.Parent = parent

	-- Warm haze so the far farm fades out instead of ending in a hard edge (Three: Fog(HAZE, 42, 85)).
	local savedFog
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		savedFog = { Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd }
		Lighting.FogColor = Util.color(Common.HAZE)
		Lighting.FogStart = 42 * SCALE
		Lighting.FogEnd = 85 * SCALE
	end

	-- Lawn around the arena: one big slab under everything.
	local reach = 110
	Util.newPart(root, "Block", Vector3.new(reach * 2 * SCALE, 1, reach * 2 * SCALE), CFrame.new(0, LAWN_TOP - 0.5, 0), Common.GRASS_FAR, {
		name = "Lawn",
	})

	local layouts = Util.simConst("LAYOUTS", nil)
	local spec = layouts and layouts[layout]
	local goalHalfWidth = (spec and spec.goalHalfWidth) or 0

	local painter = Ground.paintedGround(root, world, layout, if goalHalfWidth > 0 then goalHalfWidth else 4)
	local floorTop = painter:top()
	Props.teamTint(root, width, height, floorTop)
	Props.fence(root, width, height, goalHalfWidth)
	if goalHalfWidth > 0 then
		Props.goal(root, "blue", goalHalfWidth, height / 2, floorTop)
		Props.goal(root, "red", goalHalfWidth, -height / 2, floorTop)
	end

	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = root
	Props.innerDecor(decor, world, layout)
	Scenery.outerDecor(decor, width, height, LAWN_TOP)

	local obstacles = Instance.new("Folder")
	obstacles.Name = "Obstacles"
	obstacles.Parent = root
	for _, o in world.obstacles do
		if o.kind == "hay" then
			Props.hayBale(obstacles, o)
		else
			Props.veggieCrate(obstacles, o)
		end
	end

	local bushFolder = Instance.new("Folder")
	bushFolder.Name = "Bushes"
	bushFolder.Parent = root
	local bushes = {}
	for i, b in world.bushes do
		bushes[i] = Props.lettuce(bushFolder, b)
	end

	-- Blue spawns at +y (sim) = +z; homes sit just past each end fence, facing the arena.
	for _, team in { "blue", "red" } do
		local z = (height / 2 + 4.2) * (if team == "blue" then 1 else -1)
		local cf = CFrame.new(0, 0, z * SCALE) * CFrame.Angles(0, if team == "blue" then math.pi else 0, 0)
		if team == "blue" then
			Scenery.cabbageHome(root, cf, animations)
		else
			Scenery.tomatoHome(root, cf, animations)
		end
	end

	Scenery.farmSide(root, width, height)
	Scenery.riverSide(root, width, height, animations)
	Scenery.backdrop(root, width, height, animations)

	local view = { bushes = bushes, decor = decor, root = root, floorTop = floorTop }

	-- Ambient animation: windmill, UFO, banners, water, doors.
	function view.update(time)
		for _, animate in animations do
			animate(time)
		end
	end

	function view.destroy()
		if savedFog then
			Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = savedFog[1], savedFog[2], savedFog[3]
			savedFog = nil
		end
		table.clear(animations)
		root:Destroy()
	end

	-- Callable both as view.update(time) (like the TS object) and view:update(time).
	for _, name in { "update", "destroy" } do
		local f = view[name]
		view[name] = function(a, ...)
			if a == view then
				return f(...)
			end
			return f(a, ...)
		end
	end
	return view
end

return ArenaView
