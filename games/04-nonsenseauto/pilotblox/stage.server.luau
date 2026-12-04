-- Nonsenseauto's server stage for PilotBlox's TikTok scenes. PilotBlox runs it
-- as a Script only inside the Studio play test it records; Rojo does not map
-- this folder, so it never ships. It shares the game's server modules, so
-- every scene below is set up with the game's own functions: the belt's own
-- spawn (Conveyor.debugSpawn) with the dice of one roll set to the rare
-- outcome, the game's own Cosmic Storm (Events.start), characters added the
-- way a purchase adds them, and coins given the way the Studio debug handler
-- of Economy gives them. Nothing here exists only in the clip.

local PilotBlox = ...

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Never wait forever: a missing module is a load error, not a hang.
local function find(parent: Instance?, name: string): Instance
	local child = parent and parent:WaitForChild(name, 2)
	assert(child, "stage: no " .. name .. " under " .. (if parent then parent:GetFullName() else "nil"))
	return child
end

local Conveyor, Economy, Events, PlayerData, Plots
local EventsConfig, Layout, Mutations, Rarities
-- Loaded under pcall: an error here must reach the tool as a cue result,
-- not stop the stage before it answers.
local loaded, loadError = pcall(function()
	local Server = find(ServerScriptService, "Server")
	Conveyor = require(find(Server, "Conveyor"))
	Economy = require(find(Server, "Economy"))
	Events = require(find(Server, "Events"))
	PlayerData = require(find(Server, "PlayerData"))
	Plots = require(find(Server, "Plots"))
	local Shared = find(ReplicatedStorage, "Shared")
	local Config = find(Shared, "Config")
	EventsConfig = require(find(Config, "Events"))
	Layout = require(find(Shared, "Layout"))
	Mutations = require(find(Config, "Mutations"))
	Rarities = require(find(Config, "Rarities"))
end)
if not loaded then
	-- Say why: the game's server needs its DataStore (PlayerData) to start.
	local ok, err = pcall(function()
		return game:GetService("DataStoreService"):GetDataStore("PlayerData_live1")
	end)
	if not ok then
		loadError = tostring(loadError)
			.. " (the game's PlayerData cannot open its DataStore here: "
			.. tostring(err)
			.. ")"
	end
	warn("[stage] " .. tostring(loadError))
end

local stage = {}

-- Beside the belt, a few studs past its entrance gate: every new character
-- passes here first, alone.
local BELT_SPOT = Vector3.new(-138, 3, 11)
local BELT_GATE = Vector3.new(-150, 3, 0)

-- A rich base for the vault scene: Legendary and Mythic characters, some
-- with the belt's mutations (all of them can come off the belt).
local RICH_BASE = {
	{ "anvil_king", "Gold" },
	{ "galactic_pigeon_ceo", "Diamond" },
	{ "quantum_sandwich", "None" },
	{ "thunder_hamster", "Rainbow" },
	{ "mafia_couch", "Gold" },
	{ "cyborg_coxinha", "None" },
	{ "pirate_washer", "Diamond" },
}

local function context()
	local player = PilotBlox.player()
	local data = player and PlayerData.get(player)
	return player, data
end

-- The game's own "skip tutorial" (Retention's skipTutorial handler).
local function skipTutorial(player: Player, data)
	if data.tutorialStep < 3 then
		data.tutorialStep = 3
		Economy.pushState(player)
	end
end

local function placeAt(player: Player, position: Vector3, facing: Vector3)
	local character = player.Character
	if character then
		local flat = Vector3.new(facing.X, position.Y, facing.Z)
		character:PivotTo(CFrame.lookAt(position, flat))
	end
end

-- Puts a character on a chosen free pedestal: the same record
-- Economy.addCharacter writes, with the slot picked by the scene so the
-- copies stand where the camera sees them. Already in the Index, so the game
-- does not show its "new character" banner over the shot.
local function own(player: Player, data, id: string, mutation: string, size: string, slot: number?)
	data.index[id] = true
	data.index[id .. "|" .. mutation] = true
	if not slot then
		return Economy.addCharacter(player, id, mutation, size)
	end
	for _, owned in data.characters do
		if owned.slot == slot then
			return nil
		end
	end
	local owned = { uid = data.nextUid, id = id, mutation = mutation, size = size, slot = slot }
	data.nextUid += 1
	table.insert(data.characters, owned)
	Economy.charactersChanged(player)
	return owned
end

