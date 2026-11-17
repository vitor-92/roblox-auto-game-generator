-- Language helpers for the local player.

local LocalizationService = game:GetService("LocalizationService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Characters = require(Shared.Config.Characters)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)

local Lang = {}

local ok, localeId = pcall(function()
	return LocalizationService.RobloxLocaleId
end)
Lang.code = Locale.detect(if ok and localeId then localeId else "en-us")

function Lang.t(key: string, args: { [string]: any }?): string
	return Locale.t(Lang.code, key, args)
end

function Lang.characterName(id: string): string
	local character = Characters.byId[id]
	if not character then
		return id
	end
	return (character.name :: any)[Lang.code] or character.name.en
end

-- Full display name with size and mutation, e.g. "Pombo Contador Dourado Gigante".
function Lang.fullName(id: string, mutation: string?, size: string?): string
	local parts = { Lang.characterName(id) }
	if mutation and mutation ~= "None" then
		table.insert(parts, Lang.t("Mutation_" .. mutation))
	end
	if size and size ~= "Normal" then
		table.insert(parts, Lang.t("Size_" .. size))
	end
	return table.concat(parts, " ")
end

function Lang.rewardText(summary: { [string]: any }): string
	local parts = {}
	if summary.coins then
		table.insert(parts, "💰" .. Format.short(summary.coins))
	end
	if summary.boostMinutes then
		table.insert(parts, Lang.t("Reward_Boost", { minutes = summary.boostMinutes }))
	end
	if summary.character then
		table.insert(parts, Lang.fullName(summary.character.id, summary.character.mutation))
	end
	return table.concat(parts, " + ")
end

-- Reward definition (config shape) to text, given the current income.
function Lang.rewardDefText(reward: { [string]: any }, incomePerSecond: number): string
	local summary = {}
	if reward.coinsSeconds then
		summary.coins = math.max(reward.minCoins or 0, math.floor(incomePerSecond * reward.coinsSeconds))
	elseif reward.coins then
		summary.coins = reward.coins
	end
	summary.boostMinutes = reward.boostMinutes
	summary.character = reward.character
	return Lang.rewardText(summary)
end

function Lang.duration(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local m = seconds // 60
	local s = seconds % 60
	if m >= 60 then
		return string.format("%dh%02d", m // 60, m % 60)
	end
	return string.format("%d:%02d", m, s)
end

return Lang
