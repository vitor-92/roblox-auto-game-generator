-- The 3D lobby: an island in real Roblox water with a wooden dock whose end
-- has one glowing fishing spot per Fishing.SPOTS entry. Players walk around
-- with their own character; a spot's ProximityPrompt starts fishing there
-- (Main decides whether the spot is open). While fishing, the character is
-- parked on its spot, anchored, so everyone on the island sees who is
-- fishing where. Far from the side-view pond, which only exists on clients.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Fishing = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Fishing"))

local Lobby = {}

Lobby.CENTER = Vector3.new(0, 0, 600) -- water surface level is y = 0
local DECK_Y = 2.5 -- deck center; top at 3
local DOCK_END_Z = Lobby.CENTER.Z - 80

-- Spot pads along the end of the dock: x offset and color.
Lobby.PADS = {
	{ x = -22, color = Color3.fromRGB(110, 200, 255) },
	{ x = 0, color = Color3.fromRGB(255, 120, 170) },
	{ x = 22, color = Color3.fromRGB(170, 110, 255) },
}

local folder: Folder

local function part(size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

-- Where a fishing character stands on spot i, facing the sea.
-- slot 2 is the buddy, standing beside the first fisher.
function Lobby.standAt(spot: number, slot: number?): CFrame
	local pad = Lobby.PADS[spot] or Lobby.PADS[1]
	local side = if slot == 2 then 3 else -1
	local position = Vector3.new(Lobby.CENTER.X + pad.x + side, DECK_Y + 3.6, DOCK_END_Z - 2)
	return CFrame.lookAt(position, position + Vector3.new(0, 0, -1))
end

local function palm(x: number, z: number)
	local trunk = Color3.fromRGB(140, 100, 60)
	for index = 0, 5 do
		part(
			Vector3.new(1.6, 2.2, 1.6),
			CFrame.new(x + index * 0.25, 4 + index * 2, z) * CFrame.Angles(0, 0, math.rad(-5)),
			trunk,
			Enum.Material.Wood
		)
	end
	local top = Vector3.new(x + 1.5, 16, z)
	for leaf = 0, 4 do
		local angle = leaf * math.pi * 2 / 5
		part(
			Vector3.new(7, 0.6, 2.2),
			CFrame.new(top) * CFrame.Angles(0, angle, math.rad(-20)) * CFrame.new(3.2, 0, 0),
			Color3.fromRGB(60, 170, 70),
			Enum.Material.Grass
		)
	end
end

-- onFish(player, spot) runs when someone uses a spot's prompt.
function Lobby.build(spotNames: { string }, onFish: (Player, number) -> ())
	folder = Instance.new("Folder")
	folder.Name = "Lobby"
	folder.Parent = Workspace
	local c = Lobby.CENTER
	local terrain = Workspace.Terrain

	-- Sea and island.
	terrain:FillBlock(CFrame.new(c.X, -8, c.Z), Vector3.new(480, 16, 480), Enum.Material.Water)
	terrain:FillBlock(CFrame.new(c.X, -20, c.Z), Vector3.new(480, 8, 480), Enum.Material.Sand)
	terrain:FillBlock(CFrame.new(c.X, -2, c.Z + 50), Vector3.new(140, 8, 90), Enum.Material.Sand)
	terrain:FillBlock(CFrame.new(c.X, 1, c.Z + 62), Vector3.new(90, 4, 50), Enum.Material.Grass)

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(c.X, 3.5, c.Z + 40)
	spawn.Color = Color3.fromRGB(245, 205, 48)
	spawn.Material = Enum.Material.Plastic
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = folder

	-- Dock from the beach to the spots.
	local wood = Color3.fromRGB(150, 105, 70)
	local dockLength = c.Z + 12 - DOCK_END_Z
	part(
		Vector3.new(12, 1, dockLength),
		CFrame.new(c.X, DECK_Y, DOCK_END_Z + dockLength / 2),
		wood,
		Enum.Material.WoodPlanks
	)
	part(
		Vector3.new(70, 1, 14),
		CFrame.new(c.X, DECK_Y, DOCK_END_Z),
		wood,
		Enum.Material.WoodPlanks
	)
	for z = DOCK_END_Z, c.Z, 12 do
		for _, x in { -6, 6 } do
			part(
				Vector3.new(1.2, 14, 1.2),
				CFrame.new(c.X + x, -5, z),
				Color3.fromRGB(105, 75, 50),
				Enum.Material.Wood
			)
		end
	end
	for _, x in { -35, 35 } do
		part(
			Vector3.new(1.2, 14, 1.2),
			CFrame.new(c.X + x, -5, DOCK_END_Z - 6),
			Color3.fromRGB(105, 75, 50),
			Enum.Material.Wood
		)
	end

	palm(c.X - 40, c.Z + 60)
	palm(c.X + 42, c.Z + 55)
	palm(c.X - 52, c.Z + 82)

	-- Spots: a glowing disc, a sign and a prompt.
	for index, pad in Lobby.PADS do
		local name = spotNames[index] or ("Spot " .. index)
		local disc = part(
			Vector3.new(0.3, 9, 9),
			CFrame.new(c.X + pad.x, DECK_Y + 0.6, DOCK_END_Z - 2)
				* CFrame.Angles(0, 0, math.rad(90)),
			pad.color,
			Enum.Material.Neon
		)
		disc.Shape = Enum.PartType.Cylinder
		disc.CanCollide = false
		disc:SetAttribute("Spot", index)
		disc.Name = "Spot" .. index

		local post = part(
			Vector3.new(0.6, 7, 0.6),
			CFrame.new(c.X + pad.x - 5, DECK_Y + 4, DOCK_END_Z + 3),
			Color3.fromRGB(105, 75, 50),
			Enum.Material.Wood
		)
		local board = part(
			Vector3.new(8, 2.6, 0.4),
			post.CFrame * CFrame.new(0, 3, 0.5),
			wood,
			Enum.Material.WoodPlanks
		)
		local sign = Instance.new("SurfaceGui")
		sign.Face = Enum.NormalId.Back
		sign.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sign.PixelsPerStud = 40
		sign.Parent = board
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0
		label.Text = name
		label.Name = "Name"
		label.Parent = sign

		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Fish"
		prompt.ObjectText = name
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.Parent = disc
		prompt.Triggered:Connect(function(player)
			onFish(player, index)
		end)
	end
end

-- The aquarium hall: a building on the island with one glass tank per
-- player in the server, holding blocky copies of the fish on display. A
-- tank's prompt opens the owner's tank on screen (visits and likes).
-- Clients swim the fish (models tagged "TankFish", see Main).
local TANKS = 8
local HALL_Z = Lobby.CENTER.Z + 76
local GROUND_Y = 4.6 -- above the grass (terrain voxels and blades reach about 4.5)
local tankOwners: { [number]: Player? } = {}
local tankOf: { [Player]: number } = {}
local tankParts: {
	[number]: {
		glass: BasePart,
		plate: BasePart,
		label: TextLabel,
		fish: Folder,
		prompt: ProximityPrompt,
	},
} =
	{}
local tankSignature: { [Player]: string } = {}
local onVisit: ((Player, Player) -> ())? = nil

local function tankCenter(index: number): Vector3
	return Vector3.new(Lobby.CENTER.X - 26.25 + (index - 1) * 7.5, GROUND_Y + 5, HALL_Z + 6)
end

function Lobby.buildHall(visit: (visitor: Player, owner: Player) -> ())
	onVisit = visit
	local c = Lobby.CENTER
	local wall = Color3.fromRGB(240, 235, 220)
	local roof = Color3.fromRGB(40, 140, 200)
	part(
		Vector3.new(64, 1, 24),
		CFrame.new(c.X, GROUND_Y + 1, HALL_Z),
		Color3.fromRGB(200, 170, 120),
		Enum.Material.WoodPlanks
	)
	part(
		Vector3.new(64, 14, 1),
		CFrame.new(c.X, GROUND_Y + 7, HALL_Z + 12),
		wall,
		Enum.Material.Brick
	)
	for _, x in { -32, 32 } do
		part(
			Vector3.new(1, 14, 24),
			CFrame.new(c.X + x, GROUND_Y + 7, HALL_Z),
			wall,
			Enum.Material.Brick
		)
	end
	part(Vector3.new(66, 1.4, 26), CFrame.new(c.X, GROUND_Y + 14.5, HALL_Z), roof)
	-- Front beam with the name.
	local beam = part(Vector3.new(64, 3, 1), CFrame.new(c.X, GROUND_Y + 12.5, HALL_Z - 12), roof)
	local sign = Instance.new("SurfaceGui")
	sign.Face = Enum.NormalId.Front
	sign.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sign.PixelsPerStud = 30
	sign.Parent = beam
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.fromScale(1, 1)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0
	title.Text = "🐠 AQUARIUMS 🐠"
	title.Name = "Title"
	title.Parent = sign

	for index = 1, TANKS do
		local center = tankCenter(index)
		part(
			Vector3.new(6.6, 3, 4.6),
			CFrame.new(center - Vector3.new(0, 3.6, 0)),
			Color3.fromRGB(110, 80, 55),
			Enum.Material.Wood
		)
		local water = part(
			Vector3.new(6.4, 4.2, 4.4),
			CFrame.new(center),
			Color3.fromRGB(60, 160, 220),
			Enum.Material.Glass
		)
		water.Transparency = 0.55
		water.CanCollide = false
		part(
			Vector3.new(6.6, 0.4, 4.6),
			CFrame.new(center + Vector3.new(0, 2.3, 0)),
			Color3.fromRGB(60, 60, 70)
		)
		part(
			Vector3.new(6.2, 0.4, 4.2),
			CFrame.new(center - Vector3.new(0, 1.9, 0)),
			Color3.fromRGB(225, 205, 150),
			Enum.Material.Sand
		)
		local plate = part(
			Vector3.new(6.4, 1.4, 0.2),
			CFrame.new(center + Vector3.new(0, -2.9, -2.4)),
			Color3.fromRGB(40, 40, 50)
		)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.Parent = plate
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Text = ""
		label.Parent = gui
		local fish = Instance.new("Folder")
		fish.Name = "Tank" .. index
		fish.Parent = folder
		local prompt = Instance.new("ProximityPrompt")
		prompt:SetAttribute("Kind", "visit")
		prompt.ActionText = "Visit"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = water
		prompt.Triggered:Connect(function(visitor)
			local owner = tankOwners[index]
			if owner and onVisit then
				onVisit(visitor, owner)
			end
		end)
		tankParts[index] =
			{ glass = water, plate = plate, label = label, fish = fish, prompt = prompt }
	end
end

local function clearTank(index: number)
	local tank = tankParts[index]
	if tank then
		tank.fish:ClearAllChildren()
		tank.label.Text = ""
		tank.plate.Color = Color3.fromRGB(40, 40, 50)
		tank.prompt.Enabled = false
	end
end

function Lobby.assignTank(player: Player)
	if tankOf[player] then
		return
	end
	for index = 1, TANKS do
		if not tankOwners[index] then
			tankOwners[index] = player
			tankOf[player] = index
			return
		end
	end
end

function Lobby.releaseTank(player: Player)
	local index = tankOf[player]
	if index then
		tankOwners[index] = nil
		tankOf[player] = nil
		tankSignature[player] = nil
		clearTank(index)
	end
end

local function fishModel(parent: Instance, home: CFrame, look, index: number)
	local model = Instance.new("Model")
	model.Name = "Fish"
	local length = 1.5 * (look.stretch or 1) * (if look.giant then 1.3 else 1)
	local body = Instance.new("Part")
	body.Size = Vector3.new(length, 0.9, 0.5)
	body.Color = look.color
	body.Material = if look.shiny then Enum.Material.Neon else Enum.Material.Plastic
	local tail = Instance.new("Part")
	tail.Size = Vector3.new(0.45, 0.75, 0.14)
	tail.Color = look.fin
	tail.CFrame = CFrame.new(-length / 2 - 0.2, 0, 0)
	local eye = Instance.new("Part")
	eye.Size = Vector3.new(0.14, 0.14, 0.5)
	eye.Color = Color3.fromRGB(15, 15, 15)
	eye.CFrame = CFrame.new(length * 0.3, 0.12, 0)
	for _, piece in { body, tail, eye } do
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanQuery = false
		piece.CastShadow = false
		piece.TopSurface = Enum.SurfaceType.Smooth
		piece.BottomSurface = Enum.SurfaceType.Smooth
		piece.Parent = model
	end
	model.PrimaryPart = body
	model:PivotTo(home)
	model:SetAttribute("Home", home)
	model:SetAttribute("Phase", index * 1.9)
	model:AddTag("TankFish")
	model.Parent = parent
end

-- Shows a player's tank: their name, beauty and likes, and up to 6 fish.
-- looks: { { color, fin, stretch, giant, shiny } } from Main.
function Lobby.showTank(
	player: Player,
	name: string,
	beauty: number,
	likes: number,
	looks,
	frame: Color3?
)
	local index = tankOf[player]
	local tank = index and tankParts[index]
	if not tank then
		return
	end
	local parts = { name, tostring(beauty), tostring(likes), tostring(frame) }
	for _, look in looks do
		table.insert(parts, look.key)
	end
	local signature = table.concat(parts, "|")
	if tankSignature[player] == signature then
		return
	end
	tankSignature[player] = signature
	tank.label.Text = string.format("%s  ⭐%d  ❤️%d", name, beauty, likes)
	tank.plate.Color = frame or Color3.fromRGB(40, 40, 50)
	tank.plate.Material = if frame then Enum.Material.Neon else Enum.Material.Plastic
	tank.prompt.ObjectText = name
	tank.prompt.Enabled = true
	tank.fish:ClearAllChildren()
	local center = tank.glass.Position
	for slot, look in looks do
		if slot > 6 then
			break
		end
		local row = (slot - 1) % 3
		local home =
			CFrame.new(center + Vector3.new(0, -1 + row * 1.1, -0.6 + (slot > 3 and 1.2 or 0)))
		fishModel(tank.fish, home, look, slot)
	end
end

-- King plaques: one board per spot on the dock with the weekly top 3
-- (global board; the server record when the board is empty). A name shows
-- in its owner's plaque frame color when they wear one.
local plaques: { [number]: { rows: { TextLabel } } } = {}

function Lobby.buildPlaques()
	for index, pad in Lobby.PADS do
		local x = Lobby.CENTER.X + pad.x + 5
		local post = part(
			Vector3.new(0.6, 9, 0.6),
			CFrame.new(x, DECK_Y + 5, DOCK_END_Z + 3),
			Color3.fromRGB(105, 75, 50),
			Enum.Material.Wood
		)
		local board = part(
			Vector3.new(8, 5.2, 0.4),
			post.CFrame * CFrame.new(0, 2.6, 0.5),
			Color3.fromRGB(50, 35, 25),
			Enum.Material.Wood
		)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.Parent = board
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = gui
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 0.28)
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(255, 215, 80)
		title.TextStrokeTransparency = 0
		title.Text = "👑 KING OF THE " .. string.upper(Fishing.SPOTS[index].name)
		title:SetAttribute("KingSpot", index)
		title.LayoutOrder = 0
		title.Parent = gui
		local rows = {}
		for rank = 1, 3 do
			local row = Instance.new("TextLabel")
			row.BackgroundTransparency = 1
			row.Size = UDim2.fromScale(1, 0.24)
			row.Font = Enum.Font.FredokaOne
			row.TextScaled = true
			row.TextColor3 = Color3.new(1, 1, 1)
			row.TextStrokeTransparency = 0
			row.Text = if rank == 1 then "-" else ""
			row.LayoutOrder = rank
			row.Parent = gui
			rows[rank] = row
		end
		plaques[index] = { rows = rows }
	end
