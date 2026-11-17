--!strict
-- Meteors: the base map, falling meteors, health, damage per player, and
-- the cooperative reward when one breaks.
--
--   MeteorService.start()
--   MeteorService.damage(player, meteor, amount) -- called by mining
--
-- Each meteor is an anchored ball tagged "Meteor" with attributes:
--   MeteorType, Health, MaxHealth, Landed (bool), LandAt (Vector3),
--   LandTime (server time it lands; clients draw a marker until then).
-- A meteor is only damageable once it has landed.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Net = require(ServerStorage.Common.Net)
local PlayerData = require(ServerStorage.Common.PlayerData)
local Telemetry = require(ServerStorage.Common.Telemetry)
local Config = require(ReplicatedStorage.Shared.Config)
local MeteorRules = require(ReplicatedStorage.Shared.MeteorRules)
local Rng = require(ReplicatedStorage.CommonClient.Rng)

local MeteorService = {}

MeteorService.TAG = "Meteor"

-- Called for every player rewarded by a broken meteor (not only the one
-- who landed the last hit). MiningService sets it to resend stats.
MeteorService.onRewarded = function(_player: Player) end

local FALL_HEIGHT = 160
local FALL_SECONDS = 2.5
local BASE_RADIUS = 10 -- no meteors land inside the base
local GROUND_SIZE = 260

local COLORS: { [string]: Color3 } = {
	rock = Color3.fromRGB(120, 105, 95),
	iron = Color3.fromRGB(150, 150, 165),
	crystal = Color3.fromRGB(110, 220, 255),
	gold = Color3.fromRGB(255, 200, 60),
	void = Color3.fromRGB(110, 50, 180),
}

local rng = Rng.fromString(HttpService:GenerateGUID(false))
local folder: Folder? = nil
local damageBy: { [BasePart]: { [Player]: number } } = {}

local function activeCount(): number
	return #CollectionService:GetTagged(MeteorService.TAG)
end

local function buildMap()
	local map = Instance.new("Folder")
	map.Name = "Map"

	local ground = Instance.new("Part")
	ground.Name = "Ground"
	ground.Anchored = true
	ground.Size = Vector3.new(GROUND_SIZE, 2, GROUND_SIZE)
	ground.CFrame = CFrame.new(0, -1, 0)
	ground.Material = Enum.Material.Ground
	ground.Color = Color3.fromRGB(70, 60, 80)
	ground.Parent = map

	local base = Instance.new("Part")
	base.Name = "Base"
	base.Anchored = true
	base.Shape = Enum.PartType.Cylinder
	base.Size = Vector3.new(1, BASE_RADIUS * 2, BASE_RADIUS * 2)
	base.CFrame = CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90))
	base.Material = Enum.Material.SmoothPlastic
	base.Color = Color3.fromRGB(60, 120, 255)
	base.Parent = map

	-- Floating sign so new players know where ore turns into coins.
	local sign = Instance.new("BillboardGui")
	sign.Name = "SellSign"
	sign.Size = UDim2.fromOffset(220, 60)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	sign.MaxDistance = 250
	sign.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = "SELL ORE HERE"
	text.TextScaled = true
	text.Font = Enum.Font.GothamBlack
	text.TextColor3 = Color3.fromRGB(255, 220, 80)
	text.TextStrokeTransparency = 0.2
	text.Parent = sign
	sign.Adornee = base
	sign.Parent = base

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(0, 1.5, 0)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Parent = map

	map.Parent = Workspace

	local meteors = Instance.new("Folder")
	meteors.Name = "Meteors"
	meteors.Parent = Workspace
	folder = meteors
end

local function reward(player: Player, kind: string)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local meteor = Config.meteors[kind]
	local capacity = MeteorRules.value(Config.equipment.backpack, data.levels.backpack)
	local backpack, overflow =
		MeteorRules.addOre(data.backpack, capacity, meteor.ore, meteor.orePrice)
	data.backpack = backpack
	data.meteorsBroken += 1
	MeteorService.onRewarded(player)
	local taken = meteor.ore - overflow
	if taken > 0 then
		Net.fire(player, "Notify", `+{taken} ore`, "success")
	end
	if overflow > 0 then
		Telemetry.event(player, "ore_overflow", overflow)
		Net.fire(player, "Notify", "Backpack full! Sell at the base.", "warning")
	end
