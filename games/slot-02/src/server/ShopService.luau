--!strict
-- Cosmetic shop: today's rotation bought with coins, equip what you own,
-- and show equipped trails and auras on characters. Every check runs on
-- the server; clients only ask.
--
-- Remotes (RemoteFunctions):
--   ShopState()        -> { day, rotation, owned, equipped, coins }
--   ShopBuy(id)        -> { ok, error? , state }
--   ShopEquip(id)      -> { ok, error?, state }   (id "" unequips nothing)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Net = require(ServerStorage.Common.Net)
local PlayerData = require(ServerStorage.Common.PlayerData)
local Telemetry = require(ServerStorage.Common.Telemetry)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Rng = require(ReplicatedStorage.CommonClient.Rng)
local TowerService = require(script.Parent.TowerService)

local ShopService = {}

local COSMETIC_FOLDER = "Cosmetic"

-- Hook for the "full shop" game pass (M3): when it returns true the player
-- can buy any item, not only today's rotation.
ShopService.canBuyAnything = function(_player: Player): boolean
	return false
end

local function today(): number
	return TowerService.current().tower.day
end

local function color(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function stateFor(player: Player): { [string]: any }
	local data = PlayerData.get(player)
	return {
		day = today(),
		rotation = Cosmetics.rotation(today(), Rng),
		owned = if data then data.owned else {},
		equipped = if data then data.equipped else {},
		coins = if data then data.coins else 0,
	}
end

local function addTrail(folder: Folder, root: BasePart, entry: Cosmetics.Item)
	local top = Instance.new("Attachment")
	top.Name = "TrailTop"
	top.Position = Vector3.new(0, 1, 0)
	top.Parent = root
	local bottom = Instance.new("Attachment")
	bottom.Name = "TrailBottom"
	bottom.Position = Vector3.new(0, -1, 0)
	bottom.Parent = root
	-- Attachments must sit in the part; the folder only tracks them for cleanup.
	local ref1 = Instance.new("ObjectValue")
	ref1.Value = top
	ref1.Parent = folder
	local ref2 = Instance.new("ObjectValue")
	ref2.Value = bottom
	ref2.Parent = folder

	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.6
	trail.LightEmission = 0.6
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(color(entry.color), color(entry.color2 or entry.color))
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Parent = folder
end

local function addAura(folder: Folder, root: BasePart, entry: Cosmetics.Item)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color(entry.color))
	emitter.LightEmission = 0.7
	emitter.Rate = 14
	emitter.Lifetime = NumberRange.new(0.8, 1.4)
	emitter.Speed = NumberRange.new(1, 2.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(0.35, 0)
	emitter.Transparency = NumberSequence.new(0.2, 1)
	emitter.Parent = root
	local ref = Instance.new("ObjectValue")
	ref.Value = emitter
	ref.Parent = folder
end

local function applyCosmetics(player: Player)
	local character = player.Character
	local data = PlayerData.get(player)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not data or not root or not root:IsA("BasePart") then
		return
	end
	-- Remove what was added before (attachments and emitters live in the root).
	local old = root:FindFirstChild(COSMETIC_FOLDER)
	if old then
		for _, child in old:GetChildren() do
			if child:IsA("ObjectValue") and child.Value then
				child.Value:Destroy()
			end
		end
		old:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = COSMETIC_FOLDER
	folder.Parent = root
	for _, id in data.equipped do
		local entry = Cosmetics.get(id)
		if entry and data.owned[id] then
			if entry.kind == "trail" then
				addTrail(folder, root, entry)
			elseif entry.kind == "aura" then
				addAura(folder, root, entry)
			end
		end
	end
end

local function buy(player: Player, id: string): { [string]: any }
	local data = PlayerData.get(player)
	local entry = Cosmetics.get(id)
	if not data or not entry then
		return { ok = false, error = "Unknown item", state = stateFor(player) }
	end
	if data.owned[id] then
		return { ok = false, error = "Already owned", state = stateFor(player) }
	end
	if entry.exclusive then
		-- Exclusive items come from passes or events, never from the shop,
		-- even with the full-shop pass.
		return { ok = false, error = "Not for sale", state = stateFor(player) }
	end
	if not Cosmetics.isOnSale(id, today(), Rng) and not ShopService.canBuyAnything(player) then
		return { ok = false, error = "Not in today's shop", state = stateFor(player) }
	end
	if data.coins < entry.price then
		return { ok = false, error = "Not enough coins", state = stateFor(player) }
	end
	data.coins -= entry.price
	data.owned[id] = true
	data.equipped[entry.kind] = id
	Telemetry.event(player, "shop_buy_" .. entry.kind, entry.price)
	Net.fire(player, "Coins", data.coins)
	applyCosmetics(player)
	return { ok = true, state = stateFor(player) }
end

local function equip(player: Player, id: string): { [string]: any }
	local data = PlayerData.get(player)
	local entry = Cosmetics.get(id)
	if not data or not entry or not data.owned[id] then
		return { ok = false, error = "You don't own that", state = stateFor(player) }
	end
	if data.equipped[entry.kind] == id then
		data.equipped[entry.kind] = nil -- equipping again takes it off
	else
		data.equipped[entry.kind] = id
	end
	applyCosmetics(player)
	return { ok = true, state = stateFor(player) }
end

function ShopService.start()
	local t = Net.t
	Net.handle("ShopState", {}, stateFor, { rate = 2, burst = 5 })
	Net.handle("ShopBuy", { t.string(40) }, buy, { rate = 2, burst = 4 })
	Net.handle("ShopEquip", { t.string(40) }, equip, { rate = 4, burst = 8 })

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			PlayerData.waitFor(player)
			applyCosmetics(player)
		end)
		if player.Character then
			PlayerData.waitFor(player)
			applyCosmetics(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

-- Kept for callers that need to refresh visuals (e.g. after a pass grant).
ShopService.applyCosmetics = applyCosmetics

return ShopService
