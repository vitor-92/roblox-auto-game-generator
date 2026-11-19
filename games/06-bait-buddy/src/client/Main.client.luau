-- Bait Buddy client. The fishing runs on the server: this script sends the
-- stick, taps and reel button, and draws the snapshots it receives,
-- Net.INTERP seconds behind so the fish move smoothly. Only the player's own
-- swimming is predicted locally, so the stick answers at once.
--
-- Screen: role/swap, leave and spot buttons on the left; catches, record,
-- album and JOIN buttons on the right; the action button bottom right and a
-- floating thumbstick on the left half.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local SocialService = game:GetService("SocialService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fishing = require(Shared:WaitForChild("Fishing"))
local Net = require(Shared:WaitForChild("Net"))
local Progress = require(Shared:WaitForChild("Progress"))
local Species = require(Shared:WaitForChild("Species"))
local Aquarium = require(Shared:WaitForChild("Aquarium"))
local Decor = require(Shared:WaitForChild("Decor"))
local Shop = require(Shared:WaitForChild("Shop"))
local Gear = require(Shared:WaitForChild("Gear"))
local Strings = require(Shared:WaitForChild("Strings"))
local Text = require(ReplicatedStorage:WaitForChild("CommonClient"):WaitForChild("Text"))
local Remotes = ReplicatedStorage:WaitForChild("FishRemotes")
local snapshotRemote = Remotes:WaitForChild("Snapshot") :: UnreliableRemoteEvent
local eventRemote = Remotes:WaitForChild("Event") :: RemoteEvent
local inputRemote = Remotes:WaitForChild("Input") :: RemoteEvent
local pingRemote = Remotes:WaitForChild("Ping") :: RemoteFunction

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera
local WORLD = Fishing.WORLD
local STUDIO = RunService:IsStudio()
local T = Text.new(Strings, Text.language(player.LocaleId))

local function kg(value: number): string
	return string.format("%.1f", value)
end

local function spotName(spot: number): string
	return T("spot_" .. spot)
end

--------------------------------------------------------------------------------
-- Network state
--------------------------------------------------------------------------------

local mySession = 0
local myRole: string? = nil -- "bait" | "rod"
local partnerName = ""
local lobby = {}
local serverBest = {}
local progress = nil -- { open, album, caught, best, escaped }

local snaps = {}
local latest = nil
local renderT: number? = nil
local predicted = nil
local predHistory: { [number]: { x: number, y: number } } = {}
local moveSeq = 0
local rtt = 0.1
local lagIndex = 1
local seenRevenge: { [number]: boolean } = {}

local function resetView()
	table.clear(snaps)
	latest, renderT, predicted = nil, nil, nil
	table.clear(predHistory)
end

local function reconcile(snap)
	if myRole ~= "bait" or snap.phase ~= "free" then
		predicted = nil
		return
	end
	if not predicted then
		predicted = { x = snap.bait.x, y = snap.bait.y }
		table.clear(predHistory)
		return
	end
	local past = predHistory[snap.ackSeq]
	if not past then
		return
	end
	local ex, ey = snap.bait.x - past.x, snap.bait.y - past.y
	local drift = math.sqrt(ex * ex + ey * ey)
	local share = if drift > 8 then 1 elseif drift > 1 then 0.25 else 0
	if share > 0 then
		predicted.x += ex * share
		predicted.y += ey * share
		for seq, entry in predHistory do
			if seq >= snap.ackSeq then
				entry.x += ex * share
				entry.y += ey * share
			end
		end
	end
	for seq in predHistory do
		if seq < snap.ackSeq then
			predHistory[seq] = nil
		end
	end
end

local showToast: (text: string, seconds: number?) -> ()

snapshotRemote.OnClientEvent:Connect(function(packet)
	if typeof(packet) ~= "buffer" then
		return
	end
	local snap = Net.decode(packet, Fishing.SIZES)
	if snap.session ~= mySession then
		return
	end
	if latest and (snap.spot ~= latest.spot or snap.t < latest.t - 0.5) then
		resetView() -- a new pond (spot change)
	end
	if latest and snap.t <= latest.t then
		return
	end
	snap.received = os.clock()
	table.insert(snaps, snap)
	latest = snap
	while #snaps > 30 do
		table.remove(snaps, 1)
	end
	for _, fish in snap.fish do
		if fish.revenge and not seenRevenge[fish.id] then
			seenRevenge[fish.id] = true
			showToast(T("revenge_back", { kg = kg(fish.kg) }), 3)
		end
	end
	reconcile(snap)
end)

local function lerp(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

local function viewAt(t: number)
	local b = #snaps
	while b > 1 and snaps[b - 1].t >= t do
		b -= 1
	end
	local after = snaps[b]
	local before = snaps[b - 1]
	if not before or t >= after.t then
		return { fish = after.fish, bait = after.bait, sharks = after.sharks }
	end
	local alpha = math.clamp((t - before.t) / math.max(after.t - before.t, 1e-3), 0, 1)
	local old = {}
	for _, fish in before.fish do
		old[fish.id] = fish
	end
	local fishList = {}
	for _, fish in after.fish do
		local prev = old[fish.id]
		if prev then
			table.insert(fishList, {
				id = fish.id,
				size = fish.size,
				form = fish.form,
				revenge = fish.revenge,
				giant = fish.giant,
				shiny = fish.shiny,
				kg = fish.kg,
				state = if alpha < 0.5 then prev.state else fish.state,
				vx = if alpha < 0.5 then prev.vx else fish.vx,
				x = lerp(prev.x, fish.x, alpha),
				y = lerp(prev.y, fish.y, alpha),
				mouth = lerp(prev.mouth, fish.mouth, alpha),
			})
		else
			table.insert(fishList, fish)
		end
	end
	local sharks = {}
	for index, shark in after.sharks do
		local prev = before.sharks[index]
		if prev and prev.visible and shark.visible then
			table.insert(sharks, {
				x = lerp(prev.x, shark.x, alpha),
				y = lerp(prev.y, shark.y, alpha),
				vx = shark.vx,
				visible = true,
			})
		else
			table.insert(sharks, shark)
		end
	end
	return {
		fish = fishList,
		sharks = sharks,
		bait = {
			x = lerp(before.bait.x, after.bait.x, alpha),
			y = lerp(before.bait.y, after.bait.y, alpha),
		},
	}
end

--------------------------------------------------------------------------------
-- Scene
--------------------------------------------------------------------------------

local world = Instance.new("Folder")
world.Name = "Pond"
world.Parent = Workspace

local function makePart(size: Vector3, color: Color3, cframe: CFrame?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Plastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.Color = color
	part.CFrame = cframe or CFrame.new()
	part.Parent = world
	return part
end

local function makeEllipsoid(size: Vector3, color: Color3): Part
	local part = makePart(size, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function rgb(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

local function grey(value: number): Color3
	return Color3.fromRGB(value, value, value)
end

-- Sky, water, sea floor, props, fisher, line and bait live in Scene.
local Scene = require(script.Parent:WaitForChild("Scene"))
Scene.init(WORLD)
Scene.setSpot(1)

local function applyLook(spot: number)
	Scene.setSpot(spot)
end

-- A fish is built from simple parts placed around its body each frame. Every
-- piece keeps two offsets: facing right, and facing left with z mirrored, so
-- the eye and the patterns stay on the camera side when the fish turns.
type Piece = { part: Part, right: CFrame, left: CFrame }
type FishView = {
	body: Part,
	color: Color3,
	length: number,
	height: number,
	depth: number,
	r: number,
	pieces: { Piece },
	tail: { Piece },
	fin: Piece,
	finBase: Piece,
	mouth: Part,
	mouthAt: Vector3,
	hook: Piece?,
	all: { Part },
}
local fishViews: { [number]: FishView } = {}

type Look = {
	color: Color3,
	fin: Color3,
	stretch: number,
	pattern: string?,
	extra: string?,
	glow: boolean,
}

local WHITE = grey(255)
local SPOTS_AT =
	{ { 0.16, 0.2 }, { -0.08, 0.26 }, { -0.26, 0.06 }, { 0.04, -0.04 }, { -0.16, -0.22 } }

local function speciesOf(fish, spot: number)
	return Species.byId[Fishing.SPOTS[spot].id .. "_" .. fish.size.id .. fish.form]
end

local function lookOf(species): Look
	if not species then
		return { color = grey(180), fin = grey(120), stretch = 1, glow = false }
	end
	return {
		color = rgb(species.color),
		fin = rgb(species.fin),
		stretch = species.stretch,
		pattern = species.pattern,
		extra = species.extra,
		glow = species.spot == 3, -- the abyss is dark: its marks glow
	}
end

local SHARK_LOOK: Look = {
	color = Color3.fromRGB(95, 108, 125),
	fin = Color3.fromRGB(78, 88, 104),
	stretch = 2,
	extra = "shark",
	glow = false,
}

local function piece(part: Part, x: number, y: number, z: number, angle: number?): Piece
	local turn = CFrame.Angles(0, 0, angle or 0)
	return { part = part, right = CFrame.new(x, y, z) * turn, left = CFrame.new(x, y, -z) * turn }
end

-- Depth of the body surface facing the camera at (x, y) from its center.
-- Fish are blocks now (classic Roblox look), so the side facing the camera is flat.
local function surface(view, _x: number, _y: number): number
	return view.depth / 2
end

local function buildFish(r: number, look: Look): FishView
	local length, height, depth = r * 2.6 * look.stretch, r * 1.6, r * 1.4
	local view = {
		color = look.color,
		length = length,
		height = height,
		depth = depth,
		r = r,
		pieces = {},
		tail = {},
		all = {},
	} :: any
	local function add(part: Part, x: number, y: number, z: number, angle: number?): Piece
		local entry = piece(part, x, y, z, angle)
		table.insert(view.pieces, entry)
		table.insert(view.all, part)
		return entry
	end
	local function mark(part: Part): Part
		if look.glow then
			part.Material = Enum.Material.Neon
		end
		return part
	end

	view.body = makePart(Vector3.new(length, height, depth), look.color)
	table.insert(view.all, view.body)
	-- Light belly, darker back.
	add(
		makePart(Vector3.new(length * 0.8, height * 0.5, depth * 0.9), look.color:Lerp(WHITE, 0.5)),
		length * 0.04,
		-height * 0.22,
		depth * 0.07
	)
	add(
		makePart(
			Vector3.new(length * 0.82, height * 0.42, depth * 0.92),
			look.color:Lerp(grey(0), 0.18)
		),
		-length * 0.02,
		height * 0.26,
		depth * 0.05
	)

	-- Marks in the fin color.
	local markColor = look.fin
	if look.pattern == "stripes" then
		for _, u in { -0.22, -0.02, 0.18 } do
			add(
				mark(makePart(Vector3.new(r * 0.26, height * 0.96, depth * 1.07), markColor)),
				u * length,
				0,
				0
			)
		end
	elseif look.pattern == "band" then
		add(
			mark(makePart(Vector3.new(length * 0.84, height * 0.18, depth * 1.06), markColor)),
			-length * 0.02,
			0,
			0
		)
	elseif look.pattern == "spots" then
		for _, at in SPOTS_AT do
			local x, y = at[1] * length, at[2] * height
			add(
				mark(makePart(Vector3.new(r * 0.3, r * 0.3, r * 0.14), markColor:Lerp(WHITE, 0.25))),
				x,
				y,
				surface(view, x, y)
			)
		end
	end

	-- Dorsal fin: a diamond half sunk into the back.
	local dorsal = if look.extra == "shark" then r * 1.6 else r * 0.85
	add(
		makePart(Vector3.new(dorsal, dorsal, depth * 0.16), look.fin),
		-length * 0.05,
		height * 0.4,
		0,
		math.rad(45)
	)
	-- Tail: two lobes in a V, swinging from the tail base.
	for _, angle in { -35, 35 } do
		local lobe = makePart(Vector3.new(r * 1.15, r * 0.42, depth * 0.14), look.fin)
		table.insert(view.all, lobe)
		table.insert(view.tail, piece(lobe, 0, 0, 0, math.rad(angle)))
	end
	for _, lobe in view.tail do
		lobe.right *= CFrame.new(-r * 0.5, 0, 0)
		lobe.left *= CFrame.new(-r * 0.5, 0, 0)
	end
	-- Side fin that paddles.
	local fin = makePart(Vector3.new(r * 0.75, r * 0.3, depth * 0.08), look.fin)
	table.insert(view.all, fin)
	view.finBase = piece(fin, length * 0.12, -height * 0.12, depth * 0.44)
	view.fin = piece(fin, -r * 0.3, 0, 0)

	-- Eye: white, pupil and a glint.
	local eyeSize = r * (if look.extra == "bigeye" then 0.7 else 0.46)
	local eyeX, eyeY = length * 0.3, height * 0.14
	local eyeZ = surface(view, eyeX, eyeY) - eyeSize * 0.15
	if look.extra ~= "shark" then
		add(makePart(Vector3.new(eyeSize, eyeSize, eyeSize * 0.6), WHITE), eyeX, eyeY, eyeZ)
	end
	add(
		makePart(Vector3.new(eyeSize * 0.55, eyeSize * 0.55, eyeSize * 0.4), grey(15)),
		eyeX + eyeSize * 0.06,
		eyeY,
		eyeZ + eyeSize * 0.16
	)
	local glint = makePart(Vector3.new(eyeSize * 0.18, eyeSize * 0.18, eyeSize * 0.1), WHITE)
	glint.Material = Enum.Material.Neon
	add(glint, eyeX + eyeSize * 0.12, eyeY + eyeSize * 0.12, eyeZ + eyeSize * 0.3)

	-- Mouth opens with the bite.
	view.mouth = makePart(Vector3.new(r * 0.42, r * 0.1, r * 0.3), grey(25))
	table.insert(view.all, view.mouth)
	view.mouthAt =
		Vector3.new(length * 0.41, -height * 0.1, surface(view, length * 0.41, -height * 0.1))

	if look.extra == "teeth" or look.extra == "shark" then
		for index = 0, 2 do
			add(
				makePart(Vector3.new(r * 0.09, r * 0.2, r * 0.08), WHITE),
				length * 0.39 - index * r * 0.14,
				-height * 0.06,
				surface(view, length * 0.36, 0) * 0.9,
				math.rad(45)
			)
		end
	elseif look.extra == "whiskers" then
		for _, angle in { -20, -45 } do
			add(
				makePart(Vector3.new(r * 0.9, r * 0.06, r * 0.06), look.fin),
				length * 0.48,
				-height * 0.2,
				depth * 0.2,
				math.rad(angle)
			)
		end
	elseif look.extra == "bigmouth" then
		view.mouth.Size = Vector3.new(r * 0.7, r * 0.1, r * 0.4)
	elseif look.extra == "lure" then
		add(
			makePart(Vector3.new(r * 0.08, r * 1.1, r * 0.08), look.fin),
			length * 0.36,
			height * 0.62,
			0,
			math.rad(-35)
		)
		local bulb = makePart(Vector3.new(r * 0.4, r * 0.4, r * 0.4), look.fin)
		bulb.Shape = Enum.PartType.Ball
		bulb.Material = Enum.Material.Neon
		local light = Instance.new("PointLight")
		light.Color = look.fin
		light.Range = r * 6
		light.Brightness = 2
		light.Parent = bulb
		add(bulb, length * 0.36 + r * 0.32, height * 0.62 + r * 0.45, 0)
	elseif look.extra == "crown" then
		for index = -1, 1 do
			local point =
				makePart(Vector3.new(r * 0.26, r * 0.26, r * 0.1), Color3.fromRGB(250, 210, 70))
			point.Material = Enum.Material.Neon
			add(point, length * 0.22 + index * r * 0.22, height * 0.48, 0, math.rad(45))
		end
	end
	return view
end

local function placeFish(
	view: FishView,
	origin: CFrame,
	facing: number,
	wiggle: number,
	flap: number,
	open: number
)
	local right = facing > 0
	view.body.CFrame = origin
	for _, entry in view.pieces do
		entry.part.CFrame = origin * (if right then entry.right else entry.left)
	end
	local tailBase = origin * CFrame.new(-view.length * 0.46, 0, 0) * CFrame.Angles(0, 0, wiggle)
	for _, lobe in view.tail do
		lobe.part.CFrame = tailBase * (if right then lobe.right else lobe.left)
	end
	view.fin.part.CFrame = origin
		* (if right then view.finBase.right else view.finBase.left)
		* CFrame.Angles(0, 0, flap)
		* view.fin.right
	local size = view.mouth.Size
	view.mouth.Size = Vector3.new(size.X, view.r * (0.1 + 0.7 * open), size.Z)
	local at = view.mouthAt
	view.mouth.CFrame = origin * CFrame.new(at.X, at.Y, if right then at.Z else -at.Z)
end

local function viewFor(fish, spot: number): FishView
	local view = fishViews[fish.id]
	if view then
		return view
	end
	local r = fish.size.radius * (if fish.giant then 1.3 else 1)
	view = buildFish(r, lookOf(speciesOf(fish, spot)))
	if fish.shiny then
		view.body.Reflectance = 0.3
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 240, 150)
		sparkles.Parent = view.body
	end
	if fish.revenge then
		-- The old hook still in its lip.
		local hook = makeEllipsoid(Vector3.new(0.8, 0.8, 0.8), Color3.fromRGB(255, 40, 40))
		hook.Material = Enum.Material.Neon
		table.insert(view.all, hook)
		table.insert(
			view.pieces,
			piece(hook, view.length * 0.46, -view.height * 0.25, view.depth * 0.3)
		)
	end
	fishViews[fish.id] = view
	return view
end

local function destroyView(view: FishView)
	for _, part in view.all do
		part:Destroy()
	end
end

local clock = 0

local function drawFish(fishList, spot: number, telling: boolean)
	local alive = {}
	for _, fish in fishList do
		alive[fish.id] = true
		local view = viewFor(fish, spot)
		local facing = if fish.vx >= 0 then 1 else -1
		local shaking = fish.state == "hooked" and telling
		local hooked = fish.state == "hooked"
		local wiggle = math.sin(clock * (if shaking then 40 elseif hooked then 14 else 6) + fish.id)
			* (if shaking then 0.5 else 0.3)
		local flap = math.sin(clock * (if hooked then 16 else 7) + fish.id * 1.3) * 0.5
		local base = CFrame.new(fish.x, fish.y, 0) * CFrame.Angles(0, 0, wiggle * 0.25)
		local turn = if facing > 0 then CFrame.new() else CFrame.Angles(0, math.pi, 0)
		view.body.Color = if shaking then WHITE else view.color
		placeFish(view, base * turn, facing, wiggle, flap, fish.mouth)
	end
	for id, view in fishViews do
		if not alive[id] then
			destroyView(view)
			fishViews[id] = nil
		end
	end
end

local sharkViews: { FishView } = {}

local function setVisible(view: FishView, visible: boolean)
	for _, part in view.all do
		part.Transparency = if visible then 0 else 1
	end
end

local function drawSharks(sharks)
	for index, shark in sharks do
		local view = sharkViews[index]
		if not view then
			view = buildFish(2.7, SHARK_LOOK)
			sharkViews[index] = view
		end
		setVisible(view, shark.visible)
		local facing = if shark.vx >= 0 then 1 else -1
		local turn = if facing > 0 then CFrame.new() else CFrame.Angles(0, math.pi, 0)
		local wiggle = math.sin(clock * 5) * 0.2
		placeFish(
			view,
			CFrame.new(shark.x, shark.y, -0.5) * turn,
			facing,
			wiggle,
			math.sin(clock * 3) * 0.3,
			0.15
		)
	end
	for index = #sharks + 1, #sharkViews do
		setVisible(sharkViews[index], false)
	end
end

--------------------------------------------------------------------------------
-- HUD
--------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "FishHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = parent
end

-- Finish for every button, label and panel added to the HUD: a dark
-- outline, a soft top-light on buttons and an outline on white text. Tank
-- fish opt out with the NoStyle attribute.
local function style(object: Instance)
	if not object:IsA("GuiObject") or object:GetAttribute("NoStyle") then
		return
	end
	if object:IsA("TextButton") then
		if object.BackgroundTransparency < 0.9 then
			local outline = Instance.new("UIStroke")
			outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			outline.Color = grey(15)
			outline.Thickness = 3
			outline.Parent = object
			local gloss = Instance.new("UIGradient")
			gloss.Color = ColorSequence.new(grey(255), grey(190))
			gloss.Rotation = 90
			gloss.Parent = object
		end
		if object.Text ~= "" or object.TextColor3 == grey(255) then
			object.TextColor3 = grey(255)
			local textOutline = Instance.new("UIStroke")
			textOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			textOutline.Color = grey(10)
			textOutline.Thickness = 2
			textOutline.Parent = object
		end
	elseif object:IsA("TextLabel") then
		if object.TextColor3 == grey(255) then
			local textOutline = Instance.new("UIStroke")
			textOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			textOutline.Color = grey(10)
			textOutline.Thickness = 2
			textOutline.Parent = object
		end
	elseif object:IsA("Frame") or object:IsA("ScrollingFrame") then
		if object.Parent == gui and object.BackgroundTransparency < 0.5 then
			local outline = Instance.new("UIStroke")
			outline.Color = grey(255)
			outline.Transparency = 0.7
			outline.Thickness = 2
			outline.Parent = object
		end
	end
end
gui.DescendantAdded:Connect(style)

local function makeLabel(position: UDim2, size: UDim2, textSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundColor3 = grey(20)
	label.BackgroundTransparency = 0.35
	label.BorderSizePixel = 0
	label.TextColor3 = grey(255)
	label.Font = Enum.Font.FredokaOne
	label.TextSize = textSize
	label.TextWrapped = true
	label.Position = position
	label.Size = size
	label.Text = ""
	label.Parent = gui
	corner(label)
	return label
end

local function makeButton(position: UDim2, size: UDim2, textSize: number): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = Color3.fromRGB(255, 210, 70)
	button.BorderSizePixel = 0
	button.TextColor3 = grey(255)
	button.Font = Enum.Font.FredokaOne
	button.TextSize = textSize
	button.TextWrapped = true
	button.Position = position
	button.Size = size
	button.Parent = gui
	corner(button)
	return button
end

local function makeBar(position: UDim2, size: UDim2, title: string)
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = grey(20)
	frame.BackgroundTransparency = 0.3
	frame.BorderSizePixel = 0
	frame.Position = position
	frame.Size = size
	frame.Parent = gui
	corner(frame)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.fromRGB(120, 220, 120)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = frame
	corner(fill)
	local gloss = Instance.new("UIGradient")
	gloss.Color = ColorSequence.new(grey(255), grey(190))
	gloss.Rotation = 90
	gloss.Parent = fill
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.TextColor3 = grey(255)
	label.TextStrokeTransparency = 0.4
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 14
	label.Text = title
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = 3
	label.Parent = frame
	return frame, fill, label
end

-- Simulator layout: a column of big icon buttons on the left, pearls at the
-- top, catches and records at the top right, the action button bottom right.
local ICON_SIZE = 78

-- The icon column: a list under the top labels, scaled down on short
-- screens (a phone held sideways is about 390 points tall).
local COLUMN_TOP = 156
local iconColumn = Instance.new("Frame")
iconColumn.BackgroundTransparency = 1
iconColumn.Position = UDim2.fromOffset(12, COLUMN_TOP)
iconColumn.Size = UDim2.fromOffset(ICON_SIZE, 5 * (ICON_SIZE + 10))
iconColumn.Parent = gui
local columnLayout = Instance.new("UIListLayout")
columnLayout.Padding = UDim.new(0, 10)
columnLayout.SortOrder = Enum.SortOrder.LayoutOrder
columnLayout.Parent = iconColumn
local columnScale = Instance.new("UIScale")
columnScale.Parent = iconColumn
local function fitColumn()
	local available = camera.ViewportSize.Y - COLUMN_TOP - 12
	columnScale.Scale = math.clamp(available / (7 * (ICON_SIZE + 10) + 46), 0.5, 1)
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitColumn)
fitColumn()

-- A square button with an emoji icon and a caption underneath.
local function makeIconButton(order: number, icon: string, color: Color3): (TextButton, TextLabel)
	local button = makeButton(UDim2.new(), UDim2.fromOffset(ICON_SIZE, ICON_SIZE), 34)
	button.LayoutOrder = order
	button.Parent = iconColumn
	button.BackgroundColor3 = color
	button.Text = icon
	button.TextYAlignment = Enum.TextYAlignment.Top
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.Parent = button
	local caption = Instance.new("TextLabel")
	caption.BackgroundTransparency = 1
	caption.TextColor3 = grey(255)
	caption.Font = Enum.Font.FredokaOne
	caption.TextSize = 13
	caption.AnchorPoint = Vector2.new(0.5, 1)
	caption.Position = UDim2.new(0.5, 0, 1, -4)
	caption.Size = UDim2.new(1, -4, 0, 16)
	caption.Parent = button
	return button, caption
end

local roleButton, roleCaption = makeIconButton(1, "🔄", Color3.fromRGB(170, 100, 240))
roleCaption.Text = T("swap_button")
local spotButton, spotCaption = makeIconButton(2, "🗺️", Color3.fromRGB(70, 200, 110))
local albumButton, albumCaption = makeIconButton(3, "📖", Color3.fromRGB(255, 170, 40))
albumCaption.Text = T("codex_button")
local aquariumButton, aquariumCaption = makeIconButton(4, "🐠", Color3.fromRGB(40, 170, 240))
aquariumCaption.Text = T("aquariums_button")
local shopButton, shopCaption = makeIconButton(0, "🛒", Color3.fromRGB(240, 70, 90))
shopCaption.Text = T("shop_button")

-- The shop: a grid of cards, each with a turning 3D preview of the item,
-- its name and a price button (or wear / owned once bought).
local shopPanel = Instance.new("Frame")
shopPanel.BackgroundColor3 = Color3.fromRGB(28, 32, 48)
shopPanel.BackgroundTransparency = 0.02
shopPanel.BorderSizePixel = 0
shopPanel.AnchorPoint = Vector2.new(0.5, 0.5)
shopPanel.Position = UDim2.fromScale(0.5, 0.53)
shopPanel.Size = UDim2.fromScale(0.7, 0.78)
shopPanel.Visible = false
shopPanel.ZIndex = 40
shopPanel.Parent = gui
corner(shopPanel)
local shopSize = Instance.new("UISizeConstraint")
shopSize.MaxSize = Vector2.new(760, 560)
shopSize.Parent = shopPanel
local shopHeader = Instance.new("TextLabel")
shopHeader.BackgroundTransparency = 1
shopHeader.Font = Enum.Font.FredokaOne
shopHeader.TextSize = 28
shopHeader.TextColor3 = grey(255)
shopHeader.Position = UDim2.fromOffset(0, 6)
shopHeader.Size = UDim2.new(1, 0, 0, 40)
shopHeader.Text = T("shop_title")
shopHeader.ZIndex = 41
shopHeader.Parent = shopPanel
local shopClose = Instance.new("TextButton")
shopClose.BackgroundColor3 = Color3.fromRGB(235, 70, 70)
shopClose.BorderSizePixel = 0
shopClose.Font = Enum.Font.FredokaOne
shopClose.TextSize = 22
shopClose.TextColor3 = grey(255)
shopClose.Text = "X"
shopClose.AnchorPoint = Vector2.new(1, 0)
shopClose.Position = UDim2.new(1, -8, 0, 8)
shopClose.Size = UDim2.fromOffset(40, 40)
shopClose.ZIndex = 42
shopClose.Parent = shopPanel
corner(shopClose)
local shopGrid = Instance.new("ScrollingFrame")
shopGrid.BackgroundTransparency = 1
shopGrid.BorderSizePixel = 0
shopGrid.Position = UDim2.fromOffset(10, 52)
shopGrid.Size = UDim2.new(1, -20, 1, -62)
shopGrid.ScrollBarThickness = 6
shopGrid.AutomaticCanvasSize = Enum.AutomaticSize.Y
shopGrid.CanvasSize = UDim2.new()
shopGrid.ZIndex = 41
shopGrid.Parent = shopPanel
local shopLayout = Instance.new("UIGridLayout")
shopLayout.CellSize = UDim2.fromOffset(170, 214)
shopLayout.CellPadding = UDim2.fromOffset(10, 10)
shopLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
shopLayout.SortOrder = Enum.SortOrder.LayoutOrder
shopLayout.Parent = shopGrid

local function rgbList(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

-- A small model of the item for its card, built from blocks.
local function previewModel(name: string): Model
	local product = Shop.PRODUCTS[name]
	local gear = product.gear and Gear.byId[product.gear]
	local item = product.item and Decor.byId[product.item]
	local model = Instance.new("Model")
	local function block(size: Vector3, color: Color3, cframe: CFrame, ball: boolean?): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = size
		p.Color = color
		p.CFrame = cframe
		p.Material = Enum.Material.SmoothPlastic
		if ball then
			p.Shape = Enum.PartType.Ball
		end
		p.Parent = model
		return p
	end
	if gear and gear.kind == "costume" then
		local color, accent = rgbList(gear.color), rgbList(gear.accent)
		if gear.id == "costume_donut" then
			for step = 0, 11 do
				local angle = step * math.pi * 2 / 12
				block(
					Vector3.new(1.1, 0.9, 0.9),
					if step % 2 == 0 then color else color:Lerp(grey(255), 0.25),
					CFrame.Angles(0, angle, 0) * CFrame.new(1.8, 0, 0)
				)
				if step % 2 == 0 then
					block(
						Vector3.new(0.25, 0.25, 0.6),
						accent,
						CFrame.Angles(0, angle, 0) * CFrame.new(1.8, 0.5, 0)
					)
				end
			end
		elseif gear.id == "costume_shark" then
			block(Vector3.new(3.4, 1.6, 1.6), color, CFrame.new())
			block(Vector3.new(3, 0.6, 1.62), accent, CFrame.new(0, -0.55, 0))
			block(
				Vector3.new(1.2, 1.2, 0.3),
				color,
				CFrame.new(-0.2, 1, 0) * CFrame.Angles(0, 0, math.rad(45))
			)
			block(
				Vector3.new(1.1, 1.1, 0.3),
				color,
				CFrame.new(-2, 0, 0) * CFrame.Angles(0, 0, math.rad(45))
			)
			block(Vector3.new(0.3, 0.3, 1.64), grey(15), CFrame.new(1.2, 0.3, 0))
			for tooth = 0, 2 do
				block(
					Vector3.new(0.2, 0.25, 0.2),
					grey(255),
					CFrame.new(1.5 - tooth * 0.3, -0.15, 0.7)
				)
			end
		else
			for step = 0, 6 do
				block(
					Vector3.new(0.9, 0.9, 0.9) * (1.1 - step * 0.08),
					if step % 2 == 0 then color else accent,
					CFrame.new(1.8 - step * 0.75, math.sin(step * 0.9) * 0.6, 0)
				)
			end
			block(Vector3.new(0.18, 0.18, 0.2), grey(15), CFrame.new(2.1, 0.25, 0.4))
		end
	elseif gear and gear.kind == "line" then
		-- A coil of line with a bobber.
		for step = 0, 9 do
			local color = if gear.id == "line_rainbow"
				then Color3.fromHSV(step / 10, 0.8, 1)
				else rgbList(gear.color)
			local p = block(
				Vector3.new(0.25, 0.25, 1.3),
				color,
				CFrame.Angles(0, step * math.pi * 2 / 10, 0) * CFrame.new(1.4, step * 0.12 - 0.6, 0)
			)
			p.Material = Enum.Material.Neon
		end
		block(Vector3.new(1.1, 1.1, 1.1), rgbList(gear.color), CFrame.new(0, 1, 0), true)
		block(Vector3.new(1.12, 0.5, 1.12), grey(255), CFrame.new(0, 0.75, 0), true)
	elseif gear and gear.kind == "frame" then
		local color = rgbList(gear.color)
		for _, side in
			{
				{ 0, 1.6, 3.6, 0.5 },
				{ 0, -1.6, 3.6, 0.5 },
				{ 1.6, 0, 0.5, 3.6 },
				{ -1.6, 0, 0.5, 3.6 },
			}
		do
			local p =
				block(Vector3.new(side[3], side[4], 0.5), color, CFrame.new(side[1], side[2], 0))
			p.Material = Enum.Material.Neon
		end
		block(Vector3.new(2.6, 2.6, 0.2), Color3.fromRGB(40, 35, 30), CFrame.new(0, 0, -0.1))
		for point = -1, 1 do
			block(
				Vector3.new(0.5, 0.5, 0.3),
				Color3.fromRGB(250, 210, 70),
				CFrame.new(point * 0.6, 2.2, 0) * CFrame.Angles(0, 0, math.rad(45))
			)
		end
	elseif item and item.kind == "paint" then
		-- A blocky fish wearing the paint.
		for index, value in item.colors do
			local width = 3 / #item.colors
			block(
				Vector3.new(width, 1.6, 1.2),
				rgbList(value),
				CFrame.new(-1.5 + width * (index - 0.5), 0, 0)
			)
		end
		block(
			Vector3.new(0.9, 1.1, 0.3),
			rgbList(item.fin),
			CFrame.new(-1.9, 0, 0) * CFrame.Angles(0, 0, math.rad(45))
		)
		block(Vector3.new(0.35, 0.35, 1.25), grey(255), CFrame.new(1, 0.3, 0))
		block(Vector3.new(0.18, 0.18, 1.3), grey(15), CFrame.new(1.05, 0.3, 0))
	elseif item and item.kind == "background" then
		local colors = item.colors or { item.color, item.color }
		for index, value in colors do
			local p = block(
				Vector3.new(3.6, 3 / #colors, 0.4),
				rgbList(value),
				CFrame.new(0, 1.5 - 3 / #colors * (index - 0.5), 0)
			)
			p.Material = Enum.Material.Neon
		end
		block(Vector3.new(3.6, 0.5, 0.6), Color3.fromRGB(225, 205, 150), CFrame.new(0, -1.7, 0))
	elseif item and item.id == "shipwreck" then
		local wood = rgbList(item.color)
		block(
			Vector3.new(3.6, 1.2, 1.4),
			wood,
			CFrame.new(0, -0.4, 0) * CFrame.Angles(0, 0, math.rad(-10))
		)
		block(Vector3.new(1.2, 0.8, 1.2), wood:Lerp(grey(0), 0.2), CFrame.new(-1, 0.5, 0))
		block(
			Vector3.new(0.25, 2.6, 0.25),
			wood:Lerp(grey(0), 0.3),
			CFrame.new(0.4, 1, 0) * CFrame.Angles(0, 0, math.rad(-20))
		)
		block(
			Vector3.new(1.2, 0.9, 0.1),
			grey(225),
			CFrame.new(0.8, 1.4, 0) * CFrame.Angles(0, 0, math.rad(-20))
		)
	elseif item then
		-- The royal castle: towers with a gold trim.
		local stone, trim = rgbList(item.color), Color3.fromRGB(250, 210, 70)
		block(Vector3.new(3, 1.6, 1.4), stone, CFrame.new(0, -0.6, 0))
		for _, x in { -1.3, 1.3 } do
			block(Vector3.new(0.9, 2.6, 0.9), stone, CFrame.new(x, -0.1, 0))
			block(Vector3.new(1, 0.3, 1), trim, CFrame.new(x, 1.3, 0))
		end
		block(Vector3.new(1, 3.2, 1), stone, CFrame.new(0, 0.2, 0))
		block(Vector3.new(1.1, 0.3, 1.1), trim, CFrame.new(0, 1.85, 0))
		block(Vector3.new(0.5, 0.7, 0.2), Color3.fromRGB(80, 50, 30), CFrame.new(0, -1, 0.72))
	end
	return model
end

type Card = { button: TextButton, price: TextLabel, model: Model, center: Vector3 }
local shopCards: { [string]: Card } = {}

for order, name in Shop.ORDER do
	local product = Shop.PRODUCTS[name]
	local id = product.gear or product.item or name
	local card = Instance.new("TextButton")
	card:SetAttribute("NoStyle", true)
	card.Text = ""
	card.AutoButtonColor = true
	card.LayoutOrder = order
	card.BackgroundColor3 = Color3.fromRGB(52, 58, 84)
	card.BorderSizePixel = 0
	card.ZIndex = 42
	card.Parent = shopGrid
	corner(card)
	local cardStroke = Instance.new("UIStroke")
	cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cardStroke.Color = grey(15)
	cardStroke.Thickness = 3
	cardStroke.Parent = card

	local view = Instance.new("ViewportFrame")
	view.BackgroundColor3 = Color3.fromRGB(80, 160, 220)
	view.BorderSizePixel = 0
	view.Position = UDim2.fromOffset(8, 8)
	view.Size = UDim2.new(1, -16, 0, 116)
	view.Ambient = Color3.fromRGB(170, 170, 180)
	view.LightColor = grey(255)
	view.ZIndex = 43
	view.Parent = card
	corner(view)
	local viewShade = Instance.new("UIGradient")
	viewShade.Color = ColorSequence.new(grey(255), grey(170))
	viewShade.Rotation = 90
	viewShade.Parent = view
	local model = previewModel(name)
	model.Parent = view
	local box, size = model:GetBoundingBox()
	local viewCamera = Instance.new("Camera")
	viewCamera.FieldOfView = 40
	local distance = math.max(size.X, size.Y, size.Z) * 1.45 + 1.5
	viewCamera.CFrame =
		CFrame.lookAt(box.Position + Vector3.new(0, distance * 0.35, distance), box.Position)
	viewCamera.Parent = view
	view.CurrentCamera = viewCamera

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 17
	title.TextWrapped = true
	title.TextColor3 = grey(255)
	title.Position = UDim2.fromOffset(6, 128)
	title.Size = UDim2.new(1, -12, 0, 36)
	title.Text = T("decor_" .. id)
	title.ZIndex = 43
	title.Parent = card

	local price = Instance.new("TextLabel")
	price.BackgroundColor3 = Color3.fromRGB(60, 200, 90)
	price.BorderSizePixel = 0
	price.Font = Enum.Font.FredokaOne
	price.TextSize = 20
	price.TextColor3 = grey(255)
	price.AnchorPoint = Vector2.new(0.5, 1)
	price.Position = UDim2.new(0.5, 0, 1, -8)
	price.Size = UDim2.new(1, -24, 0, 36)
	price.ZIndex = 43
	price.Parent = card
	corner(price)
	local priceStroke = Instance.new("UIStroke")
	priceStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	priceStroke.Color = grey(15)
	priceStroke.Thickness = 2
	priceStroke.Parent = price

	shopCards[name] = { button = card, price = price, model = model, center = box.Position }
	card.Activated:Connect(function()
		local gearOwned = product.gear
			and progress
			and progress.gear
			and progress.gear.owned
			and progress.gear.owned[product.gear]
		local decorOwned = product.item
			and progress
			and progress.decor
			and progress.decor.owned
			and progress.decor.owned[product.item]
		if gearOwned then
			inputRemote:FireServer("gear", product.gear)
		elseif decorOwned then
			showToast(T("shop_in_tank"), 2.5)
		else
			inputRemote:FireServer("shop", name, "shop")
		end
	end)
end

local function refreshShop()
	local gear = (progress and progress.gear) or {}
	local gearOwned = gear.owned or {}
	local decorOwned = (progress and progress.decor and progress.decor.owned) or {}
	for name, card in shopCards do
		local product = Shop.PRODUCTS[name]
		if product.gear and gearOwned[product.gear] then
			local worn = gear.costume == product.gear
				or gear.line == product.gear
				or gear.frame == product.gear
			card.price.Text = T(if worn then "shop_card_wearing" else "shop_card_wear")
			card.price.BackgroundColor3 = if worn
				then Color3.fromRGB(250, 190, 50)
				else Color3.fromRGB(70, 150, 240)
		elseif product.item and decorOwned[product.item] then
			card.price.Text = T("shop_card_owned")
			card.price.BackgroundColor3 = Color3.fromRGB(120, 120, 140)
		else
			card.price.Text = "R$ " .. product.robux
			card.price.BackgroundColor3 = Color3.fromRGB(60, 200, 90)
		end
	end
end

-- The previews turn slowly while the shop is open.
RunService.RenderStepped:Connect(function()
	if not shopPanel.Visible then
		return
	end
	local turn = CFrame.Angles(0, math.sin(os.clock() * 0.9) * 0.6, 0)
	for _, card in shopCards do
		card.model:PivotTo(CFrame.new(card.center) * turn)
	end
end)

shopClose.Activated:Connect(function()
	shopPanel.Visible = false
end)

local closeOtherPanels: () -> () = function() end
shopButton.Activated:Connect(function()
	local open = not shopPanel.Visible
	closeOtherPanels()
	shopPanel.Visible = open
	if open then
		refreshShop()
	end
end)

-- Invite friends: the fastest way to get a human buddy instead of the robot.
local inviteButton, inviteCaption = makeIconButton(5, "📨", Color3.fromRGB(90, 200, 120))
inviteCaption.Text = T("invite_button")

local function promptInvite(source: string)
	inputRemote:FireServer("invite", source)
	local ok, canInvite = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if ok and canInvite then
		pcall(function()
			SocialService:PromptGameInvite(player)
		end)
	else
		showToast(T("invite_unavailable"), 2.5)
	end
end

inviteButton.Activated:Connect(function()
	promptInvite("button")
end)

-- Back to the island from a fishing spot.
local islandButton, islandCaption = makeIconButton(6, "🏝️", Color3.fromRGB(240, 190, 90))
islandCaption.Text = T("island_button")
local leaveButton = makeButton(UDim2.new(), UDim2.fromOffset(ICON_SIZE * 2 + 10, 36), 13)
leaveButton.LayoutOrder = 7
leaveButton.Parent = iconColumn
leaveButton.BackgroundColor3 = Color3.fromRGB(235, 70, 70)

-- Who you are on the line, and what opens the next spot.
local roleLabel = makeLabel(UDim2.fromOffset(12, 56), UDim2.fromOffset(230, 30), 15)
local hintLabel = makeLabel(UDim2.fromOffset(12, 90), UDim2.fromOffset(230, 26), 12)
local lagButton = makeButton(UDim2.fromOffset(12, 120), UDim2.fromOffset(230, 28), 12)
lagButton.BackgroundColor3 = grey(150)
lagButton.Visible = STUDIO

-- Pearls at the top center.
local pearlPill = makeLabel(UDim2.new(0.5, -80, 0, 6), UDim2.fromOffset(160, 40), 24)
pearlPill.BackgroundColor3 = Color3.fromRGB(30, 30, 60)
pearlPill.TextXAlignment = Enum.TextXAlignment.Right
local pearlPadding = Instance.new("UIPadding")
pearlPadding.PaddingRight = UDim.new(0, 14)
pearlPadding.Parent = pearlPill
local pearlIcon = Instance.new("Frame")
pearlIcon.BackgroundColor3 = grey(255)
pearlIcon.BorderSizePixel = 0
pearlIcon.AnchorPoint = Vector2.new(0, 0.5)
pearlIcon.Position = UDim2.new(0, 8, 0.5, 0)
pearlIcon.Size = UDim2.fromOffset(30, 30)
pearlIcon.Parent = pearlPill
corner(pearlIcon)
pearlIcon:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.5, 0)
local pearlShine = Instance.new("UIGradient")
pearlShine.Color = ColorSequence.new(grey(255), Color3.fromRGB(240, 200, 230))
pearlShine.Rotation = 45
pearlShine.Parent = pearlIcon

local statsLabel = makeLabel(UDim2.new(1, -262, 0, 56), UDim2.fromOffset(250, 36), 18)
local recordLabel = makeLabel(UDim2.new(1, -262, 0, 96), UDim2.fromOffset(250, 40), 12)
-- Offered for a few seconds after a big fish gets away (Shop.revengeNow).
local revengeButton = makeButton(UDim2.new(0.5, -130, 0, 90), UDim2.fromOffset(260, 44), 15)
revengeButton.BackgroundColor3 = Color3.fromRGB(255, 120, 90)
revengeButton.Text = T("revenge_offer", { robux = Shop.PRODUCTS.revengeNow.robux })
revengeButton.Visible = false
local revengeOfferUntil = 0
revengeButton.Activated:Connect(function()
	revengeButton.Visible = false
	inputRemote:FireServer("shop", "revengeNow", "escape")
end)

local joinButtons = {}
for index = 1, 3 do
	local button =
		makeButton(UDim2.new(1, -262, 0, 142 + (index - 1) * 46), UDim2.fromOffset(250, 40), 14)
	button.BackgroundColor3 = Color3.fromRGB(60, 200, 90)
	button.Visible = false
	table.insert(joinButtons, button)
end

local breathFrame, breathFill =
	makeBar(UDim2.new(0.5, -150, 0, 52), UDim2.fromOffset(300, 22), T("bar_breath"))
local tensionFrame, tensionFill, tensionLabel =
	makeBar(UDim2.new(0.5, -150, 0, 52), UDim2.fromOffset(300, 26), T("bar_tension"))
local redZone = Instance.new("Frame")
redZone.BackgroundColor3 = Color3.fromRGB(200, 40, 40)
redZone.BackgroundTransparency = 0.2
redZone.BorderSizePixel = 0
redZone.Position = UDim2.fromScale(0.85, 0)
redZone.Size = UDim2.fromScale(0.15, 1)
redZone.ZIndex = 2
redZone.Parent = tensionFrame
local lineFrame, lineFill, lineLabel =
	makeBar(UDim2.new(0.5, -150, 0, 82), UDim2.fromOffset(300, 18), T("bar_line"))

local swallowLabel = makeLabel(UDim2.new(0.5, -170, 0.32, 0), UDim2.fromOffset(340, 70), 24)
swallowLabel.Visible = false
local toast = makeLabel(UDim2.new(0.5, -190, 0.2, 0), UDim2.fromOffset(380, 56), 20)
toast.Visible = false
local help = makeLabel(UDim2.new(0.5, -230, 1, -160), UDim2.fromOffset(460, 60), 15)

local actionButton = Instance.new("TextButton")
actionButton.BackgroundColor3 = Color3.fromRGB(60, 200, 90)
actionButton.BackgroundTransparency = 0.3
actionButton.BorderSizePixel = 0
actionButton.TextColor3 = grey(255)
actionButton.Font = Enum.Font.FredokaOne
actionButton.TextSize = 26
actionButton.TextWrapped = true
actionButton.Position = UDim2.new(1, -172, 1, -172)
actionButton.Size = UDim2.fromOffset(150, 150)
actionButton.Parent = gui
corner(actionButton)
actionButton:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.5, 0)

-- Codex panel: a card per species with its fish in 3D (a black silhouette
-- until caught), name, rarity, the three entries (normal, giant, shiny),
-- count and best weight. Tapping a caught species puts it in the aquarium
-- or takes it off.
local albumPanel = Instance.new("Frame")
albumPanel.BackgroundColor3 = Color3.fromRGB(28, 32, 48)
albumPanel.BackgroundTransparency = 0.02
albumPanel.BorderSizePixel = 0
albumPanel.AnchorPoint = Vector2.new(0.5, 0.5)
albumPanel.Position = UDim2.fromScale(0.5, 0.53)
albumPanel.Size = UDim2.fromScale(0.74, 0.8)
albumPanel.Visible = false
albumPanel.ZIndex = 10
albumPanel.Parent = gui
corner(albumPanel)
local albumSize = Instance.new("UISizeConstraint")
albumSize.MaxSize = Vector2.new(820, 600)
albumSize.Parent = albumPanel
local albumHeader = Instance.new("TextLabel")
albumHeader.BackgroundTransparency = 1
albumHeader.Font = Enum.Font.FredokaOne
albumHeader.TextSize = 26
albumHeader.TextColor3 = grey(255)
albumHeader.Position = UDim2.fromOffset(0, 6)
albumHeader.Size = UDim2.new(1, 0, 0, 38)
albumHeader.ZIndex = 11
albumHeader.Parent = albumPanel
local albumClose = Instance.new("TextButton")
albumClose.BackgroundColor3 = Color3.fromRGB(235, 70, 70)
albumClose.BorderSizePixel = 0
albumClose.Font = Enum.Font.FredokaOne
albumClose.TextSize = 22
albumClose.TextColor3 = grey(255)
albumClose.Text = "X"
albumClose.AnchorPoint = Vector2.new(1, 0)
albumClose.Position = UDim2.new(1, -8, 0, 8)
albumClose.Size = UDim2.fromOffset(40, 40)
albumClose.ZIndex = 12
albumClose.Parent = albumPanel
corner(albumClose)
local albumGrid = Instance.new("ScrollingFrame")
albumGrid.BackgroundTransparency = 1
albumGrid.BorderSizePixel = 0
albumGrid.Position = UDim2.fromOffset(10, 52)
albumGrid.Size = UDim2.new(1, -20, 1, -62)
albumGrid.ScrollBarThickness = 6
albumGrid.AutomaticCanvasSize = Enum.AutomaticSize.Y
albumGrid.CanvasSize = UDim2.new()
albumGrid.ZIndex = 11
albumGrid.Parent = albumPanel
local albumLayout = Instance.new("UIGridLayout")
albumLayout.CellSize = UDim2.fromOffset(150, 196)
albumLayout.CellPadding = UDim2.fromOffset(8, 8)
albumLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
albumLayout.SortOrder = Enum.SortOrder.LayoutOrder
albumLayout.Parent = albumGrid

type CodexCard = {
	card: TextButton,
	parts: { BasePart },
	colors: { [BasePart]: Color3 },
	materials: { [BasePart]: Enum.Material },
	lights: { Light },
	name: TextLabel,
	rarity: TextLabel,
	marks: TextLabel,
	info: TextLabel,
	caught: boolean?,
}
local albumCards: { [string]: CodexCard } = {}

local function codexLabel(parent: GuiObject, y: number, height: number, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = size
	label.TextWrapped = true
	label.TextColor3 = grey(255)
	label.Position = UDim2.fromOffset(4, y)
	label.Size = UDim2.new(1, -8, 0, height)
	label.ZIndex = 13
	label.Parent = parent
	return label
end

for order, species in Species.list do
	local card = Instance.new("TextButton")
	card:SetAttribute("NoStyle", true)
	card.Text = ""
	card.AutoButtonColor = true
	card.LayoutOrder = order
	card.BackgroundColor3 = Color3.fromRGB(52, 58, 84)
	card.BorderSizePixel = 0
	card.ZIndex = 12
	card.Parent = albumGrid
	corner(card)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = grey(15)
	stroke.Thickness = 3
	stroke.Parent = card

	local view = Instance.new("ViewportFrame")
	view.BackgroundColor3 = Color3.fromRGB(70, 150, 210)
	view.BorderSizePixel = 0
	view.Position = UDim2.fromOffset(6, 6)
	view.Size = UDim2.new(1, -12, 0, 92)
	view.Ambient = Color3.fromRGB(170, 170, 180)
	view.LightColor = grey(255)
	view.ZIndex = 13
	view.Parent = card
	corner(view)
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(grey(255), grey(160))
	shade.Rotation = 90
	shade.Parent = view

	-- The fish, built by the same code as in the water.
	local fish = buildFish(1, lookOf(species))
	placeFish(fish, CFrame.new() * CFrame.Angles(0, math.rad(-20), 0), 1, 0.25, 0.3, 0.3)
	local model = Instance.new("Model")
	local parts, colors, materials, lights = {}, {}, {}, {}
	for _, fishPart in fish.all do
		fishPart.Parent = model
		table.insert(parts, fishPart)
		colors[fishPart] = fishPart.Color
		materials[fishPart] = fishPart.Material
		for _, item in fishPart:GetChildren() do
			if item:IsA("Light") then
				table.insert(lights, item)
			end
		end
	end
	model.Parent = view
	local box, size = model:GetBoundingBox()
	local viewCamera = Instance.new("Camera")
	viewCamera.FieldOfView = 35
	local distance = math.max(size.X, size.Y * 1.6) * 1.55 + 0.8
	viewCamera.CFrame =
		CFrame.lookAt(box.Position + Vector3.new(0, distance * 0.15, distance), box.Position)
	viewCamera.Parent = view
	view.CurrentCamera = viewCamera

	albumCards[species.id] = {
		card = card,
		parts = parts,
		colors = colors,
		materials = materials,
		lights = lights,
		name = codexLabel(card, 100, 22, 15),
		rarity = codexLabel(card, 121, 16, 12),
		marks = codexLabel(card, 138, 22, 17),
		info = codexLabel(card, 160, 30, 12),
	}
	card.Activated:Connect(function()
		if progress and progress.album[species.id] then
			inputRemote:FireServer("display", species.id)
		end
	end)
end

local function onDisplay(speciesId: string): boolean
	for _, slot in (progress and progress.tank) or {} do
		if slot.species == speciesId then
			return true
		end
	end
	return false
end

local function refreshAlbum()
	albumHeader.Text = T("codex_title", {
		count = if progress then Progress.codexCount(progress) else 0,
		total = Progress.CODEX_TOTAL,
	})
	for _, species in Species.list do
		local card = albumCards[species.id]
		local entry = progress and progress.album[species.id]
		local caught = entry ~= nil
		if card.caught ~= caught then
			card.caught = caught
			-- A black silhouette until the first catch.
			for _, fishPart in card.parts do
				fishPart.Color = if caught then card.colors[fishPart] else grey(18)
				fishPart.Material = if caught
					then card.materials[fishPart]
					else Enum.Material.SmoothPlastic
			end
			for _, light in card.lights do
				light.Enabled = caught
			end
		end
		local sizeName = T("size_" .. species.size)
		if entry then
			local rank = Progress.rarity(species.id, "normal")
			card.name.Text = species.name
			card.rarity.Text = T("rarity_" .. rank) .. " · " .. sizeName
			card.rarity.TextColor3 = rgb(Progress.RARITY[rank].color)
			card.marks.Text = table.concat({
				"●",
				if entry.giant then "◆" else "◇",
				if entry.shiny then "✦" else "✧",
				if onDisplay(species.id) then "★" else "",
			}, " ")
			card.marks.TextColor3 = if entry.shiny
				then Color3.fromRGB(255, 225, 90)
				elseif entry.giant then Color3.fromRGB(140, 220, 255)
				else grey(255)
			card.info.Text = T("codex_info", { count = entry.count, kg = kg(entry.bestKg) })
			card.card.BackgroundColor3 = rgb(species.color):Lerp(Color3.fromRGB(40, 44, 64), 0.55)
		else
			card.name.Text = "???"
			card.rarity.Text = spotName(species.spot) .. " · " .. sizeName
			card.rarity.TextColor3 = grey(180)
			card.marks.Text = "◇ ◇ ◇"
			card.marks.TextColor3 = grey(110)
			card.info.Text = T("codex_hint")
			card.card.BackgroundColor3 = Color3.fromRGB(44, 48, 66)
		end
	end
end

albumClose.Activated:Connect(function()
	albumPanel.Visible = false
end)

-- Aquarium: a list of the players here, and a tank drawn in 2D where the
-- owner's fish swim back and forth.
local visitPanel = Instance.new("Frame")
visitPanel.BackgroundColor3 = grey(25)
visitPanel.BackgroundTransparency = 0.1
visitPanel.BorderSizePixel = 0
visitPanel.Position = UDim2.new(0, ICON_SIZE + 24, 0.5, -60)
visitPanel.Size = UDim2.fromOffset(250, 0)
visitPanel.AutomaticSize = Enum.AutomaticSize.Y
visitPanel.Visible = false
visitPanel.ZIndex = 12
visitPanel.Parent = gui
corner(visitPanel)
local visitLayout = Instance.new("UIListLayout")
visitLayout.Padding = UDim.new(0, 6)
visitLayout.SortOrder = Enum.SortOrder.LayoutOrder
visitLayout.Parent = visitPanel
local visitPadding = Instance.new("UIPadding")
visitPadding.PaddingTop, visitPadding.PaddingBottom, visitPadding.PaddingLeft, visitPadding.PaddingRight =
	UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
visitPadding.Parent = visitPanel

local tankPanel = Instance.new("Frame")
tankPanel.AnchorPoint = Vector2.new(0.5, 0.5)
tankPanel.Position = UDim2.fromScale(0.5, 0.5)
tankPanel.Size = UDim2.fromScale(0.86, 0.8)
tankPanel.BackgroundColor3 = Color3.fromRGB(40, 120, 170)
tankPanel.BorderSizePixel = 0
tankPanel.ClipsDescendants = true
tankPanel.Visible = false
tankPanel.ZIndex = 20
tankPanel.Parent = gui
corner(tankPanel)
local tankSand = Instance.new("Frame")
tankSand.BackgroundColor3 = Color3.fromRGB(220, 200, 150)
tankSand.BorderSizePixel = 0
tankSand.Position = UDim2.fromScale(0, 0.9)
tankSand.Size = UDim2.fromScale(1, 0.1)
tankSand.ZIndex = 21
tankSand.Parent = tankPanel
local tankTitle = Instance.new("TextLabel")
tankTitle.BackgroundTransparency = 1
tankTitle.Font = Enum.Font.FredokaOne
tankTitle.TextSize = 18
tankTitle.TextColor3 = grey(255)
tankTitle.TextStrokeTransparency = 0.5
tankTitle.TextXAlignment = Enum.TextXAlignment.Left
tankTitle.Position = UDim2.fromOffset(14, 8)
tankTitle.Size = UDim2.new(1, -330, 0, 36)
tankTitle.ZIndex = 24
tankTitle.Parent = tankPanel
local likeButton = Instance.new("TextButton")
likeButton.BackgroundColor3 = Color3.fromRGB(250, 120, 150)
likeButton.BorderSizePixel = 0
likeButton.Font = Enum.Font.FredokaOne
likeButton.TextSize = 14
likeButton.TextColor3 = grey(255)
likeButton.TextWrapped = true
likeButton.AnchorPoint = Vector2.new(1, 0)
likeButton.Position = UDim2.new(1, -110, 0, 8)
likeButton.Size = UDim2.fromOffset(200, 36)
likeButton.ZIndex = 24
likeButton.Parent = tankPanel
corner(likeButton)
local closeButton = Instance.new("TextButton")
closeButton.BackgroundColor3 = grey(240)
closeButton.BorderSizePixel = 0
closeButton.Font = Enum.Font.FredokaOne
closeButton.TextSize = 14
closeButton.TextColor3 = grey(255)
closeButton.AnchorPoint = Vector2.new(1, 0)
closeButton.Position = UDim2.new(1, -8, 0, 8)
closeButton.Size = UDim2.fromOffset(94, 36)
closeButton.Text = T("close")
closeButton.ZIndex = 24
closeButton.Parent = tankPanel
corner(closeButton)
local decorButton = Instance.new("TextButton")
decorButton.BackgroundColor3 = Color3.fromRGB(150, 240, 150)
decorButton.BorderSizePixel = 0
decorButton.Font = Enum.Font.FredokaOne
decorButton.TextSize = 14
decorButton.TextColor3 = grey(255)
decorButton.AnchorPoint = Vector2.new(1, 0)
decorButton.Position = UDim2.new(1, -110, 0, 8)
decorButton.Size = UDim2.fromOffset(200, 36)
decorButton.Text = T("decor_button")
decorButton.ZIndex = 24
decorButton.Parent = tankPanel
corner(decorButton)

-- The decoration catalog, opened from your own tank.
local decorPanel = Instance.new("ScrollingFrame")
decorPanel.BackgroundColor3 = grey(25)
decorPanel.BackgroundTransparency = 0.05
decorPanel.BorderSizePixel = 0
decorPanel.AnchorPoint = Vector2.new(1, 0)
decorPanel.Position = UDim2.new(1, -8, 0, 52)
decorPanel.Size = UDim2.new(0, 300, 1, -60)
decorPanel.ScrollBarThickness = 6
decorPanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
decorPanel.CanvasSize = UDim2.new()
decorPanel.Visible = false
decorPanel.ZIndex = 30
decorPanel.Parent = tankPanel
corner(decorPanel)
local decorLayout = Instance.new("UIListLayout")
decorLayout.Padding = UDim.new(0, 5)
decorLayout.SortOrder = Enum.SortOrder.LayoutOrder
decorLayout.Parent = decorPanel
local decorPadding = Instance.new("UIPadding")
decorPadding.PaddingTop, decorPadding.PaddingBottom, decorPadding.PaddingLeft, decorPadding.PaddingRight =
	UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
decorPadding.Parent = decorPanel
local decorHeader = Instance.new("TextLabel")
decorHeader.BackgroundTransparency = 1
decorHeader.Font = Enum.Font.FredokaOne
decorHeader.TextSize = 15
decorHeader.TextColor3 = grey(255)
decorHeader.Size = UDim2.new(1, 0, 0, 26)
decorHeader.LayoutOrder = 0
decorHeader.ZIndex = 31
decorHeader.Parent = decorPanel
local decorRows: { [string]: TextButton } = {}
local paintMode: string? = nil -- paint picked, waiting for a tap on a fish
for order, item in Decor.ITEMS do
	local row = Instance.new("TextButton")
	row.LayoutOrder = order
	row.BorderSizePixel = 0
	row.Font = Enum.Font.FredokaOne
	row.TextSize = 13
	row.TextWrapped = true
	row.Size = UDim2.new(1, 0, 0, 40)
	row.ZIndex = 31
	row.Parent = decorPanel
	corner(row)
	decorRows[item.id] = row
	row.Activated:Connect(function()
		local owned = progress
			and progress.decor
			and progress.decor.owned
			and progress.decor.owned[item.id]
		if owned and item.kind == "paint" then
			paintMode = item.id
			decorPanel.Visible = false
			showToast(T("paint_pick", { name = T("decor_" .. item.id) }), 3)
		elseif owned then
			inputRemote:FireServer("decor", item.id)
		elseif item.premium then
			inputRemote:FireServer("shop", Shop.productFor(item.id), "decor")
		elseif item.exclusive then
			showToast(
				T(
					"decor_exclusive",
					{ name = T("decor_" .. item.id), spot = spotName(item.exclusive) }
				),
				2.5
			)
		else
			inputRemote:FireServer("buy", item.id)
		end
	end)
end

local function refreshDecor()
	local decor = (progress and progress.decor) or {}
	local owned = decor.owned or {}
	local shown = decor.shown or {}
	decorHeader.Text = T("decor_title", { pearls = if progress then progress.pearls or 0 else 0 })
	for _, item in Decor.ITEMS do
		local row = decorRows[item.id]
		local name = T("decor_" .. item.id)
		row.BackgroundColor3 = rgb(item.color)
		row.TextColor3 = grey(255)
		if not owned[item.id] then
			local product = Shop.PRODUCTS[Shop.productFor(item.id) or ""]
			row.Text = if item.exclusive
				then T("decor_exclusive", { name = name, spot = spotName(item.exclusive) })
				elseif product then T("decor_premium", { name = name, robux = product.robux })
				else T("decor_price", { name = name, price = item.price })
			row.BackgroundTransparency = 0.45
		elseif item.kind == "paint" then
			row.Text = T("decor_paint_use", { name = name })
			row.BackgroundTransparency = 0
		elseif item.kind == "background" then
			row.Text = T(
				if decor.background == item.id then "decor_bg_used" else "decor_bg_use",
				{ name = name }
			)
			row.BackgroundTransparency = 0
		else
			row.Text = T(
				if table.find(shown, item.id) then "decor_shown" else "decor_hidden",
				{ name = name }
			)
			row.BackgroundTransparency = 0
		end
	end
end

local tankEmpty = Instance.new("TextLabel")
tankEmpty.BackgroundTransparency = 1
tankEmpty.Font = Enum.Font.FredokaOne
tankEmpty.TextSize = 18
tankEmpty.TextColor3 = grey(255)
tankEmpty.Size = UDim2.fromScale(1, 1)
tankEmpty.Text = T("aquarium_empty")
tankEmpty.ZIndex = 22
tankEmpty.Parent = tankPanel

-- A fish in the tank: a transparent button (tap to paint) holding flat
-- shapes laid out facing right; turning mirrors their x positions.
type TankPart = { frame: GuiObject, x: number, y: number, rotation: number }
type TankFish = {
	root: TextButton,
	parts: { TankPart },
	label: TextLabel,
	width: number,
	y: number,
	speed: number,
	phase: number,
	facing: number,
}
local tankFish: { TankFish } = {}
local tankOrnaments: { Frame } = {}
local TANK_WATER = Color3.fromRGB(40, 120, 170)
local tankOwner = 0

local FISH_WIDTH = { S = 46, M = 62, L = 82, XL = 110 }

local function round(frame: GuiObject, radius: UDim?)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(0.5, 0)
	c.Parent = frame
end

local function shade(frame: GuiObject, bottom: number)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(grey(255), grey(bottom))
	gradient.Rotation = 90
	gradient.Parent = frame
end

-- Bubbles rising in the tank.
local tankBubbles: { Frame } = {}
for index = 1, 9 do
	local bubble = Instance.new("Frame")
	bubble.BackgroundColor3 = grey(255)
	bubble.BackgroundTransparency = 0.55
	bubble.BorderSizePixel = 0
	bubble.AnchorPoint = Vector2.new(0.5, 0.5)
	local size = 6 + (index % 3) * 4
	bubble.Size = UDim2.fromOffset(size, size)
	bubble.ZIndex = 22
	bubble.Parent = tankPanel
	round(bubble)
	local ring = Instance.new("UIStroke")
	ring.Color = grey(255)
	ring.Transparency = 0.3
	ring.Parent = bubble
	table.insert(tankBubbles, bubble)
end

local function clearTank()
	for _, fish in tankFish do
		fish.root:Destroy()
		fish.label:Destroy()
	end
	table.clear(tankFish)
	for _, ornament in tankOrnaments do
		ornament:Destroy()
	end
	table.clear(tankOrnaments)
end

-- Background tint and ornaments standing on the sand.
local function drawDecor(decor)
	local background = decor and decor.background and Decor.byId[decor.background]
	tankPanel.BackgroundColor3 = if background and background.colors
		then grey(255)
		elseif background then rgb(background.color)
		else TANK_WATER
	local oldGradient = tankPanel:FindFirstChildOfClass("UIGradient")
	if oldGradient then
		oldGradient:Destroy()
	end
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	if background and background.colors then
		local keypoints = {}
		for step, color in background.colors do
			table.insert(
				keypoints,
				ColorSequenceKeypoint.new((step - 1) / (#background.colors - 1), rgb(color))
			)
		end
		gradient.Color = ColorSequence.new(keypoints)
	else
		-- Light from above: the water darkens toward the sand.
		gradient.Color = ColorSequence.new(grey(255), grey(150))
	end
	gradient.Parent = tankPanel
	for index, id in (decor and decor.shown) or {} do
		local item = Decor.byId[id]
		if item and item.size then
			local ornament = Instance.new("Frame")
			ornament.BackgroundColor3 = rgb(item.color)
			ornament.BorderSizePixel = 0
			ornament.AnchorPoint = Vector2.new(0.5, 1)
			ornament.Position = UDim2.fromScale((index - 0.5) / Decor.MAX_SHOWN, 0.92)
			ornament.Size = UDim2.fromOffset(item.size[1], item.size[2])
			ornament.ZIndex = 21
			ornament.Parent = tankPanel
			round(
				ornament,
				UDim.new(
					0,
					if item.id == "chest"
							or item.id == "castle"
							or item.id == "royal_castle"
							or item.id == "shipwreck"
						then 6
						else 14
				)
			)
			shade(ornament, 170)
			local outline = Instance.new("UIStroke")
			outline.Color = if item.exclusive
				then grey(255)
				else rgb(item.color):Lerp(grey(0), 0.45)
			outline.Thickness = 2
			outline.Parent = ornament
			table.insert(tankOrnaments, ornament)
		end
	end
end

local function orientFish(fish: TankFish, facing: number)
	fish.facing = facing
	for _, shapePart in fish.parts do
		local x = if facing > 0 then shapePart.x else 1 - shapePart.x
		shapePart.frame.Position = UDim2.fromScale(x, shapePart.y)
		shapePart.frame.Rotation = shapePart.rotation * facing
	end
end

local SPOT_MARKS = { { 0.5, 0.38 }, { 0.62, 0.3 }, { 0.72, 0.56 }, { 0.47, 0.62 } }

local function buildTankFish(entry, index: number): TankFish?
	local species = Species.byId[entry.species]
	if not species then
		return nil
	end
	local fishWidth = (FISH_WIDTH[species.size] or 50)
		* (if entry.variant == "giant" then 1.3 else 1)
	local bodyW, bodyH = fishWidth * species.stretch, fishWidth * 0.55
	local paint = entry.paint and Decor.byId[entry.paint]
	local color, fin = rgb(species.color), rgb(if paint then paint.fin else species.fin)

	local root = Instance.new("TextButton")
	root:SetAttribute("NoStyle", true)
	root.Text = ""
	root.AutoButtonColor = false
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Size = UDim2.fromOffset(bodyW * 1.45, bodyH * 1.45)
	root.ZIndex = 23
	root.Parent = tankPanel

	local parts: { TankPart } = {}
	local function shape(
		parent: GuiObject,
		fill: Color3,
		x: number,
		y: number,
		size: UDim2,
		z: number,
		rotation: number?,
		radius: UDim?
	): Frame
		local frame = Instance.new("Frame")
		frame.BackgroundColor3 = fill
		frame.BorderSizePixel = 0
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Size = size
		frame.ZIndex = 23 + z -- the HUD sorts ZIndex globally
		frame.Parent = parent
		round(frame, radius or UDim.new(0, 3)) -- blocky, like the fish in the water
		table.insert(parts, { frame = frame, x = x, y = y, rotation = rotation or 0 })
		return frame
	end

	for _, side in { -1, 1 } do
		shape(root, fin, 0.17, 0.5 + side * 0.13, UDim2.fromScale(0.3, 0.2), 1, side * 35)
	end
	shape(root, fin, 0.55, 0.24, UDim2.fromOffset(bodyH * 0.5, bodyH * 0.5), 1, 45, UDim.new(0, 4))
	local body =
		shape(root, if paint then grey(255) else color, 0.6, 0.5, UDim2.fromScale(0.69, 0.69), 2)
	if paint then
		local keypoints = {}
		for step, value in paint.colors do
			table.insert(
				keypoints,
				ColorSequenceKeypoint.new((step - 1) / (#paint.colors - 1), rgb(value))
			)
		end
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(keypoints)
		gradient.Rotation = 30
		gradient.Parent = body
	else
		shade(body, 185)
	end
	local outline = Instance.new("UIStroke")
	outline.Color = if entry.variant == "shiny"
		then Color3.fromRGB(255, 230, 120)
		else color:Lerp(grey(0), 0.5)
	outline.Thickness = if entry.variant == "shiny" then 3 else 1.5
	outline.Parent = body
	shape(root, color:Lerp(grey(255), 0.5), 0.63, 0.66, UDim2.fromScale(0.48, 0.28), 3)

	local markColor = fin
	if species.pattern == "stripes" then
		for _, x in { 0.47, 0.58, 0.69 } do
			shape(root, markColor, x, 0.5, UDim2.fromScale(0.045, 0.52), 3)
		end
	elseif species.pattern == "band" then
		shape(root, markColor, 0.58, 0.5, UDim2.fromScale(0.55, 0.09), 3)
	elseif species.pattern == "spots" then
		for _, at in SPOT_MARKS do
			shape(
				root,
				markColor:Lerp(grey(255), 0.25),
				at[1],
				at[2],
				UDim2.fromOffset(bodyH * 0.16, bodyH * 0.16),
				3
			)
		end
	end
	shape(root, fin, 0.62, 0.63, UDim2.fromScale(0.16, 0.1), 4, 25)

	local eyeSize = bodyH * (if species.extra == "bigeye" then 0.42 else 0.3)
	local eye = shape(root, grey(255), 0.82, 0.42, UDim2.fromOffset(eyeSize, eyeSize), 5)
	shape(eye, grey(20), 0.62, 0.5, UDim2.fromScale(0.55, 0.55), 6)
	shape(eye, grey(255), 0.7, 0.35, UDim2.fromScale(0.2, 0.2), 7)
	shape(
		root,
		grey(30),
		0.94,
		0.57,
		UDim2.fromScale(0.06, if species.extra == "bigmouth" then 0.08 else 0.04),
		5
	)
	if species.extra == "lure" then
		shape(root, fin, 0.92, 0.08, UDim2.fromOffset(bodyH * 0.22, bodyH * 0.22), 5)
	elseif species.extra == "crown" then
		for _, x in { 0.68, 0.76, 0.84 } do
			shape(
				root,
				Color3.fromRGB(250, 210, 70),
				x,
				0.2,
				UDim2.fromOffset(bodyH * 0.14, bodyH * 0.14),
				1,
				45,
				UDim.new(0, 2)
			)
		end
	end

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 12
	label.TextColor3 = rgb(Progress.RARITY[entry.rarity].color)
	label.TextStrokeTransparency = 0.2
	label.Text = string.format("%s · %s kg", species.name, kg(entry.kg))
	label.Size = UDim2.fromOffset(160, 14)
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.ZIndex = 31
	label.Parent = tankPanel

	local speciesId = entry.species
	root.Activated:Connect(function()
		if paintMode and tankOwner == player.UserId then
			inputRemote:FireServer("paint", speciesId, paintMode)
			paintMode = nil
		end
	end)

	local fish: TankFish = {
		root = root,
		parts = parts,
		label = label,
		width = bodyW,
		y = 0.2 + 0.62 * ((index - 1) % 6) / 5,
		speed = 0.25 + (index % 5) * 0.06,
		phase = index * 1.7,
		facing = 1,
	}
	orientFish(fish, 1)
	return fish
end

local function showTank(view)
	clearTank()
	tankOwner = view.owner
	tankTitle.Text =
		T("aquarium_title", { name = view.name, beauty = view.beauty, likes = view.likes })
	likeButton.Visible = view.owner ~= player.UserId
	decorButton.Visible = view.owner == player.UserId
	decorPanel.Visible = decorPanel.Visible and view.owner == player.UserId
	drawDecor(view.decor)
	likeButton.Text = if view.likedToday
		then T("liked_already")
		else T("like_button", { pearls = Aquarium.LIKE_PEARLS })
	likeButton.AutoButtonColor = not view.likedToday
	tankEmpty.Visible = #view.fish == 0
	for index, entry in view.fish do
		local fish = buildTankFish(entry, index)
		if fish then
			table.insert(tankFish, fish)
		end
	end
	tankPanel.Visible = true
	visitPanel.Visible = false
	albumPanel.Visible = false
end

local function swimTank(time: number)
	for _, fish in tankFish do
		local x = 0.5 + 0.38 * math.sin(time * fish.speed + fish.phase)
		local facing = if math.cos(time * fish.speed + fish.phase) >= 0 then 1 else -1
		if facing ~= fish.facing then
			orientFish(fish, facing)
		end
		local y = fish.y + 0.02 * math.sin(time * 1.3 + fish.phase)
		fish.root.Position = UDim2.fromScale(x, y)
		fish.label.Position = UDim2.new(x, 0, y, fish.width * 0.4)
	end
	for index, bubble in tankBubbles do
		local rise = (time * (0.05 + (index % 3) * 0.02) + index * 0.13) % 1
		bubble.Position = UDim2.fromScale(
			(index * 0.107) % 1 + 0.01 * math.sin(time * 2 + index),
			0.9 - rise * 0.85
		)
	end
end

local function openVisitList()
	for _, child in visitPanel:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for order, other in Players:GetPlayers() do
		local button = Instance.new("TextButton")
		button.LayoutOrder = if other == player then 0 else order
		button.BackgroundColor3 = if other == player
			then Color3.fromRGB(255, 210, 70)
			else grey(235)
		button.BorderSizePixel = 0
		button.Font = Enum.Font.FredokaOne
		button.TextSize = 14
		button.TextColor3 = grey(255)
		button.Size = UDim2.new(1, 0, 0, 36)
		button.Text = if other == player then T("my_aquarium") else other.DisplayName
		button.ZIndex = 13
		button.Parent = visitPanel
		corner(button)
		button.Activated:Connect(function()
			inputRemote:FireServer("visit", other.UserId)
		end)
	end
	visitPanel.Visible = true
end

-- One big panel at a time: opening one closes the others.
local function closePanels()
	albumPanel.Visible = false
	shopPanel.Visible = false
	visitPanel.Visible = false
	if tankPanel.Visible then
		tankPanel.Visible = false
		decorPanel.Visible = false
		paintMode = nil
		clearTank()
	end
end

closeOtherPanels = closePanels

albumButton.Activated:Connect(function()
	local open = not albumPanel.Visible
	closePanels()
	albumPanel.Visible = open
	if open then
		refreshAlbum()
	end
end)

aquariumButton.Activated:Connect(function()
	local open = not visitPanel.Visible
	closePanels()
	if open then
		openVisitList()
	end
end)

decorButton.Activated:Connect(function()
	decorPanel.Visible = not decorPanel.Visible
	if decorPanel.Visible then
		refreshDecor()
	end
end)

closeButton.Activated:Connect(function()
	tankPanel.Visible = false
	decorPanel.Visible = false
	paintMode = nil
	clearTank()
end)

likeButton.Activated:Connect(function()
	if tankOwner ~= 0 and tankOwner ~= player.UserId then
		inputRemote:FireServer("like", tankOwner)
	end
end)

-- Floating thumbstick on the left half of the screen.
local stickBase = Instance.new("Frame")
stickBase.BackgroundColor3 = grey(20)
stickBase.BackgroundTransparency = 0.6
stickBase.BorderSizePixel = 0
stickBase.Size = UDim2.fromOffset(130, 130)
stickBase.AnchorPoint = Vector2.new(0.5, 0.5)
stickBase.Visible = false
stickBase.Parent = gui
local stickCorner = Instance.new("UICorner")
stickCorner.CornerRadius = UDim.new(0.5, 0)
stickCorner.Parent = stickBase
local stickKnob = Instance.new("Frame")
stickKnob.BackgroundColor3 = grey(240)
stickKnob.BackgroundTransparency = 0.2
stickKnob.BorderSizePixel = 0
stickKnob.Size = UDim2.fromOffset(56, 56)
stickKnob.AnchorPoint = Vector2.new(0.5, 0.5)
stickKnob.Position = UDim2.fromScale(0.5, 0.5)
stickKnob.Parent = stickBase
local knobCorner = Instance.new("UICorner")
knobCorner.CornerRadius = UDim.new(0.5, 0)
knobCorner.Parent = stickKnob

local toastUntil = 0
local helpUntil = 12
local sessionSeconds = 0

showToast = function(text: string, seconds: number?)
	toast.Text = text
	toast.Visible = true
	toastUntil = os.clock() + (seconds or 1.6)
end

--------------------------------------------------------------------------------
-- Input
--------------------------------------------------------------------------------

local stickInput: InputObject? = nil
local stickOrigin = Vector2.zero
local stickVector = Vector2.zero
local STICK_RADIUS = 60

local reelHeld = false
local reelKeyHeld = false
local reelSent = false

local drawnFish = {}
local drawnBait = { x = 0, y = 0 }

local function currentSpot(): number
	return if latest then latest.spot else 1
end

local function grabTarget(): number
	local reach = Fishing.SPOTS[currentSpot()].reach
	local best, bestDistance = 0, math.huge
	for _, fish in drawnFish do
		local distance = Fishing.reachDistance(fish, drawnBait, reach)
		if distance and distance < bestDistance then
			best, bestDistance = fish.id, distance
		end
	end
	return best
end

local function pressAction()
	if not latest then
		return
	end
	if myRole == "bait" then
		if latest.phase == "hooked" and latest.swallowed then
			inputRemote:FireServer("tickle")
		elseif latest.phase == "free" then
			inputRemote:FireServer("grab", grabTarget(), rtt + Net.INTERP)
		end
	elseif myRole == "rod" then
		reelHeld = true
	end
end

actionButton.InputBegan:Connect(function(input)
	if
		input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1
	then
		pressAction()
	end
end)
actionButton.InputEnded:Connect(function(input)
	if
		input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1
	then
		reelHeld = false
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if input.UserInputType == Enum.UserInputType.Touch then
		if
			not processed
			and stickInput == nil
			and mySession ~= 0
			and input.Position.X < camera.ViewportSize.X * 0.5
		then
			stickInput = input
			stickOrigin = Vector2.new(input.Position.X, input.Position.Y)
			stickVector = Vector2.zero
			stickBase.Position = UDim2.fromOffset(stickOrigin.X, stickOrigin.Y)
			stickKnob.Position = UDim2.fromScale(0.5, 0.5)
			stickBase.Visible = true
		end
		return
	end
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E then
		if myRole == "rod" then
			reelKeyHeld = true
		else
			pressAction()
		end
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if input == stickInput then
		local delta = Vector2.new(input.Position.X, input.Position.Y) - stickOrigin
		if delta.Magnitude > STICK_RADIUS then
			delta = delta.Unit * STICK_RADIUS
		end
		stickKnob.Position = UDim2.new(0.5, delta.X, 0.5, delta.Y)
		stickVector = Vector2.new(delta.X, -delta.Y) / STICK_RADIUS
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input == stickInput then
		stickInput = nil
		stickVector = Vector2.zero
		stickBase.Visible = false
	end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E then
		reelKeyHeld = false
	end
end)

local function keyboardVector(): Vector2
	local x, y = 0, 0
	if
		UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left)
	then
		x -= 1
	end
	if
		UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right)
	then
		x += 1
	end
	if
		UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up)
	then
		y += 1
	end
	if
		UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
	then
		y -= 1
	end
	return Vector2.new(x, y)
end

local function stickMove(): Vector2
	local move = stickVector + keyboardVector()
	return if move.Magnitude > 1 then move.Unit else move
end

roleButton.Activated:Connect(function()
	if latest and latest.phase == "hooked" then
		showToast(T("not_while_hooked"), 1.2)
		return
	end
	inputRemote:FireServer("swap")
end)

leaveButton.Activated:Connect(function()
	inputRemote:FireServer("leave")
end)

islandButton.Activated:Connect(function()
	inputRemote:FireServer("stop")
end)

-- Island or fishing: the island uses Roblox's character, camera and
-- controls; fishing shows the side-view pond and parks the character.
local controls = nil
task.spawn(function()
	local ok, module = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule") :: any)
	end)
	if ok and module then
		controls = module:GetControls()
		if mySession ~= 0 then
			controls:Disable()
		end
	end
end)

local fishingOnly: { GuiObject } =
	{ roleButton, spotButton, islandButton, roleLabel, hintLabel, actionButton }

-- A splash of water over the screen when diving in or climbing out.
local splash = Instance.new("Frame")
splash.BackgroundColor3 = Color3.fromRGB(30, 110, 180)
splash.BackgroundTransparency = 1
splash.BorderSizePixel = 0
splash.Size = UDim2.fromScale(1, 1)
splash.ZIndex = 200
splash.Active = false
splash:SetAttribute("NoStyle", true)
splash.Parent = gui

local function playSplash()
	splash.BackgroundTransparency = 0
	TweenService
		:Create(splash, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
		:Play()
end

local function setMode(fishing: boolean)
	playSplash()
	Scene.setVisible(fishing)
	world.Parent = if fishing then Workspace else nil
	if controls then
		if fishing then
			controls:Disable()
		else
			controls:Enable()
		end
	end
	for _, item in fishingOnly do
		item.Visible = fishing
	end
	if not fishing then
		stickInput = nil
		stickVector = Vector2.zero
		stickBase.Visible = false
		camera.CameraType = Enum.CameraType.Custom
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end
setMode(false)

-- Join prompts on fishers' characters, in the player's language.
Workspace.DescendantAdded:Connect(function(item)
	if item:IsA("ProximityPrompt") and item:GetAttribute("Kind") == "join" then
		item.ActionText = T("prompt_join")
	elseif item:IsA("ProximityPrompt") and item:GetAttribute("Kind") == "visit" then
		item.ActionText = T("prompt_visit")
	elseif item:IsA("TextLabel") and item:GetAttribute("KingSpot") then
		item.Text =
			T("king_title", { spot = string.upper(spotName(item:GetAttribute("KingSpot"))) })
	end
end)

for _, item in Workspace:GetDescendants() do
	if item:IsA("ProximityPrompt") and item:GetAttribute("Kind") == "visit" then
		item.ActionText = T("prompt_visit")
	elseif item:IsA("TextLabel") and item:GetAttribute("KingSpot") then
		item.Text =
			T("king_title", { spot = string.upper(spotName(item:GetAttribute("KingSpot"))) })
	end
end

-- Prompts and signs on the dock in the player's language.
task.spawn(function()
	local lobbyFolder = Workspace:WaitForChild("Lobby", 30)
	if not lobbyFolder then
		return
	end
	for index in Fishing.SPOTS do
		local disc = lobbyFolder:WaitForChild("Spot" .. index, 10)
		local prompt = disc and disc:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.ActionText = T("prompt_fish")
			prompt.ObjectText = spotName(index)
		end
	end
end)

lagButton.Activated:Connect(function()
	lagIndex = lagIndex % #Net.LAG_STEPS + 1
	inputRemote:FireServer("lag", Net.LAG_STEPS[lagIndex])
end)

-- Next open spot, or how far the next locked one is.
local function lockedHint(spot: number): string
	for _, rule in Progress.UNLOCK do
		if rule.spot == spot then
			local have = if progress then Progress.speciesAt(progress, rule.from) else 0
			return T("spot_locked", {
				gear = T("gear_" .. rule.spot),
				have = math.min(have, rule.need),
				need = rule.need,
				spot = spotName(rule.from),
			})
		end
	end
	return ""
end

spotButton.Activated:Connect(function()
	if latest and latest.phase == "hooked" then
		showToast(T("not_while_hooked"), 1.2)
		return
	end
	local here = currentSpot()
	for step = 1, #Fishing.SPOTS do
		local spot = (here - 1 + step) % #Fishing.SPOTS + 1
		if progress and progress.open[spot] then
			if spot ~= here then
				inputRemote:FireServer("spot", spot)
			end
			return
		end
	end
	showToast(T("deeper_spots", { hint = lockedHint(here % #Fishing.SPOTS + 1) }), 2.5)
end)

for _, button in joinButtons do
	button.Activated:Connect(function()
		local id = button:GetAttribute("SessionId")
		if id then
			inputRemote:FireServer("join", id)
		end
	end)
end

--------------------------------------------------------------------------------
-- Server messages
--------------------------------------------------------------------------------

local function speciesName(id: string?): string
	local species = id and Species.byId[id]
	return if species then species.name else T("fish")
end

-- " · SHINY GIANT" after a fish name, or nothing.
local function tags(shiny: boolean?, giant: boolean?): string
	local list = {}
	if shiny then
		table.insert(list, T("tag_shiny"))
	end
	if giant then
		table.insert(list, T("tag_giant"))
	end
	return if #list > 0 then " · " .. table.concat(list, " ") else ""
end

local ESCAPE_KEYS = {
	snap = "escape_snap",
	deep = "escape_deep",
	swallowed = "escape_swallowed",
	shark = "escape_shark",
}

local function handleEvents(events)
	for _, event in events do
		if event.type == "grab" then
			showToast(
				T(
					"hooked",
					{ name = speciesName(event.species), tags = tags(event.shiny, event.giant) }
				),
				1.2
			)
		elseif event.type == "miss" then
			showToast(T("missed"), 1)
		elseif event.type == "escape" then
			showToast(T(ESCAPE_KEYS[event.reason] or "escape_other"), 2)
		elseif event.type == "breath" then
			showToast(T("out_of_breath"), 1.6)
		elseif event.type == "eaten" then
			showToast(T("chomp"), 2)
		elseif event.type == "spit" then
			showToast(T("spat_out"), 1.6)
		elseif event.type == "swallow" then
			showToast(T("swallowed"), 1)
		end
	end
end

-- After a few catches with the robot, suggest inviting a friend once.
local robotCatches = 0

local function onCatch(info)
	if partnerName == "" then
		robotCatches += 1
		if robotCatches == 3 then
			task.delay(4, function()
				showToast(T("invite_nudge"), 4)
			end)
		end
	end
	local parts = {
		T("caught", {
			name = speciesName(info.species),
			tags = tags(info.shiny, info.giant),
			kg = kg(info.kg),
			rarity = T("rarity_" .. (info.rarity or 1)),
			pearls = info.pearls or 0,
		}),
	}
	if info.revenge then
		table.insert(parts, T("revenge"))
	end
	if info.newSpecies then
		table.insert(parts, T("new_species"))
	elseif info.newVariant then
		table.insert(parts, T("new_variant", { variant = T("tag_" .. info.newVariant) }))
	end
	if info.serverRecord then
		table.insert(parts, T("server_record"))
	elseif info.record then
		table.insert(parts, T("your_best"))
	end
	showToast(table.concat(parts, "  "), 3)
	if info.opened then
		task.delay(3, function()
			showToast(
				T("gear_earned", { gear = T("gear_" .. info.opened), spot = spotName(info.opened) }),
				4
			)
		end)
	end
end

local function applyLobby(list, best)
	lobby = list
	serverBest = best or {}
	local me = player.UserId
	local session, role, partner = 0, nil, ""
	for _, entry in list do
		if entry.bait == me then
			session, role, partner = entry.id, "bait", entry.rodName
		elseif entry.rod == me then
			session, role, partner = entry.id, "rod", entry.baitName
		end
		if entry.bait == me or entry.rod == me then
			Scene.setSeats(entry.bait, entry.rod)
			Scene.setGear(entry.costume, entry.line)
		end
	end
	if session ~= mySession then
		local wasFishing = mySession ~= 0
		mySession = session
		resetView()
		helpUntil = sessionSeconds + 12
		if wasFishing ~= (session ~= 0) then
			setMode(session ~= 0)
		end
	end
	if role ~= myRole then
		myRole = role
		predicted = nil
		reelHeld, reelKeyHeld = false, false
		helpUntil = sessionSeconds + 12
	end
	if partner ~= partnerName then
		if partner ~= "" then
			showToast(T("partner_joined", { name = partner }), 2)
		elseif partnerName ~= "" then
			showToast(T("partner_left", { name = partnerName }), 2)
		end
		partnerName = partner
	end
end

eventRemote.OnClientEvent:Connect(function(kind, payload, extra)
	if kind == "lobby" then
		applyLobby(payload, extra)
	elseif kind == "events" then
		handleEvents(payload)
	elseif kind == "progress" then
		progress = payload
		if albumPanel.Visible then
			refreshAlbum()
		end
		if decorPanel.Visible then
			refreshDecor()
		end
		if shopPanel.Visible then
			refreshShop()
		end
	elseif kind == "catch" then
		onCatch(payload)
	elseif kind == "aquarium" then
		showTank(payload)
	elseif kind == "display" then
		local key = (
			{ added = "display_added", removed = "display_removed", full = "display_full" }
		)[payload]
		if key then
			showToast(T(key), 2)
		end
	elseif kind == "decorResult" then
		local key = ({
			bought = if string.sub(payload.id, 1, 6) == "paint_"
				then "paint_bought"
				else "decor_bought",
			poor = "decor_poor",
			full = "decor_full",
			painted = "paint_done",
			cleared = "paint_cleared",
			not_shown = "paint_not_shown",
			owned = "shop_owned_toast",
			no_fish = "revenge_none",
			equipped = "gear_equipped",
			unequipped = "gear_unequipped",
		})[payload.result]
		if key then
			showToast(T(key, { name = T("decor_" .. payload.id) }), 2)
		end
		if tankPanel.Visible and tankOwner == player.UserId then
			inputRemote:FireServer("visit", player.UserId) -- redraw the tank
		end
	elseif kind == "exclusive" then
		task.delay(3.5, function()
			showToast(
				T(
					"exclusive_earned",
					{ spot = spotName(payload.spot), name = T("decor_" .. payload.id) }
				),
				4
			)
		end)
	elseif kind == "liked" then
		showToast(T("liked_you", { name = payload.name, pearls = payload.pearls }), 3)
	elseif kind == "locked" then
		if Fishing.SPOTS[payload] then
			showToast(lockedHint(payload), 3)
		end
	elseif kind == "marked" then
		task.delay(2, function()
			showToast(T("marked", { name = speciesName(payload.species), kg = kg(payload.kg) }), 3)
			revengeButton.Visible = true
			revengeOfferUntil = os.clock() + 10
			task.delay(10.1, function()
				if os.clock() >= revengeOfferUntil then
					revengeButton.Visible = false
				end
			end)
		end)
	elseif kind == "revengeSoon" then
		showToast(T("revenge_soon", { seconds = payload }), 3)
	end
end)

inputRemote:FireServer("hello")

task.spawn(function()
	local first = true -- the first ping includes the join hitch; skip it
	while true do
		local started = os.clock()
		local ok = pcall(function()
			pingRemote:InvokeServer()
		end)
		if ok and first then
			first = false
		elseif ok then
			rtt = rtt * 0.5 + (os.clock() - started) * 0.5
			inputRemote:FireServer("rtt", rtt)
		end
		task.wait(2)
	end
end)

--------------------------------------------------------------------------------
-- HUD update
--------------------------------------------------------------------------------

local function updateHud()
	if toast.Visible and os.clock() > toastUntil then
		toast.Visible = false
	end
	local fishing = mySession ~= 0
	local partner = if partnerName ~= "" then partnerName else T("robot")
	roleLabel.Text =
		T(if myRole == "bait" then "role_info_bait" else "role_info_rod", { partner = partner })
	leaveButton.Visible = fishing and partnerName ~= ""
	leaveButton.Text = T("leave_button", { name = partnerName })
	lagButton.Text = T("fake_lag", { ms = Net.LAG_STEPS[lagIndex] })

	local spot = currentSpot()
	local nextSpot = spot % #Fishing.SPOTS + 1
	local nextOpen = progress and progress.open[nextSpot]
	spotCaption.Text = spotName(spot)
	hintLabel.Text = if nextOpen
		then T("spot_go_to", { spot = spotName(nextSpot) })
		else lockedHint(nextSpot)
	applyLook(spot)

	local slot = 0
	for _, entry in lobby do
		if entry.id ~= mySession and slot < #joinButtons then
			local host, free = nil, nil
			if entry.bait ~= 0 and entry.rod == 0 then
				host, free = entry.baitName, "rod"
			elseif entry.rod ~= 0 and entry.bait == 0 then
				host, free = entry.rodName, "bait"
			end
			if host then
				slot += 1
				local button = joinButtons[slot]
				button.Visible = true
				button.Text = T("join_button", {
					name = host,
					spot = if Fishing.SPOTS[entry.spot] then spotName(entry.spot) else "?",
					role = T("role_" .. free),
				})
				button:SetAttribute("SessionId", entry.id)
			end
		end
	end
	for index = slot + 1, #joinButtons do
		joinButtons[index].Visible = false
	end

	local best = serverBest[tostring(spot)]
	local mine = progress and progress.best[tostring(spot)]
	recordLabel.Text = T("record", {
		spot = spotName(spot),
		best = if best then T("record_value", { kg = kg(best.kg), names = best.names }) else "-",
		mine = if mine then kg(mine) .. " kg" else "-",
	})

	if not latest then
		breathFrame.Visible, tensionFrame.Visible, lineFrame.Visible = false, false, false
		swallowLabel.Visible = false
		if fishing or not progress then
			statsLabel.Text = T("loading")
		else
			statsLabel.Text = T("stats_short", {
				caught = progress.caught,
				codex = Progress.codexCount(progress),
				total = Progress.CODEX_TOTAL,
				ping = math.floor(rtt * 1000),
			})
			pearlPill.Text = tostring(progress.pearls or 0)
			help.Text = T("help_lobby")
			help.Visible = true
		end
		return
	end
	statsLabel.Text = T("stats_short", {
		caught = if progress then progress.caught else latest.caught,
		codex = if progress then Progress.codexCount(progress) else 0,
		total = Progress.CODEX_TOTAL,
		ping = math.floor(rtt * 1000),
	})
	pearlPill.Text = tostring(if progress then progress.pearls or 0 else 0)

	local hooked = latest.phase == "hooked"
	breathFrame.Visible = latest.phase == "free"
	breathFill.Size = UDim2.fromScale(latest.breath, 1)
	tensionFrame.Visible = hooked
	lineFrame.Visible = hooked
	if hooked then
		tensionFill.Size = UDim2.fromScale(latest.tension, 1)
		tensionFill.BackgroundColor3 = if latest.tension > 0.85
			then Color3.fromRGB(250, 80, 60)
			else Color3.fromRGB(120, 220, 120)
		tensionLabel.Text = T(
			if latest.telling
				then "tension_shaking"
				elseif latest.tension > 0.85 then "tension_let_go"
				else "bar_tension"
		)
		lineFill.Size = UDim2.fromScale(math.clamp(latest.line / WORLD.lineMax, 0, 1), 1)
		lineLabel.Text = T("line_out", { m = math.floor(latest.line) })
	end

	swallowLabel.Visible = hooked and latest.swallowed
	if swallowLabel.Visible then
		swallowLabel.Text = string.format(
			"%s  %d/%d   %.1fs",
			T(if myRole == "bait" then "swallow_bait" else "swallow_rod"),
			math.min(latest.tickles, latest.need),
			latest.need,
			latest.swallowTimer
		)
	end

	local canGrab = myRole == "bait" and latest.phase == "free" and grabTarget() ~= 0
	if myRole == "bait" then
		if hooked and latest.swallowed then
			actionButton.Text = T("action_tickle")
		elseif hooked then
			actionButton.Text = T("action_hold_on")
		else
			actionButton.Text = T(if canGrab then "action_grab_ready" else "action_grab")
		end
		actionButton.BackgroundTransparency = if canGrab then 0 else 0.3
		help.Text = T("help_bait") .. (if spot > 1 then T("help_sharks") else "")
	else
		local reeling = reelHeld or reelKeyHeld
		actionButton.Text = T(if reeling then "action_reeling" else "action_reel")
		actionButton.BackgroundTransparency = if reeling then 0 else 0.3
		help.Text = T("help_rod")
	end
	help.Visible = sessionSeconds < helpUntil
end

local function drawBait(bait, swallowed: boolean, rodReeling: boolean)
	local reeling = if myRole == "rod" then (reelHeld or reelKeyHeld) else rodReeling
	Scene.drawBait(bait, swallowed, reeling, clock)
end

local cameraFocus = Vector3.new(0, -20, 0)

local function updateCamera(dt: number, bait)
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	camera.FieldOfView = 50
	local want = Vector3.new(math.clamp(bait.x, -40, 40), math.clamp(bait.y, -46, -8), 0)
	cameraFocus = cameraFocus:Lerp(want, math.min(1, dt * 3))
	camera.CFrame = CFrame.lookAt(cameraFocus + Vector3.new(0, 4, 82), cameraFocus)
end

--------------------------------------------------------------------------------
-- Frame loop
--------------------------------------------------------------------------------

camera.CameraType = Enum.CameraType.Scriptable

local SEND_EVERY = 1 / Net.SEND_HZ
local sendClock = 0

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 20)
	clock += dt
	sessionSeconds += dt
	if mySession ~= 0 then
		Scene.animate(clock, dt, cameraFocus.X)
	else
		-- Fish in the tanks of the aquarium hall swim back and forth.
		for _, model in CollectionService:GetTagged("TankFish") do
			local home = model:GetAttribute("Home")
			local phase = model:GetAttribute("Phase") or 0
			if typeof(home) == "CFrame" and model:IsA("Model") then
				local swing = math.sin(clock * 0.8 + phase)
				local turn = if math.cos(clock * 0.8 + phase) >= 0 then 0 else math.pi
				model:PivotTo(
					home
						* CFrame.new(swing * 1.9, math.sin(clock * 1.7 + phase) * 0.15, 0)
						* CFrame.Angles(0, turn, 0)
				)
			end
		end
	end

	local move = stickMove()
	sendClock += dt
	if sendClock >= SEND_EVERY then
		sendClock = math.min(sendClock - SEND_EVERY, SEND_EVERY)
		if myRole == "bait" then
			moveSeq += 1
			inputRemote:FireServer("move", move.X, move.Y, moveSeq)
			if predicted then
				predHistory[moveSeq] = { x = predicted.x, y = predicted.y }
			end
		end
	end
	local reeling = myRole == "rod" and (reelHeld or reelKeyHeld)
	if reeling ~= reelSent then
		reelSent = reeling
		inputRemote:FireServer("reel", reeling)
	end

	if predicted and latest and latest.phase == "free" and myRole == "bait" then
		Fishing.moveBait(predicted, move.X, move.Y, dt)
	end

	if latest then
		local target = latest.t + (os.clock() - latest.received) - Net.INTERP
		if not renderT or math.abs(renderT - target) > 0.5 then
			renderT = target
		else
			renderT += dt + (target - renderT) * math.min(1, dt * 2)
		end
		local view = viewAt(renderT :: number)
		local bait = predicted or view.bait
		drawnFish, drawnBait = view.fish, bait
		drawFish(view.fish, latest.spot, latest.telling)
		drawSharks(view.sharks)
		if tankPanel.Visible then
			swimTank(clock)
		end
		drawBait(bait, latest.phase == "hooked" and latest.swallowed, latest.rodReeling)
		updateCamera(dt, bait)
	end
	updateHud()
end)