end

local function breakMeteor(meteor: BasePart)
	local kind = meteor:GetAttribute("MeteorType") :: string
	local maxHealth = meteor:GetAttribute("MaxHealth") :: number
	local contributions = damageBy[meteor] or {}
	damageBy[meteor] = nil
	CollectionService:RemoveTag(meteor, MeteorService.TAG)

	for _, player in MeteorRules.eligible(contributions, maxHealth, Config.mining.minShare) do
		if player.Parent then
			reward(player, kind)
			Telemetry.event(player, "meteor_break_" .. kind)
		end
	end

	local burst = TweenService:Create(
		meteor,
		TweenInfo.new(0.25),
		{ Size = meteor.Size * 1.4, Transparency = 1 }
	)
	burst:Play()
	burst.Completed:Wait()
	meteor:Destroy()
end

-- Applies mining damage from a player. Returns the meteor's remaining
-- health, or nil if it cannot be damaged (not landed, already broken).
function MeteorService.damage(player: Player, meteor: BasePart, amount: number): number?
	if not meteor.Parent or not CollectionService:HasTag(meteor, MeteorService.TAG) then
		return nil
	end
	if meteor:GetAttribute("Landed") ~= true then
		return nil
	end
	local health = (meteor:GetAttribute("Health") :: number) - amount
	local byPlayer = damageBy[meteor]
	if not byPlayer then
		byPlayer = {}
		damageBy[meteor] = byPlayer
	end
	-- Credit only the health actually removed, so overkill does not count.
	local current = meteor:GetAttribute("Health") :: number
	byPlayer[player] = (byPlayer[player] or 0) + math.min(amount, current)

	if health <= 0 then
		meteor:SetAttribute("Health", 0)
		task.spawn(breakMeteor, meteor)
		return 0
	end
	meteor:SetAttribute("Health", health)
	return health
end

local function spawnMeteor()
	if not folder or activeCount() >= Config.spawning.maxActive then
		return
	end
	local kind = MeteorRules.pickType(Config.meteors, 1, rng)
	local meteor = Config.meteors[kind]
	local x, z = MeteorRules.spawnPoint(rng, BASE_RADIUS + 6, Config.spawning.zoneRadius)
	local size = MeteorRules.size(meteor.hp)
	local landAt = Vector3.new(x, size / 2, z)

	local part = Instance.new("Part")
	part.Name = "Meteor_" .. kind
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = true
	part.Size = Vector3.new(size, size, size)
	part.Material = Enum.Material.Slate
	part.Color = COLORS[kind] or COLORS.rock
	part.CFrame = CFrame.new(landAt + Vector3.new(0, FALL_HEIGHT, 0))
	part:SetAttribute("MeteorType", kind)
	part:SetAttribute("MaxHealth", meteor.hp)
	part:SetAttribute("Health", meteor.hp)
	part:SetAttribute("Landed", false)
	part:SetAttribute("LandAt", landAt)
	part:SetAttribute("LandTime", Workspace:GetServerTimeNow() + FALL_SECONDS)
	local fire = Instance.new("Fire")
	fire.Size = size
	fire.Parent = part
	CollectionService:AddTag(part, MeteorService.TAG)
	part.Parent = folder

	local fall = TweenService:Create(
		part,
		TweenInfo.new(FALL_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ CFrame = CFrame.new(landAt) }
	)
	fall:Play()
	fall.Completed:Connect(function()
		if not part.Parent then
			return
		end
		part:SetAttribute("Landed", true)
		fire.Enabled = false
		task.delay(Config.mining.despawnSeconds, function()
			if part.Parent and CollectionService:HasTag(part, MeteorService.TAG) then
				CollectionService:RemoveTag(part, MeteorService.TAG)
				damageBy[part] = nil
				part:Destroy()
			end
		end)
	end)
end

function MeteorService.start()
	Net.declare("Notify")
	buildMap()
	task.spawn(function()
		while true do
			local players = math.max(#Players:GetPlayers(), 1)
			task.wait(MeteorRules.spawnInterval(players, Config.spawning))
			local ok, err = pcall(spawnMeteor)
			if not ok then
				warn("[MeteorService] spawn failed", err)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, byPlayer in damageBy do
			byPlayer[player] = nil
		end
	end)
end

return MeteorService
