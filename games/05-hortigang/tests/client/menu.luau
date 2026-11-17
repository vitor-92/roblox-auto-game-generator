-- Opens every menu screen with the real UI code on @lune/roblox instances:
-- `lune run tests/client/menu`. Server answers come from the real sim rules.
local process = require("@lune/process")
local H = require("./harness")
local S = H.S
local Instance = H.Instance

local Client = H.node(H.ROOT .. "/src/client")
local Signal = H.req(Client.Signal)
local Menu = H.req(Client.UI.Menu)
local Chest = H.req(Client.UI.Chest)
local TutorialCard = H.req(Client.UI.TutorialCard)
local MenuSettings = H.req(Client.UI.MenuSettings)
local Locale = H.req(Client.Locale)

-- Every text that goes through Locale.t without an entry (or without en/es) is recorded.
Locale.debug = true
Locale.set("pt")

local NOW = 1763200000000

local profile = S.welcomeProfile("1")
profile.magicSeeds = 320
profile.matches = 7
profile.wins = 3
profile.characters["carrot-sniper"] = { level = 9, tokens = 40 }
profile.skins = { "carrot-pirate" }

local played = {}
local gui = Instance.new("ScreenGui")
local App = {
	profile = profile,
	meta = { tutorialDone = false, settings = {} },
	profileChanged = Signal.new(),
	messageReceived = Signal.new(),
	selection = { character = "carrot-sniper", mode = "quick", botLevel = "medium", superKey = "Q", sfx = true, music = true, equalLevels = false, lang = "" },
	player = { DisplayName = "Tester", Name = "tester", UserId = 1 },
	screenGui = gui,
}
function App.setProfile(p)
	App.profile = p
	App.profileChanged:fire(p)
end
function App.loadProfile()
	return App.profile
end
function App.saveSelection() end
function App.play(opts)
	table.insert(played, opts)
end
function App.toMenu() end
function App.api(name, args)
	local day = S.shopDay(NOW)
	if name == "profile" then
		return { profile = App.profile, meta = App.meta }
	elseif name == "shop" then
		return { day = day, nextDayInMs = S.msToNextShopDay(NOW), offers = S.shopOffers(App.profile, day), packs = { { id = "magic-seeds-100", productId = 1, robux = 80, magicSeeds = 100, bonus = 0 } } }
	elseif name == "buy" then
		local r = S.purchase(App.profile, args.offer, day)
		if r.profile then
			App.setProfile(r.profile)
			return { profile = r.profile, offers = S.shopOffers(r.profile, day), day = day, nextDayInMs = 1000 }
		end
		return { error = r.refusal }
	elseif name == "upgrade" then
		local p = S.upgrade(App.profile, args.character)
		if p then
			App.setProfile(p)
			return { profile = p }
		end
		return { error = "not enough tokens" }
	elseif name == "skin" then
		local p = S.chooseSkin(App.profile, args.character, if args.skin == false then nil else args.skin)
		if p then
			App.setProfile(p)
			return { profile = p }
		end
		return { error = "skin not owned" }
	elseif name == "ranking" then
		local season = S.seasonOf(NOW)
		local state = S.rankedOf(App.profile, season)
		return {
			season = season,
			seasonName = S.seasonName(season),
			seasonEndsInMs = S.msToSeasonEnd(NOW),
			mode = S.rankedMode(NOW),
			modeEndsInMs = S.msToNextRankedMode(NOW),
			top = { { position = 1, userId = 9, name = "Ana", points = 1520 }, { position = 2, userId = 1, name = "Tester", points = 300 } },
			me = { name = "Tester", points = state.points, best = state.best, wins = state.wins, losses = state.losses, position = 2, matches = App.profile.matches },
		}
	end
	return { ok = true }
end

local failures = 0
local function check(name, fn)
	local ok, err = pcall(fn)
	print((if ok then "ok   " else "FAIL ") .. name .. (if ok then "" else ": " .. tostring(err)))
	if not ok then
		failures += 1
	end
end

local menu
check("Menu.new + show home", function()
	menu = Menu.new(App)
	menu:show()
end)
for _, screen in { "mode", "character", "shop", "ranking", "friends", "home" } do
	check("open " .. screen, function()
		menu:open(screen)
	end)
