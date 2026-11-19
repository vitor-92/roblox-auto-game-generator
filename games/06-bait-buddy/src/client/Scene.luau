-- Everything around the fish: sky, water, sea floor and the props of each
-- spot (pier, reef, abyss), the fisher on the pier or boat, the line and the
-- bait (the swimmer). Built from simple parts; only looks, no rules. Main
-- calls setSpot when the spot changes, animate every frame and drawBait with
-- the bait position.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Scene = {}

type Spec = { [string]: any }

-- Per spot: sky, water from the surface to the bottom, sea floor, light.
local LOOKS: { Spec } = {
	{
		sky = { 150, 210, 245 },
		horizon = { 225, 240, 250 },
		top = { 80, 170, 215 },
		deep = { 20, 70, 120 },
		floor = { 214, 194, 146 },
		ambient = { 130, 140, 150 },
		clock = 14,
		brightness = 2,
		rays = true,
		station = "pier",
	},
	{
		sky = { 120, 200, 245 },
		horizon = { 255, 225, 190 },
		top = { 50, 200, 210 },
		deep = { 20, 100, 140 },
		floor = { 245, 200, 175 },
		ambient = { 150, 150, 150 },
		clock = 12,
		brightness = 2.4,
		rays = true,
		station = "boat",
	},
	{
		sky = { 20, 25, 60 },
		horizon = { 60, 50, 110 },
		top = { 30, 60, 115 },
		deep = { 8, 16, 45 },
		floor = { 35, 35, 55 },
		ambient = { 85, 95, 140 },
		clock = 14,
		brightness = 1.1,
		night = true,
		rays = false,
		station = "boat",
	},
}

local WORLD
local root: Folder
local spotFolder: Folder? = nil
local currentSpot = 0

local waterBands: { Part } = {}
local skyPart: Part
local horizonPart: Part
local sunPart: Part
local waves: { Part } = {}
local bubbles: { { part: Part, speed: number, phase: number } } = {}
local weeds: { { parts: { Part }, base: Vector3, phase: number, segment: number } } = {}
local rays: { { part: Part, x: number, phase: number } } = {}
local drifters: { { part: Part, origin: Vector3, phase: number } } = {}
local clouds: { { part: Part, speed: number } } = {}

local WIDTH = 320

