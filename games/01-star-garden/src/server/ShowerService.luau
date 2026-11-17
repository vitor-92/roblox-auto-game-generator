--!strict
-- Meteor showers: on a fixed rhythm from server start (ShowerRules), each
-- plot with its owner online takes a handful of meteor impacts. A meteor
-- that lands on a planted tile mutates it (and maybe its neighbors).
--
-- Workspace attributes for clients: ShowerStart, ShowerEnd (os.time) of
-- the current or next shower, ShowerActive (bool).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Net = require(ServerStorage.Common.Net)
local Telemetry = require(ServerStorage.Common.Telemetry)
local Rng = require(ReplicatedStorage.CommonClient.Rng)
local Config = require(ReplicatedStorage.Shared.Config)
local GardenRules = require(ReplicatedStorage.Shared.GardenRules)
local ShowerRules = require(ReplicatedStorage.Shared.ShowerRules)
local GardenService = require(script.Parent.GardenService)
local PlotService = require(script.Parent.PlotService)

local ShowerService = {}

local FALL_HEIGHT = 140
local FALL_SECONDS = 1.6
local METEOR_SIZE = 2.6

local rng = Rng.new(os.time() % 2147483646 + 1)
local folder: Folder? = nil

local function mutationColor(id: string): Color3
	local color = Config.mutations[id].color
	return Color3.fromRGB(color[1], color[2], color[3])
end

-- Flash and a short-lived glow where a meteor lands.
local function impactEffect(position: Vector3, color: Color3)
	local flash = Instance.new("Part")
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.CanTouch = false
	flash.Shape = Enum.PartType.Ball
	flash.Material = Enum.Material.Neon
	flash.Color = color
	flash.Size = Vector3.new(2, 2, 2)
	flash.Position = position
	flash.Parent = folder
	local grow = TweenService:Create(flash, TweenInfo.new(0.4), {
		Size = Vector3.new(9, 9, 9),
		Transparency = 1,
	})
	grow:Play()
	grow.Completed:Connect(function()
		flash:Destroy()
	end)
end

-- A meteor fragment on the owner's plot; the owner collects it by
-- touching it. It fades after a while if left alone.
local function dropFragment(player: Player, position: Vector3)
	local id = GardenRules.pickFragment(Config, rng)
	local material = Config.materials[id]
	local angle = rng:nextFloat() * 2 * math.pi
	local fragment = Instance.new("Part")
	fragment.Name = "Fragment_" .. id
	fragment.Anchored = true
	fragment.CanCollide = false
	fragment.CanQuery = false
	fragment.Size = Vector3.new(1.4, 1.4, 1.4)
	fragment.Material = Enum.Material.Neon
	fragment.Color = Color3.fromRGB(material.color[1], material.color[2], material.color[3])
	fragment.CFrame = CFrame.new(
		position + Vector3.new(math.cos(angle) * 3, 0.2, math.sin(angle) * 3)
	) * CFrame.Angles(math.rad(45), math.rad(45), 0)
	local light = Instance.new("PointLight")
	light.Color = fragment.Color
	light.Range = 8
	light.Parent = fragment
	fragment.Parent = folder

	local collected = false
	fragment.Touched:Connect(function(hit: BasePart)
		local model = hit:FindFirstAncestorOfClass("Model")
		if collected or not model or Players:GetPlayerFromCharacter(model) ~= player then
			return
		end
		collected = true
		fragment:Destroy()
		GardenService.addMaterial(player, id, 1)
		Net.fire(player, "Notify", `+1 {material.name}`, "info")
		GardenService.sendStats(player)
	end)
	task.delay(Config.fragments.despawnSeconds, function()
		if fragment.Parent then
			fragment:Destroy()
		end
	end)
end

