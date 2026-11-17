-- Headless server scenarios: `lune run tests/server/scenarios`
-- Runs the real Lobby/Room/Profiles code with mocked Roblox APIs: every mode, training,
-- tutorial, private rooms, ranked, leaving and rejoining. Fails on any error or warning.
local process = require("@lune/process")
local H = require("./harness")
local S = H.S

local Lobby = H.module("Lobby")
local Profiles = H.module("Profiles")
local Api = H.module("Api")

local inbox = {} -- player -> list of messages
-- What Roblox remotes can carry: arrays (1..n, no holes) or string-keyed dictionaries, no mixes,
-- no NaN/inf (sent but surprising), no functions/userdata.
local badShapes = {}
local function validate(v, path, seen)
	local t = type(v)
	if t == "function" or t == "userdata" or t == "thread" then
		badShapes[path .. ": " .. t] = true
	elseif t == "number" then
		if v ~= v then
			badShapes[path .. ": NaN"] = true
		end
	elseif t == "table" then
		if seen[v] then
			badShapes[path .. ": cycle"] = true
			return
		end
		seen[v] = true
		local n, numeric, strings = #v, 0, 0
		for k, x in v do
			if type(k) == "number" then
				numeric += 1
			elseif type(k) == "string" then
				strings += 1
			else
				badShapes[path .. ": key type " .. type(k)] = true
			end
			validate(x, path .. "." .. tostring(k), seen)
		end
		if numeric > 0 and strings > 0 then
			badShapes[path .. ": mixed keys"] = true
		elseif numeric > 0 and numeric ~= n then
			badShapes[path .. ": sparse array"] = true
		end
		seen[v] = nil
	end
end
local function send(player, message)
	validate(message, message.t or "?", {})
	inbox[player] = inbox[player] or {}
	table.insert(inbox[player], message)
end
Lobby.init(send)

local failures = 0
local function check(cond, what)
	if not cond then
		failures += 1
		print("FAIL " .. what)
	end
end

local function last(player, t)
	local list = inbox[player] or {}
	for i = #list, 1, -1 do
		if list[i].t == t then
			return list[i]
		end
	end
	return nil
end

local function count(player, t)
	local n = 0
	for _, m in inbox[player] or {} do
		if m.t == t then
			n += 1
		end
	end
	return n
end

local rng = 1
local function rand()
	local r = S.nextRandom(rng)
	rng = r.state
	return r.value
end

local Room = H.module("Room")
local function runTicks(n, players)
	for i = 1, n do
		if i % 2 == 0 then
			for _, p in players do
				Lobby.input(p, Room.sanitizeInput(rand() * 2 - 1, rand() * 2 - 1, rand() * 6 - 3, rand() * 6 - 3, if rand() < 0.3 then 1 elseif rand() < 0.05 then 2 else 0), i)
			end
		end
		Lobby.tick()
	end
end

local nextUser = 100
local function newPlayer()
	nextUser += 1
	local p = H.player(nextUser)
	Profiles.load(p)
	return p
end

