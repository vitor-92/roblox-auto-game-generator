-- Everything around the fish: sky, water, sea floor and the props of each
-- spot (pier, reef, abyss), the fisher on the pier or boat, the line and the
-- bait (the swimmer). Built from simple parts; only looks, no rules. Main
-- calls setSpot when the spot changes, animate every frame and drawBait with
-- the bait position.

local Lighting = game:GetService("Lighting")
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
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.Color = color
	p.CFrame = cframe or CFrame.new()
	p.Parent = parent
	return p
end

local function ball(parent: Instance, size: Vector3, color: Color3, cframe: CFrame?): Part
	local p = part(parent, size, color, cframe)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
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

-- Fisher and bait are drawn every frame from offsets around a base CFrame.
type Rig = { { part: Part, offset: CFrame } }

local fisher: Rig = {}
local bait: Rig = {}
local flippers: { { part: Part, offset: CFrame, side: number } } = {}
local ring: Part
local line: Part
local baitFacing = 1
local FISHER_AT = Vector3.new(-6, 6.2, 0)
local rodTipLocal: Vector3 -- rod tip around the fisher, at the line anchor
local lastBaitX = 0

local function rig(list: Rig, p: Part, offset: CFrame): Part
	table.insert(list, { part = p, offset = offset })
	return p
end

local function buildFisher()
	local skin = Color3.fromRGB(250, 205, 160)
	rig(
		fisher,
		part(root, Vector3.new(0.8, 2.4, 0.9), Color3.fromRGB(50, 60, 90)),
		CFrame.new(-0.5, -2.6, 0)
	)
	rig(
		fisher,
		part(root, Vector3.new(0.8, 2.4, 0.9), Color3.fromRGB(50, 60, 90)),
		CFrame.new(0.5, -2.6, 0)
	)
	rig(
		fisher,
		ball(root, Vector3.new(2.4, 3.2, 1.8), Color3.fromRGB(240, 130, 50)),
		CFrame.new(0, 0, 0)
	)
	-- Vest straps.
	rig(
		fisher,
		part(root, Vector3.new(0.3, 2.8, 1.85), Color3.fromRGB(240, 220, 90)),
		CFrame.new(-0.5, 0.1, 0)
	)
	rig(
		fisher,
		part(root, Vector3.new(0.3, 2.8, 1.85), Color3.fromRGB(240, 220, 90)),
		CFrame.new(0.5, 0.1, 0)
	)
	rig(fisher, ball(root, Vector3.new(1.9, 1.9, 1.9), skin), CFrame.new(0, 2.3, 0))
	rig(fisher, ball(root, Vector3.new(0.25, 0.25, 0.2), grey(20)), CFrame.new(0.45, 2.45, 0.8))
	-- Cap with a visor.
	rig(
		fisher,
		ball(root, Vector3.new(2, 1.1, 2), Color3.fromRGB(220, 50, 50)),
		CFrame.new(0, 3, 0)
	)
	rig(
		fisher,
		part(root, Vector3.new(1.3, 0.2, 1.4), Color3.fromRGB(200, 40, 40)),
		CFrame.new(1, 2.85, 0)
	)
	-- Arms reaching for the rod.
	rig(
		fisher,
		part(root, Vector3.new(2, 0.6, 0.6), Color3.fromRGB(240, 130, 50)),
		CFrame.new(1, 0.3, 0.6) * CFrame.Angles(0, 0, math.rad(20))
	)
	rig(fisher, ball(root, Vector3.new(0.7, 0.7, 0.7), skin), CFrame.new(1.9, 0.65, 0.6))
	-- Rod with a reel.
	local rodStart = Vector3.new(1.9, 0.6, 0.6)
	local rodTip = rodTipLocal
	rig(
		fisher,
		part(
			root,
			Vector3.new(0.3, 0.3, (rodTip - rodStart).Magnitude + 1),
			Color3.fromRGB(60, 40, 30)
		),
		CFrame.lookAt((rodStart + rodTip) / 2, rodTip, Vector3.zAxis)
	)
	rig(fisher, cylinder(root, Vector3.new(0.4, 0.9, 0.9), grey(200)), CFrame.new(1.6, 0.2, 0.9))
end

local function buildBait()
	local skin = Color3.fromRGB(250, 205, 160)
	local suit = Color3.fromRGB(40, 120, 220)
	rig(bait, ball(root, Vector3.new(2.6, 1.5, 1.5), suit), CFrame.new(-0.9, -0.1, 0))
	rig(bait, ball(root, Vector3.new(1.9, 1.9, 1.9), skin), CFrame.new(0.7, 0.35, 0))
	-- Diving mask and snorkel.
	local mask = rig(
		bait,
		ball(root, Vector3.new(0.9, 0.85, 1.6), Color3.fromRGB(150, 230, 255)),
		CFrame.new(1.4, 0.55, 0)
	)
	mask.Material = Enum.Material.Glass
	mask.Transparency = 0.2
	rig(bait, part(root, Vector3.new(0.25, 0.3, 2), grey(30)), CFrame.new(0.9, 0.55, 0))
	rig(
		bait,
		part(root, Vector3.new(0.35, 1.8, 0.35), Color3.fromRGB(250, 210, 40)),
		CFrame.new(0.3, 1.5, 0.6)
	)
	rig(
		bait,
		part(root, Vector3.new(0.6, 0.35, 0.35), Color3.fromRGB(250, 210, 40)),
		CFrame.new(0.5, 2.35, 0.6)
	)
	-- Arm forward.
	rig(
		bait,
		ball(root, Vector3.new(1.5, 0.5, 0.5), suit),
		CFrame.new(0.4, -0.6, 0.5) * CFrame.Angles(0, 0, math.rad(-20))
	)
	-- Legs and flippers that kick.
	for _, side in { -1, 1 } do
		rig(
			bait,
			ball(root, Vector3.new(1.6, 0.55, 0.55), suit),
			CFrame.new(-2.2, -0.2 + side * 0.25, side * 0.3)
		)
		local flipper = part(root, Vector3.new(1.2, 0.15, 0.8), Color3.fromRGB(250, 210, 40))
		table.insert(flippers, {
			part = flipper,
			offset = CFrame.new(-3.2, -0.2 + side * 0.25, side * 0.3),
			side = side,
		})
	end
	-- The float ring that makes it bait.
	ring = cylinder(root, Vector3.new(0.7, 3.2, 3.2), Color3.fromRGB(240, 70, 60))
	table.insert(
		bait,
		{ part = ring, offset = CFrame.new(-0.9, -0.1, 0) * CFrame.Angles(0, 0, math.rad(90)) }
	)
	line = part(root, Vector3.new(0.1, 0.1, 1), grey(245))
	line.Transparency = 0.15
