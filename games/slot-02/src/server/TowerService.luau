--!strict
-- Builds the lobby and today's tower, and rebuilds the tower at 00:00 UTC.
--
--   TowerService.start()
--   TowerService.current() -> Built (tower data, checkpoints, finish part)
--   TowerService.changed:Connect(function(built) ... end)
--
-- Layout in the world: a lobby at the origin with the spawn, a start pad at
-- its +Z edge, then the 25 segments chained one after another (see
-- TowerPath), and a finish platform on top. Landings of segments that end
-- with a checkpoint are tagged "Checkpoint" with attribute `Checkpoint` = n.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Rng = require(ReplicatedStorage.CommonClient.Rng)
local SegmentBuilder = require(script.Parent.SegmentBuilder)
local SegmentCatalog = require(ReplicatedStorage.Shared.SegmentCatalog)
local SegmentLayouts = require(ReplicatedStorage.Shared.SegmentLayouts)
local TowerGenerator = require(ReplicatedStorage.Shared.TowerGenerator)
local TowerPath = require(ReplicatedStorage.Shared.TowerPath)

local TowerService = {}

TowerService.CHECKPOINT_TAG = "Checkpoint"
TowerService.FINISH_TAG = "Finish"
TowerService.START_TAG = "StartPad"

local LOBBY_SIZE = 48
local DAY_CHECK_SECONDS = 10

local CLOCK_TIME: { [string]: number } = { dawn = 6.6, day = 14, dusk = 17.8, night = 0 }

export type Built = {
	tower: TowerGenerator.Tower,
	folder: Folder,
	startPad: BasePart,
	finish: BasePart,
	checkpoints: { [number]: BasePart }, -- checkpoint number (1-4) -> landing
	segmentLandings: { BasePart }, -- segment index -> its landing
	spawn: SpawnLocation,
}

local changedEvent = Instance.new("BindableEvent")
TowerService.changed = changedEvent.Event

local current: Built? = nil
local lobby: Folder? = nil
local spawnLocation: SpawnLocation? = nil

local function color(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function pad(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function buildLobby(): (Folder, SpawnLocation)
	local folder = Instance.new("Folder")
	folder.Name = "Lobby"

	local floor = pad("Floor", Vector3.new(LOBBY_SIZE, 2, LOBBY_SIZE), CFrame.new(0, -1, 0), folder)
	floor.Material = Enum.Material.Concrete
	floor.Color = Color3.fromRGB(70, 74, 92)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(0, 0.5, -LOBBY_SIZE / 4)
	spawn.Neutral = true
	spawn.Duration = 0 -- no force field; nothing in the lobby can hurt
	spawn.Parent = folder

	folder.Parent = Workspace
	return folder, spawn
end

local function applyLighting(theme: any)
	Lighting.ClockTime = CLOCK_TIME[theme.sky] or 14
	Lighting.OutdoorAmbient = color(theme.primary):Lerp(Color3.new(1, 1, 1), 0.6)
end

local function build(day: number): Built
	local tower = TowerGenerator.generate(day, SegmentCatalog, Rng)
	local theme = tower.theme

	local folder = Instance.new("Folder")
	folder.Name = "Tower"

	-- Start pad: an 8x8 landing at the lobby's +Z edge, the run's entrance.
	local startTop = CFrame.new(0, 0, LOBBY_SIZE / 2 + SegmentLayouts.LANDING_SIZE / 2)
	local startPad = pad(
		"StartPad",
		Vector3.new(SegmentLayouts.LANDING_SIZE, 1, SegmentLayouts.LANDING_SIZE),
		startTop * CFrame.new(0, -0.5, 0),
		folder
	)
	startPad.Color = color(theme.accent)
	startPad.Material = Enum.Material.Neon
	CollectionService:AddTag(startPad, TowerService.START_TAG)

	local checkpoints: { [number]: BasePart } = {}
	local landings: { BasePart } = {}
	local checkpointAt: { [number]: number } = {}
	for number, segmentIndex in tower.checkpoints do
		checkpointAt[segmentIndex] = number
	end

	-- `origin` is the top-center of the landing the next segment starts on,
	-- with its rotation giving the direction of travel.
	local origin = startTop
	for _, segment in tower.segments do
		origin = CFrame.new(origin.Position)
			* CFrame.Angles(0, math.rad(TowerPath.yawFor(segment.index)), 0)
		local layout = SegmentLayouts.build(segment.type, Rng.new(segment.seed), segment.difficulty)
		local result = SegmentBuilder.build(layout, theme, origin, folder)
		result.model.Name = string.format("Segment%02d_%s", segment.index, segment.type)
		result.landing:SetAttribute("Segment", segment.index)
		landings[segment.index] = result.landing

		local number = checkpointAt[segment.index]
		if number then
			result.landing.Name = "Checkpoint" .. number
			result.landing.Material = Enum.Material.Neon
			result.landing:SetAttribute("Checkpoint", number)
			CollectionService:AddTag(result.landing, TowerService.CHECKPOINT_TAG)
			checkpoints[number] = result.landing
		end
		origin = result.exit
	end

	-- The last segment's landing is the top of the tower.
	local finish = landings[#landings]
	finish.Name = "Finish"
	finish.Material = Enum.Material.Neon
	finish.Color = Color3.fromRGB(255, 215, 80)
	CollectionService:AddTag(finish, TowerService.FINISH_TAG)

	applyLighting(theme)
	folder:SetAttribute("Day", day)
	folder:SetAttribute("Theme", theme.name)
	folder.Parent = Workspace

	return {
		tower = tower,
		folder = folder,
		startPad = startPad,
		finish = finish,
		checkpoints = checkpoints,
		segmentLandings = landings,
		spawn = spawnLocation :: SpawnLocation,
	}
end

local function rebuild(day: number)
	local previous = current
	current = build(day)
	if previous then
		previous.folder:Destroy()
	end
	changedEvent:Fire(current)
end

function TowerService.start()
	assert(lobby == nil, "TowerService.start called twice")
	lobby, spawnLocation = buildLobby()
	rebuild(TowerGenerator.dayOf(os.time()))

	task.spawn(function()
		while true do
			task.wait(DAY_CHECK_SECONDS)
			local day = TowerGenerator.dayOf(os.time())
			if current and current.tower.day ~= day then
				rebuild(day)
			end
		end
	end)
end

function TowerService.current(): Built
	assert(current, "TowerService not started")
	return current
end

-- Where a player stands to resume from a checkpoint (0 = start pad).
function TowerService.respawnCFrame(checkpoint: number): CFrame
	local built = TowerService.current()
	local part = if checkpoint > 0 then built.checkpoints[checkpoint] else built.startPad
	return part.CFrame + Vector3.new(0, part.Size.Y / 2 + 3, 0)
end

return TowerService
