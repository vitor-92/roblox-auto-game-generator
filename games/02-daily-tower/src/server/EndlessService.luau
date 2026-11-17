--!strict
-- The endless tower: one per server, built a few segments ahead of the
-- highest climber, reached through a pad in the lobby. No ranking; new
-- segments pay coins up to a daily cap. Falling sends the player back to
-- the last landing they reached. It climbs away from the daily tower
-- (towards -Z and -X), so the two never cross.
--
--   EndlessService.start({ onEnter = function(player) end })
--   EndlessService.handleFall(player) -> true if the player was in it

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Metrics = require(ServerStorage.Common.Metrics)
local Monetization = require(ServerStorage.Common.Monetization)
local Net = require(ServerStorage.Common.Net)
local PlayerData = require(ServerStorage.Common.PlayerData)
local Telemetry = require(ServerStorage.Common.Telemetry)
local Config = require(ReplicatedStorage.Shared.Config)
local Rewards = require(ReplicatedStorage.Shared.Rewards)
local Rng = require(ReplicatedStorage.CommonClient.Rng)
local SegmentCatalog = require(ReplicatedStorage.Shared.SegmentCatalog)
local SegmentLayouts = require(ReplicatedStorage.Shared.SegmentLayouts)
local TowerGenerator = require(ReplicatedStorage.Shared.TowerGenerator)
local TowerPath = require(ReplicatedStorage.Shared.TowerPath)
local Products = require(script.Parent.Products)
local SegmentBuilder = require(script.Parent.SegmentBuilder)
local TowerService = require(script.Parent.TowerService)

local EndlessService = {}

local AHEAD = 6 -- segments kept built above the highest climber
local MAX_SEGMENTS = 150 -- hard cap on parts per server
local DEFAULT_WALK_SPEED = 16
-- Start platform beyond the lobby's -Z edge, facing -Z.
local START = CFrame.new(0, 0, -64) * CFrame.Angles(0, math.pi, 0)
local PAD_CFRAME = CFrame.new(-16, 0.5, -16)

export type Options = { onEnter: (player: Player) -> () }

local seed = ""
local folder: Folder? = nil
local startPart: BasePart? = nil
local landings: { BasePart } = {}
local builtCount = 0
local nextOrigin = START
local previousType: string? = nil
local climbers: { [Player]: number } = {} -- player -> highest segment reached this visit
local options: Options = { onEnter = function() end }

local function above(part: BasePart): CFrame
	return part.CFrame + Vector3.new(0, part.Size.Y / 2 + 3, 0)
end