-- Every mode, public: a full match plus the restart.
for _, mode in S.MODE_IDS or { "food-fight" } do
	local p = newPlayer()
	Lobby.join(p, { mode = mode, character = S.CHARACTER_IDS[(nextUser % #S.CHARACTER_IDS) + 1] })
	check(last(p, "welcome") ~= nil, mode .. ": welcome")
	local maxTicks = 30 * 60 * 7
	local ticks = 0
	while ticks < maxTicks do
		runTicks(300, { p })
		ticks += 300
		local snap = last(p, "snapshot")
		if snap and snap.match and snap.match.phase == "ended" then
			break
		end
	end
	local snap = last(p, "snapshot")
	check(snap ~= nil and snap.match ~= nil and snap.match.phase == "ended", mode .. ": match ended (" .. ticks / 30 .. " s)")
	runTicks(30 * 10, { p })
	check(count(p, "welcome") >= 2, mode .. ": room restarted")
	check(count(p, "progress") >= 1, mode .. ": chest credited")
	local prof = Profiles.profile(p)
	check(prof.matches >= 1, mode .. ": match counted in profile")
	print(`{mode}: ended after ~{ticks / 30}s, snapshots {count(p, "snapshot")}, chest {count(p, "progress")}`)
	Lobby.leave(p, false)
end

-- Quick match puts two players in the same room.
do
	local a, b = newPlayer(), newPlayer()
	Lobby.join(a, { mode = "quick", character = "carrot-sniper" })
	Lobby.join(b, { mode = "quick", character = "carrot-sniper" })
	local wa, wb = last(a, "welcome"), last(b, "welcome")
	check(wa and wb and wa.roomId == wb.roomId, "quick: same room")
	check(wa and wb and wa.team ~= wb.team, "quick: opposite teams")
	runTicks(90, { a, b })
	-- b drops (left the game): seat kept, then rejoins.
	Lobby.leave(b, true)
	runTicks(30, { a })
	Lobby.join(b, { mode = "quick", character = "carrot-sniper" })
	check(last(b, "welcome").heroId == wb.heroId, "rejoin: same seat")
	Lobby.leave(a, false)
	Lobby.leave(b, false)
end

-- Private room by code; a second player joins with the code; team switch.
do
	local a, b = newPlayer(), newPlayer()
	Lobby.join(a, { mode = "melon", character = "broccoli-tank", create = true, botLevel = "hard", equalLevels = true })
	local code = last(a, "welcome").roomCode
	check(code ~= nil and #code == 5, "private: code")
	Lobby.join(b, { mode = "melon", character = "et-abductor", room = string.lower(code) })
	check(last(b, "welcome") and last(b, "welcome").roomId == last(a, "welcome").roomId, "private: joined by code")
	local before = last(b, "welcome").team
	Lobby.switchTeam(b, if before == "blue" then "red" else "blue")
	check(last(b, "welcome").team ~= before, "private: team switch")
	local c = newPlayer()
	Lobby.join(c, { mode = "melon", character = "et-abductor", room = "ZZZZZ" })
	check(last(c, "error") ~= nil, "private: bad code errors")
	runTicks(60, { a, b })
	Lobby.leave(a, false)
	Lobby.leave(b, false)
end

-- Training with bots (chest without Magic Seeds) and pause.
do
	local p = newPlayer()
	Lobby.join(p, { mode = "food-fight", character = "tomato-kamikaze", training = true, botLevel = "easy" })
	check(last(p, "welcome").training == true, "training: flagged")
	Lobby.setPaused(p, true)
	local t0 = last(p, "snapshot") and last(p, "snapshot").tick
	runTicks(60, { p })
	Lobby.setPaused(p, false)
	for _ = 1, 40 do
		runTicks(300, { p })
		local snap = last(p, "snapshot")
		if snap and snap.match and snap.match.phase == "ended" then
			break
		end
	end
	runTicks(60, { p })
	local prog = last(p, "progress")
	check(prog ~= nil and prog.reward.chest.magicSeeds == 0, "training: chest without magic seeds")
	Lobby.leave(p, false)
	local _ = t0
end

-- Tutorial room.
do
	local p = newPlayer()
	Lobby.join(p, { mode = "quick", character = "garlic-healer", tutorial = true })
	local w = last(p, "welcome")
	check(w ~= nil and w.tutorial == true, "tutorial: welcome")
	runTicks(120, { p })
	local snap = last(p, "snapshot")
	check(snap ~= nil and snap.tutorial ~= nil and snap.tutorial.step ~= nil, "tutorial: state in snapshots")
	Lobby.leave(p, false)
end

-- Ranked: locked before 5 matches, then opens; waits 20 s, then plays and moves points.
do
	local p = newPlayer()
	Lobby.join(p, { mode = "quick", character = "carrot-sniper", ranked = true })
	check(last(p, "error") ~= nil, "ranked: locked for new profiles")
	Profiles.update(p, function(prof)
		local n = table.clone(prof)
		n.matches = 5
		return n
	end)
	Lobby.join(p, { mode = "quick", character = "carrot-sniper", ranked = true })
	local w = last(p, "welcome")
	check(w ~= nil and w.ranked == true and w.waiting ~= nil, "ranked: waiting room")
	for _ = 1, 50 do
		runTicks(300, { p })
		local snap = last(p, "snapshot")
		if snap and snap.match and snap.match.phase == "ended" then
			break
		end
	end
	runTicks(30, { p })
	check(last(p, "ranked") ~= nil, "ranked: points moved")
	Lobby.leave(p, false)
end

-- Menu API.
do
	local p = newPlayer()
	local prof = Api.handle(p, "profile")
	check(prof.profile ~= nil, "api: profile")
	local shop = Api.handle(p, "shop")
	check(shop.offers ~= nil and #shop.offers > 0, "api: shop offers")
	local refused = Api.handle(p, "buy", { offer = shop.offers[1].id })
	check(refused.error == "not-enough-magic-seeds", "api: buy refused without seeds")
	Profiles.update(p, function(pr)
		local n = table.clone(pr)
		n.magicSeeds = 500
		return n
	end)
	local bought = Api.handle(p, "buy", { offer = shop.offers[1].id })
	check(bought.profile ~= nil and bought.profile.magicSeeds < 500, "api: buy works")
	local up = Api.handle(p, "upgrade", { character = "carrot-sniper" })
	check(up.error == "not enough tokens", "api: upgrade refused without tokens")
	local rk = Api.handle(p, "ranking")
	check(rk.season ~= nil, "api: ranking view")
	check(Api.handle(p, "nope").error ~= nil, "api: unknown request")
end

-- Persistence: profiles saved and read back; ranking lists the ranked player.
do
	local p = newPlayer()
	Profiles.update(p, function(pr)
		local n = table.clone(pr)
		n.magicSeeds = 42
		return n
	end)
	check(Profiles.save(p.UserId), "persist: saved")
	Profiles.release(p)
	local data = Profiles.load(p)
	check(data.profile.magicSeeds == 42, "persist: read back")
end
-- Robux packs: products found by name; receipts credit once (idempotent).
do
	local Products = H.module("Products")
	local Market = H.services.MarketplaceService
	Products.onCredited(function(player, profile, seeds)
		send(player, { t = "purchase", profile = profile, magicSeeds = seeds, seeds = seeds })
	end)
	Products.refresh(true)
	local packs = Products.list()
	check(#packs == 4, "products: 4 packs found by name")
	check(packs[3] and packs[3].productId == 9003 and packs[3].robux == 800, "products: 1.000 matched with price")
	local p = newPlayer()
	check(Api.handle(p, "buyPack", { pack = "magic-seeds-500" }).ok == true, "products: prompt")
	check(Market.prompts[#Market.prompts].id == 9002, "products: prompted the right product")
	local before = Profiles.profile(p).magicSeeds
	local receipt = { PlayerId = p.UserId, ProductId = 9002, PurchaseId = "r-1" }
	check(Market.ProcessReceipt(receipt) == "ProductPurchaseDecision.PurchaseGranted", "products: granted")
	check(Profiles.profile(p).magicSeeds == before + 550, "products: 500 + 50 bonus credited")
	check(Market.ProcessReceipt(receipt) == "ProductPurchaseDecision.PurchaseGranted", "products: repeat granted")
	check(Profiles.profile(p).magicSeeds == before + 550, "products: repeat not credited twice")
	check(Market.ProcessReceipt({ PlayerId = p.UserId, ProductId = 4242, PurchaseId = "r-2" }) == "ProductPurchaseDecision.NotProcessedYet", "products: unknown product refused")
	check(count(p, "purchase") >= 1, "products: client told")
end
local anyRanked = false
for name in H.stores do
	if string.find(name, "ranked") then
		anyRanked = true
	end
end
check(anyRanked, "ranking: ordered store written")

for shape in badShapes do
	failures += 1
	print("BAD SHAPE " .. shape)
end
print(`warnings: {H.warnings}, failures: {failures}`)
process.exit(if failures > 0 or H.warnings > 0 then 1 else 0)