end
check("profile change redraw", function()
	local p = table.clone(App.profile)
	p.magicSeeds = 999
	App.setProfile(p)
end)
check("error toast", function()
	App.messageReceived:fire({ t = "error", message = "Sala não encontrada." })
end)
check("hide / show again", function()
	menu:hide()
	menu:show()
	menu:hide()
end)

-- Clicks: fire every button's Activated once on each screen (catches broken handlers).
local function clickAll(root)
	local n = 0
	local buttons = {}
	for _, d in root:GetDescendants() do
		if d:IsA("GuiButton") then
			table.insert(buttons, d)
		end
	end
	for _, d in buttons do
		-- A click may rebuild the screen: skip buttons that are gone.
		local alive = pcall(function()
			return d.Parent ~= nil and d:IsDescendantOf(root)
		end)
		if alive and d.Parent then
			local name = d:GetFullName()
			local ok, err = pcall(function()
				d.Activated:Fire()
			end)
			n += 1
			if not ok then
				error(name .. ": " .. tostring(err))
			end
		end
	end
	return n
end
for _, screen in { "home", "mode", "character", "shop", "ranking", "friends" } do
	check("click all buttons on " .. screen, function()
		menu:show()
		menu:open(screen)
		local n = clickAll(gui)
		print("      buttons clicked: " .. n)
		menu:hide()
	end)
