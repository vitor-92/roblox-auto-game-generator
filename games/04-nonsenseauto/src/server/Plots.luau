-- Plot ownership, pedestal rendering, sell / fuse / buy-pedestal prompts and the vault.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CharacterBuilder = require(Shared.CharacterBuilder)
local EconomyConfig = require(Shared.Config.Economy)
local Mutations = require(Shared.Config.Mutations)
local Layout = require(Shared.Layout)
local Pricing = require(Shared.Pricing)

local Economy = require(script.Parent.Economy)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)

local Plots = {}

local ownerOf: { [number]: Player } = {}
local plotOf: { [Player]: number } = {}
-- Spawned models per player, by character uid.
local models: { [Player]: { [number]: Model } } = {}
local lastVaultTouch: { [Player]: number } = {}

local PEDESTAL_TOP = 1.6

function Plots.plotOf(player: Player): number?
	return plotOf[player]
end

local function slotCFrame(plotIndex: number, slot: number): CFrame
	local plot = World.plots[plotIndex]
	return plot.cframe * Layout.pedestalOffset(slot) * CFrame.new(0, PEDESTAL_TOP, 0)
end

function Plots.slotPosition(player: Player, slot: number): Vector3?
	local index = plotOf[player]
	return if index then slotCFrame(index, slot).Position else nil
end

local function makePrompt(
	parent: Instance,
	kind: string,
	owner: Player,
	actionText: string,
	key: Enum.KeyCode,
	hold: number
)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = kind .. "Prompt"
	prompt:SetAttribute("PromptKind", kind)
	prompt:SetAttribute("OwnerUserId", owner.UserId)
	prompt.ActionText = actionText
	prompt.KeyboardKeyCode = key
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Default
	-- Push the prompt below the pedestal on screen so it does not cover the name labels.
	prompt.UIOffset = Vector2.new(0, 70)
	prompt.Parent = parent
	return prompt
end

local function clearPrompts(pedestal: BasePart)
	for _, child in pedestal:GetChildren() do
		if child:IsA("ProximityPrompt") then
			child:Destroy()
		end
	end
end

-- Rendering -------------------------------------------------------------------

local function renderPedestals(player: Player, data: PlayerData.Data)
	local index = plotOf[player]
	if not index then
		return
	end
	local plot = World.plots[index]
	local max = Economy.maxPedestals(player, data)
	local occupied: { [number]: PlayerData.OwnedCharacter } = {}
	local copies: { [string]: number } = {}
	local function fuseKey(owned: PlayerData.OwnedCharacter): string
		return owned.id .. "|" .. owned.mutation .. "|" .. owned.size
	end
	for _, owned in data.characters do
		occupied[owned.slot] = owned
		copies[fuseKey(owned)] = (copies[fuseKey(owned)] or 0) + 1
	end
	local canBuy = data.pedestalsBought < EconomyConfig.MAX_BOUGHT_PEDESTALS

	for slot, pedestal in plot.pedestals do
		clearPrompts(pedestal)
		if slot <= max then
			pedestal.Transparency = 0
			pedestal.CanCollide = true
			pedestal.Color = Color3.fromRGB(250, 250, 250)
			pedestal.Material = Enum.Material.SmoothPlastic
			local owned = occupied[slot]
			if owned then
				makePrompt(pedestal, "Sell", player, "Vender", Enum.KeyCode.R, 0.8)
				-- Only offer fusion when it can actually happen (keeps the screen clean).
				local size = Mutations.sizeByKey[owned.size]
				local canGrow = Mutations.sizes[size.order + 1] ~= nil
				if canGrow and (copies[fuseKey(owned)] or 0) >= Mutations.FUSE_COUNT then
					makePrompt(pedestal, "Fuse", player, "Fundir", Enum.KeyCode.F, 0.3)
				end
			end
		elseif slot == max + 1 and canBuy then
			pedestal.Transparency = 0.6
			pedestal.CanCollide = false
			pedestal.Color = Color3.fromRGB(120, 255, 140)
			pedestal.Material = Enum.Material.Neon
			local prompt = makePrompt(pedestal, "BuyPedestal", player, "Comprar pedestal", Enum.KeyCode.E, 0.3)
			prompt:SetAttribute("Price", EconomyConfig.pedestalPrice(data.pedestalsBought))
		else
			pedestal.Transparency = 1
			pedestal.CanCollide = false
		end
	end