end

-- rows: { { name, kg, frame: Color3? } }, best first.
function Lobby.setKing(spot: number, rows)
	local plaque = plaques[spot]
	if not plaque then
		return
	end
	for rank, label in plaque.rows do
		local row = rows[rank]
		if row then
			label.Text = string.format(
				"%s%d. %s  %.1f kg",
				if rank == 1 then "👑 " else "",
				rank,
				row.name,
				row.kg
			)
			label.TextColor3 = row.frame or Color3.new(1, 1, 1)
		else
			label.Text = if rank == 1 then "-" else ""
			label.TextColor3 = Color3.new(1, 1, 1)
		end
	end
end

-- Fishing gear shown on a parked character: a rod in its hand, a line to
-- a bobber on the water, a sign over its head and a Join prompt for others
-- while its buddy seat is free (the robot holds it).
type Gear = { parts: { Instance }, prompt: ProximityPrompt, owner: Player }
local gear: { [Player]: Gear } = {}
local onJoin: ((Player, Player) -> ())? = nil

function Lobby.onJoin(callback: (joiner: Player, owner: Player) -> ())
	onJoin = callback
end

local function dropGear(player: Player)
	local current = gear[player]
	if current then
		for _, item in current.parts do
			item:Destroy()
		end
		gear[player] = nil
	end