-- Applies a meteor hit on `index` of `player`'s plot.
local function land(player: Player, index: number, position: Vector3)
	if not player.Parent then
		return
	end
	local mutationId = GardenRules.pickMutation(Config, rng)
	impactEffect(position, mutationColor(mutationId))
	if rng:nextFloat() < Config.fragments.chance then
		dropFragment(player, position)
	end
	local hits = { index }
	for _, neighbor in GardenRules.neighbors(index, Config.map.garden.columns, Config.map.maxTiles) do
		if rng:nextFloat() < Config.shower.neighborChance then
			table.insert(hits, neighbor)
		end
	end
	for _, tileIndex in hits do
		local plantName = GardenService.mutate(player, tileIndex, mutationId)
		if plantName then
			local mutation = Config.mutations[mutationId]
			Net.fire(
				player,
				"Notify",
				`Your {plantName} became {mutation.name}! (x{mutation.multiplier})`,
				if mutation.multiplier >= 6 then "success" else "info"
			)
		end
	end
	GardenService.sendStats(player)
end

local function dropMeteor(player: Player, index: number)
	local tile = PlotService.tile(player, index)
	if not tile or not folder then
		return
	end
	local target = tile.Position + Vector3.new(0, tile.Size.Y / 2 + METEOR_SIZE / 2, 0)
	local meteor = Instance.new("Part")
	meteor.Name = "ShowerMeteor"
	meteor.Shape = Enum.PartType.Ball
	meteor.Anchored = true
	meteor.CanCollide = false
	meteor.CanQuery = false
	meteor.CanTouch = false
	meteor.Size = Vector3.new(METEOR_SIZE, METEOR_SIZE, METEOR_SIZE)
	meteor.Material = Enum.Material.Neon
	meteor.Color = Color3.fromRGB(255, 170, 80)
	-- Comes in at an angle so the trail is visible from the garden.
	meteor.Position = target + Vector3.new(40, FALL_HEIGHT, 25)
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 12
	fire.Parent = meteor
	meteor.Parent = folder

	local fall = TweenService:Create(
		meteor,
		TweenInfo.new(FALL_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = target }
	)
	fall:Play()
	fall.Completed:Connect(function()
		meteor:Destroy()
		land(player, index, target)
	end)
end

local function runShower(duration: number)
	Net.fireAll("Notify", "Meteor shower! Stay near your garden!", "warning")
	for _, player in Players:GetPlayers() do
		if PlotService.plotOf(player) then
			GardenService.onboard(player, "saw_shower")
			Telemetry.event(player, "shower_present")
			local planted, tileCount = GardenService.planted(player)
			if tileCount > 0 then
				local targets = ShowerRules.targets(
					Config,
					rng,
					planted,
					tileCount,
					Config.shower.impactsPerPlot
				)
				for _, index in targets do
					-- Spread impacts over the shower, leaving time to land.
					local delay = rng:nextFloat() * math.max(duration - FALL_SECONDS - 1, 1)
					task.delay(delay, function()
						local ok, err = pcall(dropMeteor, player, index)
						if not ok then
							warn("[ShowerService] meteor failed", err)
						end
					end)
				end
			end
		end
	end
end

function ShowerService.start()
	Net.declare("Notify")
	local meteors = Instance.new("Folder")
	meteors.Name = "Meteors"
	meteors.Parent = Workspace
	folder = meteors

	-- In Studio the first shower comes after 30 s, so a playtest sees one.
	local studioHead = if RunService:IsStudio()
		then math.max(Config.shower.firstDelay - 30, 0)
		else 0
	local origin = os.time() - studioHead
	task.spawn(function()
		local wasActive = false
		while true do
			local now = os.time()
			local start, finish, active = ShowerRules.window(Config, origin, now)
			Workspace:SetAttribute("ShowerStart", start)
			Workspace:SetAttribute("ShowerEnd", finish)
			Workspace:SetAttribute("ShowerActive", active)
			if active and not wasActive then
				local ok, err = pcall(runShower, finish - now)
				if not ok then
					warn("[ShowerService] shower failed", err)
				end
			end
			wasActive = active
			task.wait(1)
		end
	end)
end

-- Product hook (M3): an extra shower for the whole server right now.
function ShowerService.triggerNow()
	runShower(Config.shower.duration)
end

return ShowerService