end

local function renderCharacters(player: Player, data: PlayerData.Data)
	local index = plotOf[player]
	if not index then
		return
	end
	local spawned = models[player] or {}
	models[player] = spawned
	local folder = workspace:FindFirstChild("Brainrots")

	local alive = {}
	for _, owned in data.characters do
		alive[owned.uid] = true
		local model = spawned[owned.uid]
		if
			model
			and (
				model:GetAttribute("Slot") ~= owned.slot
				or model:GetAttribute("Size") ~= owned.size
				or model:GetAttribute("Mutation") ~= owned.mutation
			)
		then
			model:Destroy()
			model = nil
		end
		if not model then
			local newModel = CharacterBuilder.build(owned.id, owned.mutation, owned.size)
			newModel:SetAttribute("OwnerUserId", player.UserId)
			newModel:SetAttribute("Uid", owned.uid)
			newModel:SetAttribute("Slot", owned.slot)
			newModel:SetAttribute("Mutation", owned.mutation)
			newModel:SetAttribute("Income", Pricing.characterIncome(owned.id, owned.mutation, owned.size))
			newModel:PivotTo(slotCFrame(index, owned.slot))
			CollectionService:AddTag(newModel, "Brainrot")
			newModel.Parent = folder
			spawned[owned.uid] = newModel
		end
	end
	for uid, model in spawned do
		if not alive[uid] then
			model:Destroy()
			spawned[uid] = nil
		end
	end
end

