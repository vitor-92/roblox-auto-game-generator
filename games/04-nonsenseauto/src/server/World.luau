-- Builds the map at runtime so all of it lives in the repo.
-- Text on signs and boards is rendered by the client (localized); the server only sets attributes.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage.Shared.Layout)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)

local World = {}

export type PlotRefs = {
	index: number,
	model: Model,
	cframe: CFrame,
	pedestals: { BasePart },
	vault: BasePart,
	spawn: CFrame,
}

World.plots = {} :: { PlotRefs }
World.map = nil :: Folder?

local PLOT_COLORS = {
	Color3.fromRGB(255, 170, 190),
	Color3.fromRGB(170, 220, 255),
	Color3.fromRGB(190, 255, 170),
	Color3.fromRGB(255, 230, 150),
	Color3.fromRGB(220, 180, 255),
	Color3.fromRGB(255, 200, 150),
	Color3.fromRGB(160, 240, 220),
	Color3.fromRGB(240, 240, 240),
}

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function cylinder(
	parent: Instance,
	name: string,
	height: number,
	diameter: number,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = block(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		cframe * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function setupLighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.5
	Lighting.GlobalShadows = true
	Lighting.Ambient = Color3.fromRGB(90, 90, 110)
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 160)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6

	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.25
		atmosphere.Haze = 1
		atmosphere.Color = Color3.fromRGB(200, 220, 255)
		atmosphere.Decay = Color3.fromRGB(255, 200, 230)
		atmosphere.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.6
		bloom.Size = 30
		bloom.Threshold = 1.6
		bloom.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Saturation = 0.15
		cc.Contrast = 0.05
		cc.Parent = Lighting
	end
end

local function buildBelt(map: Folder)
	local belt = Instance.new("Model")
	belt.Name = "Belt"
	local length = (Layout.BELT_END - Layout.BELT_START).Magnitude + 10
	local center = (Layout.BELT_START + Layout.BELT_END) / 2
	block(
		belt,
		"Surface",
		Vector3.new(length, 1, Layout.BELT_WIDTH),
		CFrame.new(center.X, 0.5, center.Z),
		Color3.fromRGB(45, 45, 55),
		Enum.Material.Metal
	)
	for _, side in { -1, 1 } do
		local rail = block(
			belt,
			"Rail",
			Vector3.new(length, 0.6, 0.6),
			CFrame.new(center.X, 1.3, side * (Layout.BELT_WIDTH / 2 + 0.3)),
			Color3.fromRGB(255, 220, 40),
			Enum.Material.Neon
		)
		rail.CanCollide = false
	end
	-- Chevron stripes (animated by the client).
	local stripes = Instance.new("Folder")
	stripes.Name = "Stripes"
	stripes.Parent = belt
	for x = -150, 150, 10 do
		local stripe = block(
			stripes,
			"Stripe",
			Vector3.new(1.2, 0.05, Layout.BELT_WIDTH - 2),
			CFrame.new(x, 1.03, 0),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.Neon
		)
		stripe.Transparency = 0.7
		stripe.CanCollide = false
		stripe.CanQuery = false
	end

	-- Arches with the belt name at both ends (text by client).
	for i, x in { Layout.BELT_START.X - 4, Layout.BELT_END.X + 4 } do
		for _, side in { -1, 1 } do
			block(
				belt,
				"ArchPost",
				Vector3.new(2, 16, 2),
				CFrame.new(x, 8, side * (Layout.BELT_WIDTH / 2 + 2)),
				Color3.fromRGB(255, 80, 120)
			)
		end
		local sign = block(
			belt,
			"BeltSign",
			Vector3.new(2, 5, Layout.BELT_WIDTH + 6),
			CFrame.new(x, 16, 0),
			Color3.fromRGB(30, 30, 40)
		)
		sign:SetAttribute("SignKind", "Belt")
		sign:SetAttribute("Face", if i == 1 then "Left" else "Right")
	end
	belt.Parent = map
end

local function buildPlot(map: Folder, index: number): PlotRefs
	local cframe = Layout.plotCFrame(index)
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	model:SetAttribute("PlotIndex", index)

	local color = PLOT_COLORS[index]
	local size = Layout.PLOT_SIZE
	block(model, "Floor", Vector3.new(size, 0.6, size), cframe * CFrame.new(0, 0.3, 0), color)
	-- Low border, open towards the belt.
	local border = color:Lerp(Color3.new(0, 0, 0), 0.3)
	block(model, "Border", Vector3.new(size, 1.5, 1), cframe * CFrame.new(0, 0.75, size / 2), border)
	for _, side in { -1, 1 } do
		block(model, "Border", Vector3.new(1, 1.5, size), cframe * CFrame.new(side * size / 2, 0.75, 0), border)
	end

	local pedestals = {}
	for slot = 1, EconomyConfig.MAX_PEDESTALS do
		local offset = Layout.pedestalOffset(slot)
		local pedestal =
			cylinder(model, "Pedestal", 1, 4.5, cframe * offset * CFrame.new(0, 1.1, 0), Color3.fromRGB(250, 250, 250))
		pedestal:SetAttribute("Slot", slot)
		pedestal.Transparency = 1
		pedestal.CanCollide = false
		pedestals[slot] = pedestal
	end

	local vault = block(
		model,
		"Vault",
		Vector3.new(7, 4, 5),
		cframe * Layout.VAULT_OFFSET * CFrame.new(0, 2.6, 0),
		Color3.fromRGB(255, 200, 40),
		Enum.Material.Foil
	)
	vault:SetAttribute("Kind", "Vault")
	local pad = block(
		model,
		"VaultPad",
		Vector3.new(9, 0.3, 4),
		cframe * Layout.VAULT_OFFSET * CFrame.new(0, 0.75, -4),
		Color3.fromRGB(90, 255, 120),
		Enum.Material.Neon
	)
	pad:SetAttribute("Kind", "VaultPad")

	local post = block(
		model,
		"SignPost",
		Vector3.new(1, 8, 1),
		cframe * Layout.SIGN_OFFSET * CFrame.new(0, 4, 0),
		Color3.fromRGB(120, 80, 50)
	)
	post.CanCollide = false
	local sign = block(
		model,
		"Sign",
		Vector3.new(14, 4, 0.6),
		cframe * Layout.SIGN_OFFSET * CFrame.new(0, 9, 0),
		Color3.fromRGB(30, 30, 40)
	)
	sign:SetAttribute("SignKind", "Plot")

	local spawnPad = block(
		model,
		"SpawnPad",
		Vector3.new(8, 0.2, 8),
		cframe * Layout.SPAWN_OFFSET * CFrame.new(0, -2.3, 0),
		color:Lerp(Color3.new(1, 1, 1), 0.5),
		Enum.Material.Neon
	)
	spawnPad.CanCollide = false

	model.Parent = map
	return {
		index = index,
		model = model,
		cframe = cframe,
		pedestals = pedestals,
		vault = vault,
		spawn = cframe * Layout.SPAWN_OFFSET,
	}
end

local function buildPlaza(map: Folder)
	local plaza = Instance.new("Model")
	plaza.Name = "Plaza"
	local c = Layout.PLAZA_CENTER
	block(
		plaza,
		"Floor",
		Vector3.new(Layout.PLAZA_SIZE.X, 0.6, Layout.PLAZA_SIZE.Y),
		CFrame.new(c.X, 0.3, c.Z),
		Color3.fromRGB(230, 225, 215),
		Enum.Material.Pavement
	)

	-- Rebirth altar.
	local altarBase = cylinder(
		plaza,
		"AltarBase",
		3,
		14,
		CFrame.new(c.X + 10, 1.5, c.Z),
		Color3.fromRGB(60, 40, 90),
		Enum.Material.Slate
	)
	local altarTop = cylinder(
		plaza,
		"AltarTop",
		0.6,
		10,
		CFrame.new(c.X + 10, 3.3, c.Z),
		Color3.fromRGB(200, 90, 255),
		Enum.Material.Neon
	)
	altarTop.CanCollide = false
	local orb = block(
		plaza,
		"AltarOrb",
		Vector3.new(4, 4, 4),
		CFrame.new(c.X + 10, 8, c.Z),
		Color3.fromRGB(230, 150, 255),
		Enum.Material.Neon
	)
	orb.Shape = Enum.PartType.Ball
	orb.CanCollide = false
	orb:SetAttribute("SignKind", "Altar")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RebirthPrompt"
	prompt:SetAttribute("PromptKind", "Rebirth")
	prompt.ActionText = "Rebirth"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = altarBase

	-- Leaderboards.
	for i, kind in { "TopEarned", "TopRebirths" } do
		local z = if i == 1 then -30 else 30
		local board = block(
			plaza,
			"Leaderboard",
			Vector3.new(1, 22, 18),
			CFrame.new(c.X + 28, 12, c.Z + z),
			Color3.fromRGB(25, 25, 35)
		)
		board:SetAttribute("SignKind", "Leaderboard")
		board:SetAttribute("Board", kind)
		for _, side in { -1, 1 } do
			block(
				plaza,
				"BoardLeg",
				Vector3.new(1, 2, 1),
				CFrame.new(c.X + 28, 1, c.Z + z + side * 8),
				Color3.fromRGB(25, 25, 35)
			)
		end
	end

	-- Neutral spawn in the plaza (used before a plot is assigned).
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(c.X - 15, 0.5, c.Z)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(120, 220, 255)
	spawn.Material = Enum.Material.Neon
	spawn.Parent = plaza

	plaza.Parent = map
end

function World.build()
	setupLighting()

	-- Template leftovers: move any other spawn out of the belt's way.
	for _, child in Workspace:GetChildren() do
		if child:IsA("SpawnLocation") then
			child:Destroy()
		end
	end
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Color = Color3.fromRGB(110, 200, 90)
		baseplate.Material = Enum.Material.Grass
	end

	local map = Instance.new("Folder")
	map.Name = "Map"
	buildBelt(map)
	for index = 1, Layout.PLOT_COUNT do
		World.plots[index] = buildPlot(map, index)
	end
	buildPlaza(map)
	map.Parent = Workspace
	World.map = map

	local charactersFolder = Instance.new("Folder")
	charactersFolder.Name = "Brainrots"
	charactersFolder.Parent = Workspace
end

return World
