-- The 3D lobby: an island in real Roblox water with a wooden dock whose end
-- has one glowing fishing spot per Fishing.SPOTS entry. Players walk around
-- with their own character; a spot's ProximityPrompt starts fishing there
-- (Main decides whether the spot is open). While fishing, the character is
-- parked on its spot, anchored, so everyone on the island sees who is
-- fishing where. Far from the side-view pond, which only exists on clients.

local Workspace = game:GetService("Workspace")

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
	palm(c.X + 20, c.Z + 78)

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

local function addGear(player: Player, character: Model, root: BasePart, spotName: string)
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
	bobber.Color = Color3.fromRGB(240, 60, 50)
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
	line.Color = ColorSequence.new(Color3.new(1, 1, 1))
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
function Lobby.park(player: Player, spot: number?, slot: number?, spotName: string?)
	dropGear(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not root then
		return
	end
	if spot then
		root.Anchored = true
		character:PivotTo(Lobby.standAt(spot, slot))
		addGear(player, character, root, spotName or "")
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
