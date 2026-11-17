-- The Chaos Belt: random characters ride across the map; first valid buyer wins.
-- Spawning is free and random; the price is fixed and shown before buying.

local AnalyticsService = game:GetService("AnalyticsService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local CharacterBuilder = require(Shared.CharacterBuilder)
local Characters = require(Shared.Config.Characters)
local ConveyorConfig = require(Shared.Config.Conveyor)
local EventsConfig = require(Shared.Config.Events)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)
local Layout = require(Shared.Layout)
local Pricing = require(Shared.Pricing)

local Economy = require(script.Parent.Economy)
local Events = require(script.Parent.Events)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

local Conveyor = {}

type Entry = {
	id: string,
	mutation: string,
	price: number,
	model: Model,
	sold: boolean,
	tween: Tween?,
}

local entries: { [Model]: Entry } = {}
local spawnsSinceEpic = 0
local folder: Folder

local function rarityWeights(): { [string]: number }
	local weights = {}
	local event = Events.current()
	for _, rarity in Rarities.list do
		local mult = event and event.rarityWeightMult and event.rarityWeightMult[rarity.key] or 1
		weights[rarity.key] = rarity.weight * mult
	end
	return weights
end

local function pickRarity(): string
	local weights = rarityWeights()
	if spawnsSinceEpic >= ConveyorConfig.PITY_SPAWNS then
		for _, rarity in Rarities.list do
			if rarity.order < ConveyorConfig.PITY_MIN_RARITY_ORDER then
				weights[rarity.key] = 0
			end
		end
	end
	local total = 0
	for _, w in weights do
		total += w
	end
	local roll = math.random() * total
	for _, rarity in Rarities.list do
		roll -= weights[rarity.key]
		if roll <= 0 then
			return rarity.key
		end
	end
	return "Common"
end

local function pickCharacter(rarityKey: string): Characters.Character
	local pool = Characters.byRarity[rarityKey]
	local total = 0
	for i in pool do
		total += ConveyorConfig.IN_RARITY_DECAY ^ (i - 1)
	end
	local roll = math.random() * total
	for i, character in pool do
		roll -= ConveyorConfig.IN_RARITY_DECAY ^ (i - 1)
		if roll <= 0 then
			return character
		end
	end
	return pool[1]
end

local function pickMutation(): string
	local event = Events.current()
	-- Rarest first.
	for i = #Mutations.list, 2, -1 do
		local mutation = Mutations.list[i]
		local chance = mutation.chance
		if event and event.mutationChanceMult and event.mutationChanceMult[mutation.key] then
			chance *= event.mutationChanceMult[mutation.key]
		end
		if mutation.key == "Cosmic" and event and event.key == "CosmicStorm" then
			chance = EventsConfig.COSMIC_CHANCE
		end
		if math.random() < chance then
			return mutation.key
		end
	end
	return "None"
end

local function removeEntry(model: Model)
	local entry = entries[model]
	if entry and entry.tween then
		entry.tween:Cancel()
	end
	entries[model] = nil
	model:Destroy()
end

local function countOnBelt(): number
	local n = 0
	for _ in entries do
		n += 1
	end
	return n
end

local function spawnOne()
	if countOnBelt() >= ConveyorConfig.MAX_ON_BELT then
		return
	end
	local rarityKey = pickRarity()
	local rarity = Rarities.byKey[rarityKey]
	if rarity.order >= ConveyorConfig.PITY_MIN_RARITY_ORDER then
		spawnsSinceEpic = 0
	else
		spawnsSinceEpic += 1
	end
	local character = pickCharacter(rarityKey)
	local mutation = pickMutation()
	local price = Pricing.conveyorPrice(character.id, mutation)

	local model = CharacterBuilder.build(character.id, mutation, "Normal")
	model:SetAttribute("OnBelt", true)
	model:SetAttribute("Price", price)
	model:SetAttribute("Mutation", mutation)
	model:SetAttribute("Income", Pricing.characterIncome(character.id, mutation, "Normal"))

	local facing = CFrame.Angles(0, math.rad(-90), 0) -- face the direction of travel (+X)
	local startCFrame = CFrame.new(Layout.BELT_START) * facing
	local endCFrame = CFrame.new(Layout.BELT_END) * facing
	model:PivotTo(startCFrame)

	local body = model:FindFirstChild("Body") or model.PrimaryPart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuyPrompt"
	prompt:SetAttribute("PromptKind", "BuyBelt")
	prompt.ActionText = "Comprar"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = body

	local entry: Entry = { id = character.id, mutation = mutation, price = price, model = model, sold = false }
	entries[model] = entry

	prompt.Triggered:Connect(function(player)
		Conveyor.tryBuy(player, model)
	end)

	CollectionService:AddTag(model, "Brainrot")
	model.Parent = folder

	local root = model.PrimaryPart :: BasePart
	local tween = TweenService:Create(
		root,
		TweenInfo.new(ConveyorConfig.TRAVEL_TIME, Enum.EasingStyle.Linear),
		{ CFrame = endCFrame }
	)
	entry.tween = tween
	tween.Completed:Connect(function()
		if entries[model] then
			removeEntry(model)
		end
	end)
	tween:Play()

	if rarity.announce or mutation == "Rainbow" or mutation == "Cosmic" then
		Net.fireAll("Announce", "Spawn", { id = character.id, rarity = rarityKey, mutation = mutation })
	end
end

function Conveyor.tryBuy(player: Player, model: Model)
	local entry = entries[model]
	if not entry or entry.sold then
		Net.notify(player, "Notify_Taken", nil, "error")
		return
	end
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - model:GetPivot().Position).Magnitude > 22 then
		Net.notify(player, "Notify_TooFar", nil, "error")
		return
	end
	if not Economy.freeSlot(player, data) then
		Net.notify(player, "Notify_NoPedestal", nil, "error")
		return
	end
	if not Economy.spend(player, data, entry.price, entry.id) then
		Net.notify(player, "Notify_NotEnoughCoins", nil, "error")
		return
	end

	entry.sold = true
	local position = model:GetPivot().Position
	removeEntry(model)

	local owned = Economy.addCharacter(player, entry.id, entry.mutation, "Normal")
	if not owned then
		data.coins += entry.price -- refund; should not happen after the slot check
		Economy.pushUpdate(player)
		return
	end
	data.stats.bought += 1

	local rarity = Rarities.byKey[Characters.byId[entry.id].rarity]
	Net.fire("Effect", player, "Buy", { position = position, id = entry.id, rarity = rarity.key })
	Economy.action(player, "buy", 1)
	if rarity.order >= 2 then
		Economy.action(player, "buyRare", 1)
	end
	if rarity.announce then
		Net.fireAll("Announce", "Bought", { player = player.DisplayName, id = entry.id, rarity = rarity.key })
	end
	pcall(AnalyticsService.LogCustomEvent, AnalyticsService, player, "BeltPurchase", rarity.order)
end

function Conveyor.init()
	folder = Instance.new("Folder")
	folder.Name = "BeltCharacters"
	folder.Parent = workspace

	-- Quick Buy pass owners get instant prompts; the client applies HoldDuration locally.

	task.spawn(function()
		while true do
			local event = Events.current()
			local interval = ConveyorConfig.SPAWN_INTERVAL * (event and event.spawnIntervalMult or 1)
			task.wait(interval * (0.8 + math.random() * 0.4))
			local ok, err = pcall(spawnOne)
			if not ok then
				warn("[Conveyor] spawn failed:", err)
			end
		end
	end)
end

-- Debug helper for tests: force-spawn a specific character.
function Conveyor.debugSpawn()
	spawnOne()
end

return Conveyor