end

local function buildSkyAndWater()
	local surface, bottom = WORLD.surface, WORLD.bottom
	skyPart = part(root, Vector3.new(WIDTH, 70, 1), grey(200), CFrame.new(0, surface + 35, -10))
	horizonPart = part(root, Vector3.new(WIDTH, 8, 1), grey(220), CFrame.new(0, surface + 4, -9.8))
	horizonPart.Transparency = 0.4
	sunPart = ball(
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
		local wave = ball(root, Vector3.new(9, 1.2, 1.5), grey(245), CFrame.new(x, surface, -5))
		wave.Transparency = 0.25
		table.insert(waves, wave)
	end
	-- Bubbles drifting up.
	local random = Random.new(7)
	for index = 1, 22 do
		local size = random:NextNumber(0.3, 0.8)
		local bubble = ball(root, Vector3.new(size, size, size), Color3.fromRGB(220, 245, 255))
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
		local leaf = ball(parent, Vector3.new(1.2, height / segments + 0.8, 0.5), color)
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
	local r = ball(parent, size, color, CFrame.new(x, WORLD.bottom + size.Y * 0.3, z))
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
		ball(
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
		ball(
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
	stalk.Material = Enum.Material.SmoothPlastic
	local cap =
		ball(parent, Vector3.new(2.6, 1.3, 2.6), color, CFrame.new(x, WORLD.bottom + height, z))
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
		ball(
			parent,
			Vector3.new(60, 10, 1),
			Color3.fromRGB(110, 160, 110),
			CFrame.new(-70, surface + 1, -9.6)
		)
		ball(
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
		local keel = ball(
			parent,
			Vector3.new(17, 2.4, 5.8),
			Color3.fromRGB(60, 90, 150),
			CFrame.new(-10, 0, -2)
		)
		keel.Material = Enum.Material.SmoothPlastic
		hull.Material = Enum.Material.SmoothPlastic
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
			local star = ball(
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
				ball(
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
		ball(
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
			ball(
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
			local brain = ball(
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
			local spire = ball(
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
				local tip = ball(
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
			local dot = ball(folder, Vector3.new(0.6, 0.6, 0.6), glows[(index % #glows) + 1])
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
	rodTipLocal = Vector3.new(WORLD.anchorX, WORLD.anchorY, 0.6) - FISHER_AT
	root = Instance.new("Folder")
	root.Name = "Scene"
	root.Parent = Workspace
	buildSkyAndWater()
	buildFisher()
	buildBait()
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

-- The swimmer on the hook, the line from the rod tip and the fisher leaning
-- back while reeling.
function Scene.drawBait(position, swallowed: boolean, reeling: boolean, clock: number)
	local dx = position.x - lastBaitX
	lastBaitX = position.x
	if math.abs(dx) > 0.02 then
		baitFacing = if dx > 0 then 1 else -1
	end
	local moving = math.abs(dx) > 0.01
	local turn = if baitFacing > 0 then CFrame.new() else CFrame.Angles(0, math.pi, 0)
	local bob = math.sin(clock * 2) * 0.12
	local origin = CFrame.new(position.x, position.y + bob, 1) * turn
	local transparency = if swallowed then 1 else 0
	for _, piece in bait do
		piece.part.CFrame = origin * piece.offset
		if piece.part.Material ~= Enum.Material.Glass then
			piece.part.Transparency = transparency
		else
			piece.part.Transparency = if swallowed then 1 else 0.2
		end
	end
	local kick = math.sin(clock * (if moving then 12 else 3)) * (if moving then 0.5 else 0.15)
	for _, flipper in flippers do
		flipper.part.Transparency = transparency
		flipper.part.CFrame = origin
			* flipper.offset
			* CFrame.new(0.6, 0, 0)
			* CFrame.Angles(0, 0, kick * flipper.side)
			* CFrame.new(-0.6, 0, 0)
	end

	local lean = if reeling then math.rad(-14) else math.sin(clock * 0.8) * math.rad(2)
	local fisherBase = CFrame.new(FISHER_AT) * CFrame.Angles(0, 0, lean)
	for _, piece in fisher do
		piece.part.CFrame = fisherBase * piece.offset
	end
	local tipWorld = fisherBase * rodTipLocal
	local hook = (origin * CFrame.new(-0.9, 1.2, 0)).Position
	local distance = (hook - tipWorld).Magnitude
	line.Size = Vector3.new(0.1, 0.1, math.max(distance, 0.1))
	line.CFrame = CFrame.lookAt((tipWorld + hook) / 2, hook, Vector3.zAxis)
end

return Scene
