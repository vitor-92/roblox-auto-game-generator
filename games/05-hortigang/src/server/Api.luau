--!nocheck
-- Menu requests over the `Api` RemoteFunction (port of the /api routes in
-- packages/server/src/api.ts). The server decides everything; the client only names
-- what it wants.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local S = require(ReplicatedStorage.Shared.Sim)
local Profiles = require(script.Parent.Profiles)
local Ranking = require(script.Parent.Ranking)
local Products = require(script.Parent.Products)
local Lobby = require(script.Parent.Lobby)

local Api = {}

local function nowMs()
	return DateTime.now().UnixTimestampMillis
end

local function shopView(profile)
	local at = nowMs()
	local day = S.shopDay(at)
	return { day = day, nextDayInMs = S.msToNextShopDay(at), offers = S.shopOffers(profile, day), packs = Products.list() }
end

local handlers = {}

-- Everything the menus need at start.
function handlers.profile(player)
	local data = Profiles.load(player)
	return { profile = data.profile, meta = { tutorialDone = data.meta.tutorialDone, settings = data.meta.settings } }
end

function handlers.upgrade(player, args)
	local character = args and args.character
	if type(character) ~= "string" or not S.isCharacterId(character) then
		return { error = "bad request" }
	end
	local nextProfile = Profiles.update(player, function(p)
		return S.upgrade(p, character)
	end)
	if not nextProfile then
		return { error = "not enough tokens" }
	end
	Lobby.attachProfile(player, nextProfile)
	return { profile = nextProfile }
end

function handlers.skin(player, args)
	local character = args and args.character
	local skin = args and args.skin
	if skin == false then
		skin = nil
	end
	if type(character) ~= "string" or not S.isCharacterId(character) or (skin ~= nil and not S.isSkinId(skin)) then
		return { error = "bad request" }
	end
	local nextProfile = Profiles.update(player, function(p)
		return S.chooseSkin(p, character, skin)
	end)
	if not nextProfile then
		return { error = "skin not owned" }
	end
	Lobby.attachProfile(player, nextProfile)
	return { profile = nextProfile }
end

function handlers.shop(player)
	local data = Profiles.load(player)
	return shopView(data.profile)
end

function handlers.buy(player, args)
	local offer = args and args.offer
	if type(offer) ~= "string" or #offer > 96 then
		return { error = "bad request" }
	end
	local day = S.shopDay(nowMs())
	local refusal = "unknown-offer"
	local nextProfile = Profiles.update(player, function(p)
		local result = S.purchase(p, offer, day)
		refusal = result.refusal
		return result.profile
	end)
	if not nextProfile then
		return { error = refusal or "unknown-offer" }
	end
	task.spawn(Profiles.save, player.UserId)
	Lobby.attachProfile(player, nextProfile)
	local view = shopView(nextProfile)
	view.profile = nextProfile
	return view
end

function handlers.buyPack(player, args)
	return { ok = Products.prompt(player, args and args.pack) }
end

function handlers.ranking(player)
	local data = Profiles.load(player)
	return Ranking.view(player, data.profile)
end

function handlers.tutorialDone(player)
	local data = Profiles.load(player)
	data.meta.tutorialDone = true
	Profiles.markDirty(player)
	return { ok = true }
end

function handlers.settings(player, args)
	local data = Profiles.load(player)
	if type(args) == "table" then
		local clean = {}
		for k, v in args do
			if type(k) == "string" and #k < 32 and (type(v) == "boolean" or type(v) == "number" or (type(v) == "string" and #v < 32)) then
				clean[k] = v
			end
		end
		data.meta.settings = clean
		Profiles.markDirty(player)
	end
	return { ok = true }
end

function handlers.pause(player, args)
	Lobby.setPaused(player, args and args.paused)
	return { ok = true }
end

function Api.handle(player, name, args)
	local handler = type(name) == "string" and handlers[name]
	if not handler then
		return { error = "unknown request" }
	end
	local ok, result = pcall(handler, player, args)
	if not ok then
		warn(`[api] {name} failed: {result}`)
		return { error = "server error" }
	end
	return result
end

return Api