end
print("      App.play calls: " .. #played)

check("chest", function()
	local chest = Chest.new(App)
	local reward = { character = "carrot-sniper", won = true, chest = S.rollChest("carrot-sniper", { won = true, knockouts = 2 }, function()
		return 0.5
	end) }
	chest:show(reward, App.profile, function() end)
	clickAll(gui)
	chest:close()
end)
check("tutorial card", function()
	local card = TutorialCard.new(App, function() end)
	for _, step in S.TUTORIAL_STEPS do
		card:show(step)
	end
	card:destroy()
end)

----------------------------------------------------------------------------
-- Languages: every screen, panel, chest and tutorial card in pt, en and es.
----------------------------------------------------------------------------
local function openEverything(lang)
	menu:show()
	menu:open("home")
	for _, screen in { "home", "mode", "character", "shop", "ranking", "friends" } do
		menu:open(screen)
		if lang == "en" then
			for _, text in H.untranslated(gui) do
				error(`{screen}: untranslated text "{text}"`)
			end
		end
		clickAll(gui)
		menu:open(screen)
	end
	menu:open("home")
	MenuSettings.open(menu.ctx)
	if lang == "en" then
		for _, text in H.untranslated(gui) do
			error(`settings: untranslated text "{text}"`)
		end
	end
	App.messageReceived:fire({ t = "error", message = "Sala não encontrada. Confira o código." })
	App.messageReceived:fire({
		t = "error",
		message = "A ranqueada abre depois de 10 partidas online. Faltam 3.",
		key = "A ranqueada abre depois de {total} partidas online. Faltam {left}.",
		vars = { total = 10, left = 3 },
	})
	App.messageReceived:fire({ t = "purchase", seeds = 100 })
	menu:hide()
	local chest = Chest.new(App)
	for _, roll in { 0.5, 0.05, 0.001 } do
		local reward = { character = "carrot-sniper", won = true, chest = S.rollChest("carrot-sniper", { won = true, knockouts = 2 }, function()
			return roll
		end) }
		chest:show(reward, App.profile, function() end)
		if lang == "en" then
			for _, text in H.untranslated(gui) do
				error(`chest: untranslated text "{text}"`)
			end
		end
		clickAll(gui)
		chest:close()
	end
	local card = TutorialCard.new(App, function() end)
	for _, step in S.TUTORIAL_STEPS do
		card:show(step)
		if lang == "en" then
			for _, text in H.untranslated(gui) do
				error(`tutorial {step}: untranslated text "{text}"`)
			end
		end
	end
	card:destroy()
end

for _, lang in Locale.LANGS do
	check("every screen in " .. lang, function()
		Locale.set(lang)
		menu:relocalize()
		openEverything(lang)
	end)
end

check("language picker switches and saves", function()
	Locale.set("pt")
	menu:relocalize()
	menu:show()
	MenuSettings.open(menu.ctx)
	local button
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiButton") and d.Text == "Español" then
			button = d
		end
	end
	assert(button, "no Español button in the settings panel")
	button.Activated:Fire()
	assert(Locale.lang == "es", "language not switched: " .. Locale.lang)
	assert(App.selection.lang == "es", "language not saved in App.selection")
	local found = false
	for _, t in H.textsOf(gui) do
		if string.find(t.text, "Ajustes", 1, true) then
			found = true
		end
	end
	assert(found, "settings panel not redrawn in Spanish")
	menu:hide()
	Locale.set("pt")
end)

check("Locale.detect", function()
	for id, want in { ["pt-br"] = "pt", ["pt-pt"] = "pt", ["es-es"] = "es", ["es-mx"] = "es", ["en-us"] = "en", ["fr-fr"] = "en", [""] = "en" } do
		assert(Locale.detect(id) == want, `{id} -> {Locale.detect(id)}`)
	end
end)

check("placeholders and plurals", function()
	Locale.set("en")
	assert(Locale.t("A ranqueada abre depois de {total} partidas online. Faltam {left}.", { total = 10, left = 3 }) == "Ranked unlocks after 10 online matches. 3 to go.")
	assert(Locale.seasonName("2026-11") == "November 2026 Season", Locale.seasonName("2026-11"))
	assert(Locale.rankName(S.rankOf(650)) == "Gold III", Locale.rankName(S.rankOf(650)))
	assert(Locale.decimal(5.5) == "5.5")
	Locale.set("es")
	assert(Locale.decimal(5.5) == "5,5")
	assert(Locale.seasonName("2026-01") == "Temporada de Enero 2026", Locale.seasonName("2026-01"))
	Locale.set("pt")
	assert(Locale.seasonName("2026-11") == S.seasonName("2026-11"), "pt season name differs from the sim")
end)

-- Every entry has en and es with the same placeholders, and no text is defined twice differently.
check("locale tables complete", function()
	local problems = Locale.problems()
	assert(#problems == 0, table.concat(problems, "\n      "))
end)

-- Texts from the sim and the menu data that the client shows translated.
check("sim and menu data have entries", function()
	local missing = {}
	local function need(text)
		if type(text) == "string" and text ~= "" and not Locale.has(text) then
			table.insert(missing, text)
		end
	end
	for _, def in S.CHARACTERS do
		need(def.displayName)
	end
	for _, mode in S.MODES do
		need(mode.name)
		need(mode.description)
		need(mode.scoreUnit)
		need(mode.overtimeText)
	end
	for _, skin in S.SKINS do
		need(skin.name)
	end
	for _, name in S.SKIN_RARITY_NAME do
		need(name)
	end
	for _, emote in S.EMOTES do
		need(emote.label)
	end
	for _, tier in S.TIERS do
		need(tier.name)
	end
	for _, chest in S.CHESTS do
		need(chest.name)
	end
	for _, text in S.NAME_PROBLEM_TEXT do
		need(text)
	end
	for _, ui in Menu.CHARACTER_UI do
		need(ui.short)
		need(ui.tagline)
		need(ui.superName)
	end
	for _, tbl in { Menu.ROLE_LABEL, Menu.FACTION_LABEL, Menu.MODE_FORMAT, Menu.LEVEL_LABEL, Menu.SCREEN_TITLE } do
		for _, text in tbl do
			need(text)
		end
	end
	for _, card in Menu.MODE_CARD do
		need(card.goal)
	end
	need(Menu.QUICK_CARD.name)
	table.sort(missing)
	assert(#missing == 0, table.concat(missing, " | "))
end)

check("no text without a translation was shown", function()
	local list = {}
	for text in Locale.misses do
		table.insert(list, text)
	end
	table.sort(list)
	assert(#list == 0, #list .. " miss(es):\n      " .. table.concat(list, "\n      "))
end)

print(`failures: {failures}`)
process.exit(if failures > 0 then 1 else 0)