local function rgb(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

local function grey(value: number): Color3
	return Color3.fromRGB(value, value, value)
end

local function part(parent: Instance, size: Vector3, color: Color3, cframe: CFrame?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.Color = color
	p.CFrame = cframe or CFrame.new()
	p.Parent = parent
	return p
end

-- Classic Roblox look: props are Plastic blocks; only the sun, bubbles,
-- stars and glowing dots are balls.
local function block(parent: Instance, size: Vector3, color: Color3, cframe: CFrame?): Part
	return part(parent, size, color, cframe)
end

local function sphere(parent: Instance, size: Vector3, color: Color3, cframe: CFrame?): Part
	local p = part(parent, size, color, cframe)
	p.Shape = Enum.PartType.Ball
	return p
end

local function cylinder(parent: Instance, size: Vector3, color: Color3, cframe: CFrame?): Part
	local p = part(parent, size, color, cframe)
	p.Shape = Enum.PartType.Cylinder
	return p
end

--------------------------------------------------------------------------------
-- Pieces that never change
--------------------------------------------------------------------------------

-- The fisher and the bait are the Roblox avatars of the players in those
-- seats (the server puts them in ReplicatedStorage.Avatars; "Robot" is the
-- robot partner). Each client clones them, anchors the root and poses the
-- limbs through their Motor6Ds.
type Avatar = {
	id: number,
	model: Model,
	root: BasePart,
	motors: { [string]: Motor6D },
	feet: number, -- root height above the feet
}

local FISHER_AT = Vector3.new(-6, 2.6, 0) -- feet on the deck
local FISHER_LOOK = Vector3.new(1, 0, 0.55).Unit -- toward the water, turned to the camera
local BAIT_SCALE = 1
local FISHER_SCALE = 1.2

local seats = { bait = -1, rod = -1 }
local avatars: { [string]: Avatar? } = { bait = nil, rod = nil }
local rod: Part
local reel: Part
local line: Part
local baitFacing = 1
local lastBaitX = 0

local function avatarSource(id: number): Model?
	local folder = ReplicatedStorage:FindFirstChild("Avatars")
	local source = folder and folder:FindFirstChild(if id == 0 then "Robot" else tostring(id))
	return if source and source:IsA("Model") then source else nil
end

local function cloneAvatar(id: number, scale: number): Avatar?
	local source = avatarSource(id)
	if not source then
		return nil
	end
	local model = source:Clone()
	local rootPart = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not rootPart then
		model:Destroy()
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.EvaluateStateMachine = false
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	local motors = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = item == rootPart
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
			item.CastShadow = false
			item.Massless = true
		elseif item:IsA("Motor6D") then
			motors[item.Name] = item
		elseif item:IsA("Script") or item:IsA("LocalScript") then
			item:Destroy()
		end
	end
	rootPart.Transparency = 1
	model.PrimaryPart = rootPart
	if scale ~= 1 then
		model:ScaleTo(scale)
	end
	model:PivotTo(CFrame.new())
	local box, size = model:GetBoundingBox()
	local feet = rootPart.Position.Y - (box.Position.Y - size.Y / 2)
	model.Parent = root
	return { id = id, model = model, root = rootPart, motors = motors, feet = feet }
end

-- Puts the avatars of these seats in the scene (0 is the robot).
local function useSeat(seat: string, id: number, scale: number)
	local current = avatars[seat]
	if seats[seat] == id and current then
		return
	end
	local avatar = cloneAvatar(id, scale)
	if not avatar then
		return -- not replicated yet; drawBait tries again
	end
	if current then
		current.model:Destroy()
	end
	seats[seat] = id
	avatars[seat] = avatar
end

local function buildRod()
	rod = part(root, Vector3.new(0.3, 0.3, 1), Color3.fromRGB(60, 40, 30))
	reel = cylinder(root, Vector3.new(0.4, 0.9, 0.9), grey(200))
	line = part(root, Vector3.new(0.1, 0.1, 1), grey(245))
	line.Transparency = 0.15
end

local function pose(avatar: Avatar, joints: { [string]: CFrame })
	for name, transform in joints do
		local motor = avatar.motors[name]
		if motor then
			motor.Transform = transform
		end
	end
end

local function buildSkyAndWater()
	local surface, bottom = WORLD.surface, WORLD.bottom
	skyPart = part(root, Vector3.new(WIDTH, 70, 1), grey(200), CFrame.new(0, surface + 35, -10))
	horizonPart = part(root, Vector3.new(WIDTH, 8, 1), grey(220), CFrame.new(0, surface + 4, -9.8))
	horizonPart.Transparency = 0.4
	sunPart = sphere(
		root,
		Vector3.new(9, 9, 0.5),
		Color3.fromRGB(255, 240, 180),
		CFrame.new(38, surface + 26, -9.5)
	)
	sunPart.Material = Enum.Material.Neon

	-- Water in bands, lighter at the top.
	local bands = 8
	local depth = surface - bottom + 6
	for index = 1, bands do
		local height = depth / bands
		table.insert(
			waterBands,
			part(
				root,
				Vector3.new(WIDTH, height + 0.05, 1),
				grey(100),
				CFrame.new(0, surface - height * (index - 0.5), -8)
			)
		)
	end
	-- Surface: little waves.
	for x = -WIDTH / 2, WIDTH / 2, 8 do
		local wave = block(root, Vector3.new(9, 1.2, 1.5), grey(245), CFrame.new(x, surface, -5))
		wave.Transparency = 0.25
		table.insert(waves, wave)
	end
	-- Bubbles drifting up.
	local random = Random.new(7)
	for index = 1, 22 do
		local size = random:NextNumber(0.3, 0.8)
		local bubble = sphere(root, Vector3.new(size, size, size), Color3.fromRGB(220, 245, 255))
		bubble.Material = Enum.Material.Glass
		bubble.Transparency = 0.35
		table.insert(
			bubbles,
			{ part = bubble, speed = random:NextNumber(2.5, 6), phase = index * 7.3 }
		)
	end
end

--------------------------------------------------------------------------------
-- Props of each spot
--------------------------------------------------------------------------------

local function seaweed(
	parent: Instance,
	x: number,
	z: number,
	height: number,
	color: Color3,
	phase: number
)
	local segments = math.max(2, math.floor(height / 4))
	local parts = {}
	for _ = 1, segments do
		local leaf = block(parent, Vector3.new(1.2, height / segments + 0.8, 0.5), color)
		table.insert(parts, leaf)
	end
	table.insert(weeds, {
		parts = parts,
		base = Vector3.new(x, WORLD.bottom, z),
		phase = phase,
		segment = height / segments,
	})
end

local function rock(parent: Instance, x: number, z: number, size: Vector3, color: Color3)
	local tilt = CFrame.Angles(0, math.sin(x) * 0.6, math.cos(x * 1.7) * 0.25)
	local r = block(parent, size, color, CFrame.new(x, WORLD.bottom + size.Y * 0.3, z) * tilt)
	r.Material = Enum.Material.Slate
	return r
end

local function coral(parent: Instance, random: Random, x: number, z: number, color: Color3)
	local base = Vector3.new(x, WORLD.bottom, z)
	local branches = random:NextInteger(3, 5)
	for _ = 1, branches do
		local angle = random:NextNumber(-0.7, 0.7)
		local length = random:NextNumber(4, 9)
		local direction = Vector3.new(math.sin(angle), math.cos(angle), 0)
		local mid = base + direction * length / 2
		local branch = cylinder(
			parent,
			Vector3.new(length, 0.9, 0.9),
			color,
			CFrame.lookAt(mid, base) * CFrame.Angles(0, math.rad(90), 0)
		)
		branch.Material = Enum.Material.Pebble
		block(
			parent,
			Vector3.new(1.4, 1.4, 1.4),
			color:Lerp(grey(255), 0.3),
			CFrame.new(base + direction * length)
		)
	end
end

local function starfish(parent: Instance, x: number, z: number, color: Color3)
	local center = CFrame.new(x, WORLD.bottom + 0.6, z) * CFrame.Angles(math.rad(80), 0, 0)
	for arm = 0, 4 do
		block(
			parent,
			Vector3.new(2.2, 0.6, 0.6),
			color,
			center * CFrame.Angles(0, 0, arm * math.pi * 2 / 5) * CFrame.new(1, 0, 0)
		)
	end
end

local function glowPlant(
	parent: Instance,
	x: number,
	z: number,
	height: number,
	color: Color3,
	light: boolean
)
	local stalk = part(
		parent,
		Vector3.new(0.5, height, 0.5),
		Color3.fromRGB(60, 60, 90),
		CFrame.new(x, WORLD.bottom + height / 2, z)
	)
	stalk.Material = Enum.Material.Plastic
	local cap =
		block(parent, Vector3.new(2.6, 1.3, 2.6), color, CFrame.new(x, WORLD.bottom + height, z))
	cap.Material = Enum.Material.Neon
	if light then
		local glow = Instance.new("PointLight")
		glow.Color = color
		glow.Range = 16
		glow.Brightness = 1.5
		glow.Parent = cap
	end
end

local function buildStation(parent: Instance, kind: string, look: Spec)
	local surface = WORLD.surface
	if kind == "pier" then
		local wood = Color3.fromRGB(150, 105, 70)
		for index = 0, 5 do
			local plank = part(
				parent,
				Vector3.new(3.1, 1.2, 6),
				wood:Lerp(grey(0), (index % 2) * 0.08),
				CFrame.new(-18.5 + index * 3.3, 2, -2)
			)
			plank.Material = Enum.Material.WoodPlanks
		end
		for _, x in { -18, -11, -4 } do
			local post = cylinder(
				parent,
				Vector3.new(WORLD.surface - WORLD.bottom + 4, 1.3, 1.3),
				Color3.fromRGB(105, 75, 50),
				CFrame.new(x, (2 + WORLD.bottom) / 2, -3) * CFrame.Angles(0, 0, math.rad(90))
			)
			post.Material = Enum.Material.Wood
		end
		-- Bucket and a rope coil on the deck.
		cylinder(
			parent,
			Vector3.new(1.6, 1.4, 1.4),
			Color3.fromRGB(90, 140, 200),
			CFrame.new(-14, 3.4, -1) * CFrame.Angles(0, 0, math.rad(90))
		)
		cylinder(
			parent,
			Vector3.new(0.5, 1.8, 1.8),
			Color3.fromRGB(200, 180, 120),
			CFrame.new(-10, 2.85, -1) * CFrame.Angles(0, 0, math.rad(90))
		)
		-- Far island.
		block(
			parent,
			Vector3.new(60, 10, 1),
			Color3.fromRGB(110, 160, 110),
			CFrame.new(-70, surface + 1, -9.6)
		)
		block(
			parent,
			Vector3.new(30, 7, 1),
			Color3.fromRGB(130, 175, 120),
			CFrame.new(80, surface + 1, -9.6)
		)
	else
		-- A small boat floating at the surface.
		local hull = part(
			parent,
			Vector3.new(18, 2.6, 6),
			Color3.fromRGB(240, 240, 235),
			CFrame.new(-10, 1.2, -2)
		)
		local keel = block(
			parent,
			Vector3.new(17, 2.4, 5.8),
			Color3.fromRGB(60, 90, 150),
			CFrame.new(-10, 0, -2)
		)
		keel.Material = Enum.Material.Plastic
		hull.Material = Enum.Material.Plastic
		part(
			parent,
			Vector3.new(18.2, 0.5, 6.2),
			Color3.fromRGB(40, 90, 160),
			CFrame.new(-10, 2.3, -2)
		)
		part(parent, Vector3.new(0.5, 9, 0.5), grey(230), CFrame.new(-14, 7, -2.5)) -- mast
		local flag = part(
			parent,
			Vector3.new(2.6, 1.6, 0.2),
			Color3.fromRGB(250, 200, 60),
			CFrame.new(-12.6, 10.6, -2.5)
		)
		flag.Material = Enum.Material.Fabric
	end
	if look.night then
		-- Night: moon and stars.
		for index = 1, 26 do
			local random = Random.new(index)
			local star = sphere(
				parent,
				Vector3.new(0.5, 0.5, 0.2),
				grey(255),
				CFrame.new(random:NextNumber(-150, 150), surface + random:NextNumber(6, 60), -9.5)
			)
			star.Material = Enum.Material.Neon
		end
	else
		for index = 1, 6 do
			local random = Random.new(index * 13)
			local cloud = Instance.new("Model")
			cloud.Parent = parent
			local x, y = random:NextNumber(-150, 150), surface + random:NextNumber(18, 50)
			for puff = 0, 2 do
				block(
					cloud,
					Vector3.new(9 - puff, 4.5 - puff * 0.5, 0.6),
					grey(255),
					CFrame.new(x + puff * 4.5, y + (puff == 1 and 1.4 or 0), -9.4)
				)
			end
			table.insert(clouds, { part = cloud :: any, speed = random:NextNumber(0.4, 1.2) })
		end
	end
end

local function buildSpot(spot: number, look: Spec)
	local folder = Instance.new("Folder")
	folder.Name = "Spot"
	folder.Parent = root
	local random = Random.new(spot * 101)
	local bottom = WORLD.bottom
	local floorColor = rgb(look.floor)

	local floor =
		part(folder, Vector3.new(WIDTH, 40, 14), floorColor, CFrame.new(0, bottom - 20, -3))
	floor.Material = Enum.Material.Sand
	-- Dunes behind, in the water's color.
	for index = 1, 9 do
		local x = -150 + index * 30 + random:NextNumber(-8, 8)
		block(
			folder,
			Vector3.new(random:NextNumber(30, 50), random:NextNumber(8, 18), 2),
			floorColor:Lerp(rgb(look.deep), 0.45),
			CFrame.new(x, bottom, -7)
		)
	end
	buildStation(folder, look.station, look)

	if spot == 1 then
		for _ = 1, 16 do
			local x = random:NextNumber(-130, 130)
			rock(
				folder,
				x,
				random:NextNumber(-5, -1),
				Vector3.new(random:NextNumber(3, 8), random:NextNumber(2, 5), 3),
				grey(random:NextInteger(110, 150))
			)
		end
		for index = 1, 22 do
			local x = random:NextNumber(-130, 130)
			local green = Color3.fromRGB(
				random:NextInteger(40, 80),
				random:NextInteger(130, 170),
				random:NextInteger(50, 80)
			)
			seaweed(folder, x, random:NextNumber(-6, -2), random:NextNumber(10, 26), green, index)
		end
		for _ = 1, 10 do
			block(
				folder,
				Vector3.new(1, 0.6, 0.8),
				Color3.fromRGB(250, 190, 200),
				CFrame.new(random:NextNumber(-120, 120), bottom + 0.3, random:NextNumber(-2, 1))
			)
		end
		-- An old boot and a sunken crate.
		local boot = part(
			folder,
			Vector3.new(2.6, 1.4, 1.4),
			Color3.fromRGB(90, 60, 40),
			CFrame.new(22, bottom + 0.7, -1)
		)
		part(
			folder,
			Vector3.new(1.2, 2.4, 1.4),
			Color3.fromRGB(90, 60, 40),
			boot.CFrame * CFrame.new(-0.7, 1.2, 0)
		)
		local crate = part(
			folder,
			Vector3.new(5, 4, 4),
			Color3.fromRGB(140, 100, 60),
			CFrame.new(-40, bottom + 1.6, -4) * CFrame.Angles(0, 0, math.rad(12))
		)
		crate.Material = Enum.Material.WoodPlanks
	elseif spot == 2 then
		local colors = {
			Color3.fromRGB(250, 110, 150),
			Color3.fromRGB(250, 160, 70),
			Color3.fromRGB(160, 100, 230),
			Color3.fromRGB(80, 210, 200),
			Color3.fromRGB(250, 220, 90),
		}
		for index = 1, 20 do
			coral(
				folder,
				random,
				random:NextNumber(-130, 130),
				random:NextNumber(-6, -1),
				colors[(index % #colors) + 1]
			)
		end
		for _ = 1, 10 do
			local size = random:NextNumber(4, 8)
			local brain = block(
				folder,
				Vector3.new(size, size * 0.7, 3),
				colors[random:NextInteger(1, #colors)]:Lerp(grey(255), 0.2),
				CFrame.new(
					random:NextNumber(-130, 130),
					bottom + size * 0.25,
					random:NextNumber(-6, -2)
				)
			)
			brain.Material = Enum.Material.Pebble
		end
		for index = 1, 8 do
			seaweed(
				folder,
				random:NextNumber(-130, 130),
				random:NextNumber(-6, -2),
				random:NextNumber(8, 16),
				Color3.fromRGB(70, 180, 120),
				index
			)
		end
		for _ = 1, 8 do
			starfish(
				folder,
				random:NextNumber(-120, 120),
				random:NextNumber(-1, 1),
				colors[random:NextInteger(1, 2)]
			)
		end
	else
		for _ = 1, 12 do
			local height = random:NextNumber(14, 34)
			local spire = block(
				folder,
				Vector3.new(random:NextNumber(6, 12), height * 2, 4),
				Color3.fromRGB(50, 52, 80),
				CFrame.new(random:NextNumber(-140, 140), bottom, random:NextNumber(-7, -4))
			)
			spire.Material = Enum.Material.Slate
		end
		local glows = {
			Color3.fromRGB(90, 240, 230),
			Color3.fromRGB(190, 110, 250),
			Color3.fromRGB(120, 250, 140),
		}
		for index = 1, 14 do
			glowPlant(
				folder,
				random:NextNumber(-130, 130),
				random:NextNumber(-5, -1),
				random:NextNumber(2, 6),
				glows[(index % #glows) + 1],
				index % 4 == 0
			)
		end
		for _ = 1, 10 do
			local x = random:NextNumber(-130, 130)
			for tube = 0, 3 do
				local height = 3 + tube
				part(
					folder,
					Vector3.new(0.6, height, 0.6),
					grey(225),
					CFrame.new(x + tube * 0.8, bottom + height / 2, -2)
				)
				local tip = block(
					folder,
					Vector3.new(1, 1, 1),
					Color3.fromRGB(250, 60, 80),
					CFrame.new(x + tube * 0.8, bottom + height, -2)
				)
				tip.Material = Enum.Material.Neon
			end
		end
		-- Glowing plankton drifting around.
		for index = 1, 30 do
			local dot = sphere(folder, Vector3.new(0.6, 0.6, 0.6), glows[(index % #glows) + 1])
			dot.Material = Enum.Material.Neon
			table.insert(drifters, {
				part = dot,
				origin = Vector3.new(
					random:NextNumber(-110, 110),
					random:NextNumber(bottom + 5, -8),
					random:NextNumber(-4, -1)
				),
				phase = index * 2.1,
			})
		end
	end

	if look.rays then
		for index = 1, 7 do
			local ray = part(folder, Vector3.new(3, 60, 0.2), Color3.fromRGB(255, 255, 230))
			ray.Material = Enum.Material.Neon
			ray.Transparency = 0.95
			table.insert(rays, { part = ray, x = -120 + index * 32, phase = index * 1.7 })
		end
	end
	return folder
end

--------------------------------------------------------------------------------
-- API
--------------------------------------------------------------------------------

function Scene.init(world)
	WORLD = world
	root = Instance.new("Folder")
	root.Name = "Scene"
	root.Parent = Workspace
	buildSkyAndWater()
	buildRod()
end

-- Hides the pond while the player walks on the island, with daylight back.
function Scene.setVisible(visible: boolean)
	root.Parent = if visible then Workspace else nil
	if not visible then
		currentSpot = 0 -- the next setSpot puts the spot light back
		Lighting.ClockTime = 14
		Lighting.Brightness = 2
		Lighting.Ambient = Color3.fromRGB(110, 110, 120)
		Lighting.OutdoorAmbient = Color3.fromRGB(128, 128, 135)
	end
end

function Scene.setSpot(spot: number)
	if spot == currentSpot then
		return
	end
	currentSpot = spot
	local look = LOOKS[spot] or LOOKS[1]
	if spotFolder then
		spotFolder:Destroy()
	end
	table.clear(weeds)
	table.clear(rays)
	table.clear(drifters)
	table.clear(clouds)
	spotFolder = buildSpot(spot, look)

	skyPart.Color = rgb(look.sky)
	horizonPart.Color = rgb(look.horizon)
	sunPart.Color = if look.night
		then Color3.fromRGB(235, 235, 250)
		else Color3.fromRGB(255, 240, 180)
	sunPart.Size = if look.night then Vector3.new(6, 6, 0.5) else Vector3.new(9, 9, 0.5)
	for index, band in waterBands do
		band.Color = rgb(look.top):Lerp(rgb(look.deep), (index - 1) / (#waterBands - 1))
	end
	for _, bubble in bubbles do
		bubble.part.Transparency = if look.night then 0.7 else 0.35
	end
	Lighting.ClockTime = look.clock
	Lighting.Brightness = look.brightness
	Lighting.Ambient = rgb(look.ambient)
	Lighting.OutdoorAmbient = rgb(look.ambient)
end

function Scene.animate(clock: number, dt: number, focusX: number)
	local surface = WORLD.surface
	for _, wave in waves do
		local x = wave.Position.X
		wave.CFrame = CFrame.new(x, surface + 0.35 * math.sin(clock * 1.6 + x * 0.15), -5)
	end
	for _, weed in weeds do
		local cframe = CFrame.new(weed.base)
		for index, leaf in weed.parts do
			local sway = math.sin(clock * 1.1 + weed.phase + index * 0.6) * 0.12 * index
			cframe = cframe * CFrame.Angles(0, 0, sway)
			leaf.CFrame = cframe * CFrame.new(0, weed.segment / 2, 0)
			cframe = cframe * CFrame.new(0, weed.segment, 0)
		end
	end
	for _, ray in rays do
		local alpha = 0.95 + 0.025 * math.sin(clock * 0.7 + ray.phase)
		ray.part.Transparency = alpha
		ray.part.CFrame = CFrame.new(
			ray.x + math.sin(clock * 0.3 + ray.phase) * 4,
			surface - 28,
			-6
		) * CFrame.Angles(0, 0, math.rad(18))
	end
	local depth = surface - WORLD.bottom
	for _, bubble in bubbles do
		local travel = (clock * bubble.speed + bubble.phase * 10) % depth
		local x = focusX - 70 + (bubble.phase * 37) % 140
		bubble.part.CFrame =
			CFrame.new(x + math.sin(clock * 2 + bubble.phase) * 0.8, WORLD.bottom + travel, -1.5)
	end
	for _, drifter in drifters do
		local offset = Vector3.new(
			math.sin(clock * 0.3 + drifter.phase) * 4,
			math.sin(clock * 0.5 + drifter.phase * 1.3) * 3,
			0
		)
		drifter.part.CFrame = CFrame.new(drifter.origin + offset)
	end
	for _, cloud in clouds do
		local model = cloud.part :: any
		local pivot = model:GetPivot()
		local x = pivot.Position.X + cloud.speed * dt
		if x > 170 then
			x -= 340
		end
		model:PivotTo(CFrame.new(x, pivot.Position.Y, pivot.Position.Z))
	end
end

-- Which avatars sit on the line now; userId 0 is the robot.
local wantSeats = { bait = 0, rod = 0 }

function Scene.setSeats(baitId: number, rodId: number)
	wantSeats.bait, wantSeats.rod = baitId, rodId
end

-- Shop gear on the line: the bait's costume and the rod's line color.
local Gear = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Gear") :: any)
type CostumePiece = { part: Part, offset: CFrame, trail: number? }
local costumeId: string? = nil
local costumePieces: { CostumePiece } = {}
local lineId: string? = nil

local function rgbOf(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

-- Pieces around the swimmer's root (R15: Y toward the head, +Z its back).
local function buildCostume(id: string?)
	for _, piece in costumePieces do
		piece.part:Destroy()
	end
	table.clear(costumePieces)
	local item = id and Gear.byId[id]
	if not item then
		return
	end
	local color, accent = rgbOf(item.color), rgbOf(item.accent)
	local function add(size: Vector3, tint: Color3, offset: CFrame, trail: number?)
		local p = part(root, size, tint)
		table.insert(costumePieces, { part = p, offset = offset, trail = trail })
	end
	if id == "costume_donut" then
		-- A frosted ring around the waist, with sprinkles.
		for step = 0, 9 do
			local angle = step * math.pi * 2 / 10
			add(
				Vector3.new(1, 0.8, 0.8),
				if step % 2 == 0 then color else color:Lerp(grey(255), 0.2),
				CFrame.Angles(0, angle, 0) * CFrame.new(1.5, -0.4, 0)
			)
			if step % 3 == 0 then
				add(
					Vector3.new(0.2, 0.2, 0.5),
					accent,
					CFrame.Angles(0, angle, 0) * CFrame.new(1.5, 0.05, 0)
				)
			end
		end
	elseif id == "costume_shark" then
		-- Hood, a dorsal fin and a tail. Swimming prone, the avatar's right
		-- side (+X) faces up on screen, so the fins stand out on that side.
		add(Vector3.new(1.5, 1.3, 1.5), color, CFrame.new(0, 1.75, 0.1))
		add(Vector3.new(1.4, 0.2, 0.5), accent, CFrame.new(0, 1.25, -0.6))
		add(
			Vector3.new(1.5, 1.5, 0.3),
			color,
			CFrame.new(1, -0.2, 0) * CFrame.Angles(0, 0, math.rad(45))
		)
		add(
			Vector3.new(1.3, 1.3, 0.3),
			color,
			CFrame.new(0.5, -3.1, 0) * CFrame.Angles(0, 0, math.rad(45))
		)
		add(
			Vector3.new(1.3, 1.3, 0.3),
			color,
			CFrame.new(-0.5, -3.1, 0) * CFrame.Angles(0, 0, math.rad(45))
		)
	elseif id == "costume_worm" then
		-- A pink worm body trailing from the feet, wiggling.
		for step = 1, 6 do
			local size = 1.3 - step * 0.12
			add(
				Vector3.new(size, 0.9, size),
				if step % 2 == 0 then color else accent,
				CFrame.new(0, -2.2 - step * 0.85, 0),
				step
			)
		end
		add(Vector3.new(1.6, 1.6, 1.6), color, CFrame.new(0, 1.7, 0))
	end
end

function Scene.setGear(costume: string?, lineGear: string?)
	if costume ~= costumeId then
		costumeId = costume
		buildCostume(costume)
	end
	lineId = lineGear
end

-- The swimmer on the hook, the line from the rod tip and the fisher leaning
-- back while reeling.
function Scene.drawBait(position, swallowed: boolean, reeling: boolean, clock: number)
	useSeat("bait", wantSeats.bait, BAIT_SCALE)
	useSeat("rod", wantSeats.rod, FISHER_SCALE)

	local dx = position.x - lastBaitX
	lastBaitX = position.x
	if math.abs(dx) > 0.02 then
		baitFacing = if dx > 0 then 1 else -1
	end
	local moving = math.abs(dx) > 0.01
	local bob = math.sin(clock * 2) * 0.12
	local at = Vector3.new(position.x, position.y + bob, 1)
	local hook = at + Vector3.new(0, 0.9, 0)

	-- Bait: lying on its belly, head first, face turned toward the camera.
	local swimmer = avatars.bait
	if swimmer then
		if swallowed then
			swimmer.model:PivotTo(CFrame.new(0, -1000, 0))
			for _, piece in costumePieces do
				piece.part.CFrame = CFrame.new(0, -1000, 0)
			end
		else
			local up = Vector3.new(baitFacing, 0, 0)
			local back = -Vector3.new(0, -0.5, 0.87).Unit
			local right = up:Cross(back)
			swimmer.model:PivotTo(CFrame.fromMatrix(at, right, up, back))
			local kick = math.sin(clock * (if moving then 12 else 3))
				* (if moving then 0.6 else 0.15)
			local stroke = math.sin(clock * (if moving then 6 else 1.5)) * 0.25
			pose(swimmer, {
				RightHip = CFrame.Angles(kick, 0, 0),
				LeftHip = CFrame.Angles(-kick, 0, 0),
				RightShoulder = CFrame.Angles(math.rad(165) + stroke, 0, 0),
				LeftShoulder = CFrame.Angles(math.rad(165) - stroke, 0, 0),
			})
			hook = (swimmer.root.CFrame * CFrame.new(0, 0, 0.9)).Position
			for _, piece in costumePieces do
				local wiggle = if piece.trail
					then CFrame.new(math.sin(clock * 6 - piece.trail) * 0.25 * piece.trail, 0, 0)
					else CFrame.new()
				piece.part.CFrame = swimmer.root.CFrame * wiggle * piece.offset
			end
		end
	end

	-- Fisher: standing on the deck, rod in both hands.
	local fisher = avatars.rod
	local hand = Vector3.new(-4.5, 6, 0.6)
	if fisher then
		local lean = if reeling then math.rad(14) else math.sin(clock * 0.8) * math.rad(2)
		local feet = FISHER_AT + Vector3.new(0, fisher.feet, 0)
		fisher.model:PivotTo(CFrame.lookAt(feet, feet + FISHER_LOOK) * CFrame.Angles(lean, 0, 0))
		pose(fisher, {
			RightShoulder = CFrame.Angles(math.rad(if reeling then 75 else 60), 0, 0),
			LeftShoulder = CFrame.Angles(math.rad(if reeling then 70 else 50), 0, math.rad(-20)),
		})
		local rightHand = fisher.model:FindFirstChild("RightHand") :: BasePart?
		if rightHand then
			hand = rightHand.Position
		end
	end
	local tip = Vector3.new(WORLD.anchorX, WORLD.anchorY, 0.6)
	rod.Size = Vector3.new(0.3, 0.3, (tip - hand).Magnitude + 0.6)
	rod.CFrame = CFrame.lookAt((hand + tip) / 2, tip)
	reel.CFrame = CFrame.lookAt(hand, tip)
		* CFrame.new(0, -0.4, -0.6)
		* CFrame.Angles(0, math.rad(90), 0)

	local distance = (hook - tip).Magnitude
	line.Size = Vector3.new(0.1, 0.1, math.max(distance, 0.1))
	line.CFrame = CFrame.lookAt((tip + hook) / 2, hook, Vector3.zAxis)
	local lineItem = lineId and Gear.byId[lineId]
	line.Color = if lineId == "line_rainbow"
		then Color3.fromHSV((clock * 0.25) % 1, 0.75, 1)
		elseif lineItem then rgbOf(lineItem.color)
		else grey(245)
	line.Material = if lineItem then Enum.Material.Neon else Enum.Material.Plastic
	line.Size =
		Vector3.new(if lineItem then 0.16 else 0.1, if lineItem then 0.16 else 0.1, line.Size.Z)
end

return Scene