end

local function addGear(
	player: Player,
	character: Model,
	root: BasePart,
	spotName: string,
	lineColor: Color3?
)
	local parts = {}
	local rod = Instance.new("Part")
	rod.Size = Vector3.new(0.25, 0.25, 7)
	rod.Color = Color3.fromRGB(60, 40, 30)
	rod.Material = Enum.Material.Wood
	rod.CanCollide = false
	rod.CanQuery = false
	rod.Massless = true
	rod.CFrame = root.CFrame * CFrame.new(1, 0.4, -3.2) * CFrame.Angles(math.rad(30), 0, 0)
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = rod
	weld.Part1 = (hand or root) :: BasePart
	weld.Parent = rod
	rod.Parent = character
	table.insert(parts, rod)

	local tip = Instance.new("Attachment")
	tip.Position = Vector3.new(0, 0, -3.5)
	tip.Parent = rod
	local bobber = Instance.new("Part")
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(0.9, 0.9, 0.9)
	bobber.Color = lineColor or Color3.fromRGB(240, 60, 50)
	bobber.Anchored = true
	bobber.CanCollide = false
	bobber.CanQuery = false
	local tipPosition = (rod.CFrame * CFrame.new(0, 0, -3.5)).Position
	bobber.Position = Vector3.new(tipPosition.X, 0.3, tipPosition.Z - 6)
	bobber.Parent = folder
	table.insert(parts, bobber)
	local hook = Instance.new("Attachment")
	hook.Parent = bobber
	local line = Instance.new("Beam")
	line.Attachment0 = tip
	line.Attachment1 = hook
	line.Width0, line.Width1 = 0.06, 0.06
	line.Color = ColorSequence.new(lineColor or Color3.new(1, 1, 1))
	line.FaceCamera = true
	line.Segments = 1
	line.Parent = bobber

	local head = character:FindFirstChild("Head")
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(160, 36)
	sign.StudsOffset = Vector3.new(0, 2.6, 0)
	sign.AlwaysOnTop = true
	sign.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = "🎣 " .. spotName
	label.Parent = sign
	sign.Parent = head or root
	table.insert(parts, sign)

	local prompt = Instance.new("ProximityPrompt")
	prompt:SetAttribute("Kind", "join")
	prompt.ActionText = "Join"
	prompt.ObjectText = player.DisplayName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Enabled = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(joiner)
		if joiner ~= player and onJoin then
			onJoin(joiner, player)
		end
	end)
	table.insert(parts, prompt)
	gear[player] = { parts = parts, prompt = prompt, owner = player }
end

-- Parks a fishing character on its spot (slot 2 beside its buddy), or frees it.
function Lobby.park(
	player: Player,
	spot: number?,
	slot: number?,
	spotName: string?,
	lineColor: Color3?
)
	dropGear(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not root then
		return
	end
	if spot then
		root.Anchored = true
		character:PivotTo(Lobby.standAt(spot, slot))
		addGear(player, character, root, spotName or "", lineColor)
	else
		root.Anchored = false
	end
end

-- Whether others can join this fisher (its buddy seat is the robot).
function Lobby.setJoinable(player: Player, joinable: boolean)
	local current = gear[player]
	if current then
		current.prompt.Enabled = joinable
	end
end

return Lobby