function Plots.render(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	renderPedestals(player, data)
	renderCharacters(player, data)
end

-- Ownership ---------------------------------------------------------------------

function Plots.teleportHome(player: Player)
	local index = plotOf[player]
	local character = player.Character
	if index and character then
		character:PivotTo(World.plots[index].spawn)
	end
end

local function assign(player: Player)
	for index = 1, #World.plots do
		if not ownerOf[index] then
			ownerOf[index] = player
			plotOf[player] = index
			local model = World.plots[index].model
			model:SetAttribute("OwnerUserId", player.UserId)
			model:SetAttribute("OwnerName", player.DisplayName)
			player:SetAttribute("PlotIndex", index)
			return
		end
	end
	warn("[Plots] no free plot for", player.Name)
end

local function release(player: Player)
	local index = plotOf[player]
	for _, model in models[player] or {} do
		model:Destroy()
	end
	models[player] = nil
	plotOf[player] = nil
	lastVaultTouch[player] = nil
	if index then
		ownerOf[index] = nil
		local plot = World.plots[index]
		plot.model:SetAttribute("OwnerUserId", nil)
		plot.model:SetAttribute("OwnerName", nil)
		for _, pedestal in plot.pedestals do
			clearPrompts(pedestal)
			pedestal.Transparency = 1
			pedestal.CanCollide = false
		end
	end
end

-- Actions -------------------------------------------------------------------------

local function characterAtSlot(data: PlayerData.Data, slot: number): PlayerData.OwnedCharacter?
	for _, owned in data.characters do
		if owned.slot == slot then
			return owned
		end
	end
	return nil
end

local function sell(player: Player, slot: number)
	local data = PlayerData.get(player)
	local owned = data and characterAtSlot(data, slot)
	if not data or not owned then
		return
	end
	if #data.characters <= 1 then
		return -- always keep at least one earner
	end
	local value = Pricing.sellValue(owned.id, owned.mutation, owned.size)
	Economy.removeCharacter(player, owned.uid)
	data.coins += value
	Net.notify(player, "Notify_Sold", { amount = value }, "money")
	Net.fire("Effect", player, "Sell", { position = Plots.slotPosition(player, slot) })
	Economy.pushUpdate(player)
end

local function fuse(player: Player, slot: number)
	local data = PlayerData.get(player)
	local target = data and characterAtSlot(data, slot)
	if not data or not target then
		return
	end
	local size = Mutations.sizeByKey[target.size]
	local nextSize = Mutations.sizes[size.order + 1]
	if not nextSize then
		Net.notify(player, "Notify_FuseMax", nil, "error")
		return
	end
	local others = {}
	for _, owned in data.characters do
		if
			owned.uid ~= target.uid
			and owned.id == target.id
			and owned.mutation == target.mutation
			and owned.size == target.size
		then
			table.insert(others, owned)
		end
	end
	if #others < Mutations.FUSE_COUNT - 1 then
		Net.notify(player, "Notify_FuseNeed", nil, "error")
		return
	end
	for i = 1, Mutations.FUSE_COUNT - 1 do
		local _, position = Economy.findCharacter(data, others[i].uid)
		if position then
			table.remove(data.characters, position)
		end
	end
	target.size = nextSize.key
	data.stats.fused += 1
	Net.fire("Effect", player, "Fuse", {
		position = Plots.slotPosition(player, slot),
		id = target.id,
		size = target.size,
	})
	Economy.action(player, "fuse", 1)
	Economy.charactersChanged(player)
end

local function buyPedestal(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	if data.pedestalsBought >= EconomyConfig.MAX_BOUGHT_PEDESTALS then
		Net.notify(player, "Notify_PedestalMax", nil, "error")
		return
	end
	local price = EconomyConfig.pedestalPrice(data.pedestalsBought)
	if not Economy.spend(player, data, price, "Pedestal") then
		Net.notify(player, "Notify_NotEnoughCoins", nil, "error")
		return
	end
	data.pedestalsBought += 1
	Net.notify(player, "Notify_PedestalBought", nil, "success")
	Economy.charactersChanged(player)
end

local function onPrompt(prompt: ProximityPrompt, player: Player)
	local kind = prompt:GetAttribute("PromptKind")
	local ownerId = prompt:GetAttribute("OwnerUserId")
	if ownerId ~= player.UserId then
		return
	end
	local pedestal = prompt.Parent
	local slot = pedestal and pedestal:GetAttribute("Slot")
	if typeof(slot) ~= "number" then
		return
	end
	if kind == "Sell" then
		sell(player, slot)
	elseif kind == "Fuse" then
		fuse(player, slot)
	elseif kind == "BuyPedestal" then
		buyPedestal(player)
	end
end

local function onVaultTouched(plotIndex: number, hit: BasePart)
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	if not player or ownerOf[plotIndex] ~= player then
		return
	end
	local now = os.clock()
	if now - (lastVaultTouch[player] or 0) < 0.6 then
		return
	end
	lastVaultTouch[player] = now
	Economy.collectVault(player)
end

function Plots.init()
	for index, plot in World.plots do
		plot.vault.Touched:Connect(function(hit)
			onVaultTouched(index, hit)
		end)
		local pad = plot.model:FindFirstChild("VaultPad")
		if pad and pad:IsA("BasePart") then
			pad.Touched:Connect(function(hit)
				onVaultTouched(index, hit)
			end)
		end
	end

	ProximityPromptService.PromptTriggered:Connect(onPrompt)

	PlayerData.onLoaded(function(player)
		assign(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.1)
			Plots.teleportHome(player)
		end)
		Plots.teleportHome(player)
	end)

	Economy.onCharactersChanged(function(player)
		Plots.render(player)
	end)

	Players.PlayerRemoving:Connect(release)

	Net.handle("home", 2, function(player)
		Plots.teleportHome(player)
		return true
	end)
end

return Plots