local function teleport(player: Player, cframe: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(cframe)
	end
end

local function setWalkSpeed(player: Player, speed: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = speed
	end
end

local function payCoins(player: Player, amount: number)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local pays, counter = Rewards.capped(
		data.endlessPay,
		TowerService.current().tower.day,
		Config.coins.maxPaidEndlessPerDay
	)
	data.endlessPay = counter
	if not pays then
		return
	end
	local total = amount * Products.coinMultiplier(player)
	data.coins += total
	Telemetry.event(player, "coins_endless", total)
	Net.fire(player, "Coins", data.coins)
end

local onLanding: (player: Player, index: number) -> ()

local function buildNext()
	if builtCount >= MAX_SEGMENTS or not folder then
		return
	end
	local index = builtCount + 1
	local segment = TowerGenerator.endlessSegment(seed, index, previousType, SegmentCatalog, Rng)
	local origin = CFrame.new(nextOrigin.Position)
		* CFrame.Angles(0, math.pi + math.rad(TowerPath.yawFor(index)), 0)
	local layout = SegmentLayouts.build(segment.type, Rng.new(segment.seed), segment.difficulty)
	local result = SegmentBuilder.build(layout, TowerService.current().tower.theme, origin, folder)
	result.model.Name = string.format("Endless%03d_%s", index, segment.type)
	result.landing:SetAttribute("EndlessSegment", index)
	result.landing.Touched:Connect(function(hit: BasePart)
		local model = hit:FindFirstAncestorOfClass("Model")
		local player = model and Players:GetPlayerFromCharacter(model)
		if player then
			onLanding(player, index)
		end
	end)
	landings[index] = result.landing
	builtCount = index
	previousType = segment.type
	nextOrigin = result.exit
end

local function ensureBuilt(through: number)
	while builtCount < math.min(through, MAX_SEGMENTS) do
		buildNext()
	end
end

function onLanding(player: Player, index: number)
	local reached = climbers[player]
	if reached == nil or index <= reached then
		return
	end
	climbers[player] = index
	ensureBuilt(index + AHEAD)
	payCoins(player, (index - reached) * Config.coins.endlessPerSegment)
	Metrics.max("endless_best_segment", index)
	local data = PlayerData.get(player)
	if data and index > data.endlessBest then
		data.endlessBest = index
		if index % 5 == 0 then
			Net.fire(player, "Notify", `Endless tower: new best, segment {index}!`, "success")
		end
	elseif index % 5 == 0 then
		Net.fire(player, "Notify", `Endless tower: segment {index}`, "info")
	end
end

local function enter(player: Player)
	if climbers[player] ~= nil or not startPart then
		return
	end
	options.onEnter(player)
	climbers[player] = 0
	Telemetry.event(player, "endless_enter")
	if Monetization.ownsPass(player, "infiniteKit") then
		setWalkSpeed(player, Config.endlessKitWalkSpeed)
	end
	teleport(player, above(startPart :: BasePart))
	Net.fire(player, "Notify", "Endless tower: climb as high as you can!", "info")
end

-- Leaves the endless tower (back to normal speed). Called on respawn and
-- when a daily run starts.
function EndlessService.leave(player: Player)
	if climbers[player] == nil then
		return
	end
	Telemetry.event(player, "endless_reached", climbers[player])
	climbers[player] = nil
	setWalkSpeed(player, DEFAULT_WALK_SPEED)
end

function EndlessService.isClimbing(player: Player): boolean
	return climbers[player] ~= nil
end

-- Sends a falling climber back to their last landing. Returns false when
-- the player is not in the endless tower.
function EndlessService.handleFall(player: Player): boolean
	local reached = climbers[player]
	if reached == nil then
		return false
	end
	local landing = landings[reached]
	teleport(player, if landing then above(landing) else above(startPart :: BasePart))
	return true
end

function EndlessService.start(newOptions: Options)
	options = newOptions
	seed = HttpService:GenerateGUID(false)

	local built = Instance.new("Folder")
	built.Name = "EndlessTower"
	built.Parent = Workspace
	folder = built

	local start = Instance.new("Part")
	start.Name = "EndlessStart"
	start.Anchored = true
	start.Size = Vector3.new(SegmentLayouts.LANDING_SIZE, 1, SegmentLayouts.LANDING_SIZE)
	start.CFrame = START * CFrame.new(0, -0.5, 0)
	start.Material = Enum.Material.Neon
	start.Color = Color3.fromRGB(120, 90, 255)
	start.Parent = built
	startPart = start
	nextOrigin = START
	ensureBuilt(AHEAD)

	local pad = Instance.new("Part")
	pad.Name = "EndlessPad"
	pad.Anchored = true
	pad.Size = Vector3.new(6, 1, 6)
	pad.CFrame = PAD_CFRAME
	pad.Material = Enum.Material.Neon
	pad.Color = Color3.fromRGB(120, 90, 255)
	CollectionService:AddTag(pad, "EndlessPad")
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(200, 50)
	sign.StudsOffset = Vector3.new(0, 4, 0)
	sign.AlwaysOnTop = false
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Text = "ENDLESS TOWER"
	text.TextScaled = true
	text.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Parent = sign
	sign.Parent = pad
	pad.Parent = Workspace:WaitForChild("Lobby")
	pad.Touched:Connect(function(hit: BasePart)
		local model = hit:FindFirstAncestorOfClass("Model")
		local player = model and Players:GetPlayerFromCharacter(model)
		if player then
			enter(player)
		end
	end)

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			EndlessService.leave(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		climbers[player] = nil
	end)
end

return EndlessService