-- One spawn of the belt's own spawner with its dice set to this rarity and
-- mutation (the roll the game would make, answered now). Returns the model.
local function spawnOnBelt(rarityKey: string, mutationKey: string): Model?
	local weights, chances = {}, {}
	for _, rarity in Rarities.list do
		weights[rarity] = rarity.weight
		rarity.weight = if rarity.key == rarityKey then 1 else 0
	end
	for _, mutation in Mutations.list do
		chances[mutation] = mutation.chance
		mutation.chance = if mutation.key == mutationKey then 1 else 0
	end
	local cosmic = EventsConfig.COSMIC_CHANCE
	EventsConfig.COSMIC_CHANCE = if mutationKey == "Cosmic" then 1 else 0

	local folder = workspace:FindFirstChild("BeltCharacters")
	local before = {}
	if folder then
		for _, model in folder:GetChildren() do
			before[model] = true
		end
	end
	local ok, err = pcall(Conveyor.debugSpawn)

	for rarity, weight in weights do
		rarity.weight = weight
	end
	for mutation, chance in chances do
		mutation.chance = chance
	end
	EventsConfig.COSMIC_CHANCE = cosmic
	if not ok then
		warn("[stage] spawn failed: " .. tostring(err))
		return nil
	end
	if folder then
		for _, model in folder:GetChildren() do
			if not before[model] and model:IsA("Model") then
				return model
			end
		end
	end
	return nil
end

-- A belt character the player can afford: coins added the way the game's
-- Studio debug handler adds them.
local function beltCue(rarityKey: string, mutationKey: string): string
	local player, data = context()
	if not player or not data then
		return "error: no player data"
	end
	local model = spawnOnBelt(rarityKey, mutationKey)
	if not model then
		return "error: the belt did not spawn (full?)"
	end
	local price = tonumber(model:GetAttribute("Price")) or 0
	if data.coins < price then
		data.coins += price
		Economy.pushState(player)
	end
	return "ok " .. tostring(model:GetAttribute("CharacterId"))
end

local function plotPoint(player: Player, x: number, y: number, z: number): Vector3?
	local index = Plots.plotOf(player)
	return if index then (Layout.plotCFrame(index) * CFrame.new(x, y, z)).Position else nil
end

local function prepareFusion(player: Player, data, id: string, size: string, slots: { number })
	for _, slot in slots do
		own(player, data, id, "None", size, slot)
	end
	local target = Plots.slotPosition(player, slots[1])
	if target then
		-- In front of the first copy, on the belt side, a little to its left.
		local spot = plotPoint(player, (slots[1] - 1) % Layout.GRID_COLUMNS * 7 - 21 - 5, 3, -20)
		if spot then
			placeAt(player, spot, target)
		end
	end
end

function stage.start()
	if not loaded then
		return "error: " .. tostring(loadError)
	end
	local player, data = context()
	if player and data then
		skipTutorial(player, data)
	end
	return "ok"
end

function stage.prepare(id: string)
	if not loaded then
		return "error: " .. tostring(loadError)
	end
	local player, data = context()
	if not player or not data then
		return "error: no player data"
	end
	skipTutorial(player, data)
	if id == "secreto" or id == "cosmica" then
		placeAt(player, BELT_SPOT, BELT_GATE)
	elseif id == "fusao" then
		prepareFusion(player, data, "anvil_king", "Normal", { 2, 3 })
	elseif id == "colossal" then
		prepareFusion(player, data, "absolute_nonsense", "Giant", { 4, 6 })
	elseif id == "cofre" then
		for _, entry in RICH_BASE do
			own(player, data, entry[1], entry[2], "Normal", nil)
		end
		-- Ten minutes away from the vault: what this base earns in 600 s.
		data.vault = Economy.incomePerSecond(player, data, true) * 600
		Economy.pushUpdate(player)
		local spot = plotPoint(player, 2.5, 3, -16)
		local vault = plotPoint(player, 2.5, 3, -24)
		if spot and vault then
			placeAt(player, spot, vault)
		end
	end
	return "ok"
end

function stage.cue(name: string)
	if not loaded then
		return "error: " .. tostring(loadError)
	end
	if name == "secret" then
		return beltCue("Secret", "None")
	elseif name == "storm" then
		Events.start("CosmicStorm")
		return "ok"
	elseif name == "cosmic" then
		if not Events.current() or Events.current().key ~= "CosmicStorm" then
			return "error: no Cosmic Storm"
		end
		return beltCue("Legendary", "Cosmic")
	end
	return "error: unknown cue " .. name
end

function stage.reset(_id: string)
	local player = PilotBlox.player()
	if player then
		Plots.teleportHome(player)
	end
	return "ok"
end

return stage
