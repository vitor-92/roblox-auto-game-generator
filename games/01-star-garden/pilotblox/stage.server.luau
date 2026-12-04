-- Star Garden's server stage for PilotBlox's TikTok scenes. PilotBlox runs it
-- as a Script only inside the Studio play test it records; Rojo does not map
-- this folder, so it never ships. It shares the game's modules, so every
-- scene is set up with the game's own rules and data:
--
-- * the garden is the player's saved garden, grown (growth runs on os.time,
--   offline too, so a plant set earlier is simply ripe);
-- * meteors come from ShowerService.triggerNow (the "call a meteor shower"
--   hook), so the fall, the flash, the mutation, the neighbours, the
--   fragment and the notices are the game's own code;
-- * where a scene needs the rare outcome now, the game's roll is answered
--   (which tile a meteor hits, which mutation), never faked;
-- * the build scene's blocks are what the workbench makes from a Studio
--   profile's materials, placed by the driver through the Place remote.

local PilotBlox = ...

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Server = ServerScriptService:WaitForChild("Server")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local GardenRules = require(Shared:WaitForChild("GardenRules"))
local ShowerRules = require(Shared:WaitForChild("ShowerRules"))
local PlayerData = require(ServerStorage:WaitForChild("Common"):WaitForChild("PlayerData"))
local GardenService = require(Server:WaitForChild("GardenService"))
local PlotService = require(Server:WaitForChild("PlotService"))
local ShowerService = require(Server:WaitForChild("ShowerService"))

-- A grown garden of a long-time player: the 12 starting tiles, commons in
-- the front row, the rare ones behind. Tile 9 is the hero (see showcase.luau).
local LAYOUT = {
	"lunar_carrot",
	"comet_pepper",
	"moon_cotton",
	"glowcap",
	"star_berry",
	"frost_lily",
	"nebula_melon",
	"starbark_tree",
	"galaxy_pumpkin",
	"solar_sunflower",
	"aurora_rose",
	"void_lotus",
}
local HERO = 9
-- Meteors come in from this side (ShowerService drops them from +40, +25).
local METEOR_FROM = Vector3.new(40, 0, 25).Unit

local stage = {}
local restores: { () -> () } = {}

local function patch(module: any, key: string, value: any)
	local original = module[key]
	module[key] = value
	table.insert(restores, 1, function()
		module[key] = original
	end)
end

local function restoreAll()
	for _, restore in restores do
		restore()
	end
	table.clear(restores)
end

-- The attributes GardenService's drawTile writes, from the saved tile.
local function draw(player: Player, index: number)
	local data = PlayerData.get(player)
	local part = PlotService.tile(player, index)
	if not data or not part then
		return
	end
	local tile = data.tiles[tostring(index)]
	if tile and Config.plants[tile.p] then
		part:SetAttribute("Plant", tile.p)
		part:SetAttribute("PlantedAt", tile.at)
		part:SetAttribute("ReadyAt", GardenRules.readyAt(Config, tile))
		part:SetAttribute("Mutations", table.concat(tile.m, ","))
	else
		part:SetAttribute("Plant", nil)
		part:SetAttribute("PlantedAt", nil)
		part:SetAttribute("ReadyAt", nil)
		part:SetAttribute("Mutations", nil)
	end
end

-- Every starting tile planted long enough ago to be ripe, no mutations yet.
local function plantGarden(player: Player): string?
	local data = PlayerData.get(player)
	if not data or not PlotService.plotOf(player) then
		return "error: the player has no garden yet"
	end
	table.clear(data.tiles)
	local now = os.time()
	for index, plantId in LAYOUT do
		local plant = Config.plants[plantId]
		data.tiles[tostring(index)] = GardenRules.newTile(plantId, now - plant.grow - 5)
	end
	for index = 1, data.tileCount do
		draw(player, index)
	end
	GardenService.sendStats(player)
	return nil
end

-- Stands the avatar next to a tile, looking where the meteors come from.
local function standBy(player: Player, index: number, side: number, back: number)
	local tile = PlotService.tile(player, index)
	local character = player.Character
	if not tile or not character then
		return
	end
	local across = Vector3.new(-METEOR_FROM.Z, 0, METEOR_FROM.X)
	local spot = tile.Position + across * side - METEOR_FROM * back
	local position = Vector3.new(spot.X, 4, spot.Z)
	character:PivotTo(CFrame.lookAt(position, position + METEOR_FROM))
end

-- A meteor shower called now (ShowerService.triggerNow). `targets` answers
-- the game's roll of which tiles the meteors hit, `mutations` the roll of
-- which mutation each one brings (in landing order); nil keeps the game's
-- roll. `seconds` is how long the shower spreads its meteors over.
local function shower(targets: { number }?, mutations: { string }?, seconds: number)
	local targetsOriginal = ShowerRules.targets
	if targets then
		ShowerRules.targets = function()
			return table.clone(targets)
		end
	end
	if mutations then
		local queue = table.clone(mutations)
		local pick = GardenRules.pickMutation
		patch(GardenRules, "pickMutation", function(...)
			local nextId = table.remove(queue, 1)
			if nextId then
				return nextId
			end
			return pick(...)
		end)
	end
	local duration = Config.shower.duration
	Config.shower.duration = seconds
	local ok, err = pcall(ShowerService.triggerNow)
	Config.shower.duration = duration
	ShowerRules.targets = targetsOriginal
	return if ok then "ok" else "error: " .. tostring(err)
end

-- The build scene's blocks: what the workbench makes from the 10 Star Wood
-- and 10 Star Crystal a Studio profile starts with (recipes star_planks and
-- crystal_blocks), so the same the game gives.
local BUILD_BLOCKS = { star_plank = 40, crystal_block = 40 }

-- An empty house area and the blocks to build with, the avatar in front.
local function prepareBuild(player: Player)
	local data = PlayerData.get(player)
	local plot = PlotService.plotOf(player)
	if not data or not plot then
		return
	end
	table.clear(data.build)
	local house = plot:FindFirstChild("House")
	if house then
		house:ClearAllChildren()
	end
	for id, count in BUILD_BLOCKS do
		data.blocks[id] = count
	end
	GardenService.sendStats(player)
	local base = plot.PrimaryPart
	local character = player.Character
	if base and character then
		-- In front of where the door will be (cell x 7, z 4), facing it.
		local spot = base.CFrame * CFrame.new(22, 4, -24)
		local door = base.CFrame * CFrame.new(22, 4, -8)
		character:PivotTo(CFrame.lookAt(spot.Position, door.Position))
	end
end

function stage.prepare(id: string)
	restoreAll()
	local player = PilotBlox.player()
	if not player then
		return "error: no player"
	end
	local err = plantGarden(player)
	if err then
		return err
	end
	if id == "build" then
		prepareBuild(player)
	else
		-- Beside the plant, a step towards the meteors: in the frame, not in front.
		standBy(player, HERO, -4, -3)
	end
	return "ok"
end

function stage.cue(name: string)
	if name == "nebula" then
		-- The rarest mutation (weight 1 in 100) on the mythic pumpkin.
		return shower({ HERO }, { "nebula" }, 2)
	end
	return "error: unknown cue " .. name
end

function stage.reset(_id: string)
	restoreAll()
	return "ok"
end

return stage
