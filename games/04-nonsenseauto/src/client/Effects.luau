-- Reacts to server feedback: Effect, Announce, Notify and EventState remotes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Characters = require(Shared.Config.Characters)
local EventsConfig = require(Shared.Config.Events)
local Format = require(Shared.Format)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)

local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)
local Lang = require(script.Parent.Lang)
local Notify = require(script.Parent.Notify)
local Sound = require(script.Parent.Sound)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)
local WorldFx = require(script.Parent.WorldFx)

local Effects = {}

local function rarityOf(id: string)
	local character = Characters.byId[id]
	return Rarities.byKey[character and character.rarity or "Common"]
end

local handlers: { [string]: (any) -> () } = {}

handlers.Collect = function(info)
	local position = WorldFx.vaultPosition()
	if position then
		Juice.floatText(position + Vector3.new(0, 3, 0), "+💰" .. Format.short(info.amount), Ui.colors.cash, 10)
		Juice.burst(position, Ui.colors.cash, 30)
	end
	Juice.shake(0.4, 0.2)
	Sound.play("Coin")
	Ui.pop(Hud.cashLabel(), 0.25)
end

handlers.Buy = function(info)
	local rarity = Rarities.byKey[info.rarity]
	Juice.burst(info.position, rarity.color, 15 + rarity.order * 10, if rarity.order >= 4 then "big" else nil)
	Juice.shake(0.3 + rarity.order * 0.25, 0.25 + rarity.order * 0.05)
	Sound.play("Buy", 0.9 + rarity.order * 0.08)
	Notify.key("Notify_Bought", { name = Lang.characterName(info.id) }, "success")
	if rarity.order >= 4 then
		Juice.flash(rarity.color, 0.5)
	end
end

handlers.NewCharacter = function(info)
	local rarity = rarityOf(info.id)
	Notify.banner(
		Lang.t("Announce_New", { name = Lang.fullName(info.id, info.mutation) }),
		rarity.color,
		Lang.t("Rarity_" .. rarity.key)
	)
	Sound.play("NewCharacter")
end

handlers.Fuse = function(info)
	local size = Mutations.sizeByKey[info.size]
	Juice.burst(info.position, Ui.colors.purple, 80, "big")
	Juice.burst(info.position, Ui.colors.gold, 40, "big")
	Juice.shake(1.6, 0.6)
	Juice.flash(Color3.fromRGB(255, 255, 255), 0.4)
	Sound.play("Fuse")
	Notify.banner(
		Lang.t("Notify_Fused", { name = Lang.characterName(info.id), size = Lang.t("Size_" .. size.key) }),
		Ui.colors.purple
	)
end

handlers.Sell = function(info)
	if info.position then
		Juice.burst(info.position, Ui.colors.cash, 20)
	end
	Sound.play("Coin", 0.8)
end

handlers.Reward = function(summary)
	if next(summary) == nil then
		return
	end
	Sound.play("Reward")
	Notify.key("Notify_Reward", { text = Lang.rewardText(summary) }, "success")
end

handlers.Rebirth = function(info)
	Juice.flash(Ui.colors.purple, 1.2)
	Juice.shake(2, 1)
	Sound.play("Rebirth")
	Notify.banner(Lang.t("Notify_Rebirth", { n = info.rebirths, mult = info.mult }), Ui.colors.purple, nil, 3)
end

local function onAnnounce(kind: string, info)
	if kind == "Spawn" then
		local rarity = Rarities.byKey[info.rarity]
		local name = Lang.fullName(info.id, info.mutation)
		Notify.banner(
			Lang.t("Announce_Spawn", { rarity = string.upper(Lang.t("Rarity_" .. rarity.key)), name = name }),
			rarity.color,
			nil,
			3
		)
		Sound.play("RareSpawn")
		Juice.shake(0.5 + rarity.order * 0.2, 0.4)
	elseif kind == "Bought" then
		Notify.key("Announce_Bought", { player = info.player, name = Lang.characterName(info.id) }, "info")
	elseif kind == "Rebirth" then
		Notify.toast(`🔁 {info.player} - Rebirth {info.n}!`, "info")
	end
end

local function onEventState(event)
	Hud.setEvent(event)
	WorldFx.setEvent(event)
	if event then
		local def = EventsConfig.byKey[event.key]
		Notify.banner(Lang.t("Event_" .. event.key), def and def.color, Lang.t("Event_" .. event.key .. "_Desc"), 4)
		Sound.play("EventStart")
		Juice.shake(0.8, 0.5)
	end
end

function Effects.init()
	Store.remote("Effect").OnClientEvent:Connect(function(kind, info)
		local handler = handlers[kind]
		if handler then
			handler(info or {})
		end
	end)
	Store.remote("Announce").OnClientEvent:Connect(onAnnounce)
	Store.remote("Notify").OnClientEvent:Connect(function(key, args, kind)
		if args and args.amount and typeof(args.amount) == "number" then
			args.amount = "💰" .. Format.short(args.amount)
		end
		Notify.key(key, args, kind)
	end)
	Store.remote("EventState").OnClientEvent:Connect(onEventState)
end

return Effects
