--!nocheck
-- Client session: the player's profile, menu selections and how to start/leave a match.
-- Screens (UI/Menu, UI/Hud...) talk to the game only through this module.
--
--   App.profile / App.meta           latest profile from the server (sim Profile) and meta { tutorialDone, settings }
--   App.profileChanged:connect(fn)   fn(profile) whenever it changes (match reward, purchase, level up...)
--   App.api(name, args) -> result    menu requests (see src/server/Api.luau): "profile", "upgrade" {character},
--                                    "skin" {character, skin|false}, "shop", "buy" {offer}, "buyPack" {pack},
--                                    "ranking", "tutorialDone", "settings" {...}, "pause" {paused}
--   App.selection                    { character, mode, botLevel, superKey, sfx, music, lang } (saved with App.saveSelection())
--                                    lang: "pt" | "en" | "es", or "" to follow the player's Roblox language
--   App.applyLanguage()              sets Locale from App.selection.lang (or the Roblox language)
--   App.play(opts)                   opts: { training?, ranked?, create?, room = code?, equalLevels?, tutorial? }
--                                    uses App.selection.character / mode / botLevel unless opts overrides them
--   App.toMenu()                     leaves the match and shows the menu
--   App.screenGui                    the root ScreenGui every screen parents to
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(script.Parent.Signal)
local Locale = require(script.Parent.Locale)

local App = {}

App.profile = nil
App.meta = { tutorialDone = false, settings = {} }
App.profileChanged = Signal.new()
App.messageReceived = Signal.new() -- server messages other than snapshots (progress, ranked, purchase, error)
App.selection = {
	character = "carrot-sniper",
	mode = "food-fight", -- default mode on the home screen (quick match stays one tap away)
	botLevel = "medium",
	superKey = "Q",
	sfx = true,
	music = true,
	equalLevels = false,
	lang = "",
}

local player = Players.LocalPlayer
App.player = player

local gui = Instance.new("ScreenGui")
gui.Name = "HortiGang"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
-- Texts are already in the player's language (Locale): keep Roblox's automatic translation off them.
pcall(function()
	gui.AutoLocalize = false
end)
gui.Parent = player:WaitForChild("PlayerGui")
App.screenGui = gui

local Api = Net.remote("Api")

function App.api(name, args)
	local ok, result = pcall(function()
		return Api:InvokeServer(name, args)
	end)
	if not ok then
		warn("[App] api " .. tostring(name) .. " failed: " .. tostring(result))
		return { error = "offline" }
	end
	if type(result) == "table" and result.profile then
		App.setProfile(result.profile)
	end
	return result or {}
end

function App.setProfile(profile)
	App.profile = profile
	App.profileChanged:fire(profile)
end

function App.loadProfile()
	local result = App.api("profile")
	if result.meta then
		App.meta = result.meta
		for k, v in result.meta.settings or {} do
			if App.selection[k] ~= nil and type(v) == type(App.selection[k]) then
				App.selection[k] = v
			end
		end
	end
	App.applyLanguage()
	return App.profile
end

-- The player's Roblox language as one of ours ("pt", "en", "es").
function App.robloxLanguage()
	local ok, id = pcall(function()
		local translator = game:GetService("LocalizationService"):GetTranslatorForPlayerAsync(player)
		return translator.LocaleId
	end)
	if not ok or type(id) ~= "string" or id == "" then
		id = player and player.LocaleId or ""
	end
	return Locale.detect(id)
end

function App.applyLanguage()
	local lang = App.selection.lang
	Locale.set(if Locale.isLang(lang) then lang else App.robloxLanguage())
end

function App.saveSelection()
	task.spawn(App.api, "settings", App.selection)
end

-- Until the saved settings arrive: the Roblox language (from the player property, no waiting).
Locale.set(Locale.detect(player and player.LocaleId))

-- Set by init.client.luau (Match driver and Menu).
App.play = function(_opts) end
App.toMenu = function() end

return App
