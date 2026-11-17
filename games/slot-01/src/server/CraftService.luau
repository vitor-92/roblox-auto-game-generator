--!strict
-- Workbench: turns materials (and, for special recipes, a mutated fruit)
-- into blocks or furniture. Crafting is instant in M2; timed crafting with
-- a queue comes with the shop products in M3.
--
-- Remotes:
--   Craft(recipeId)  RemoteFunction -> { ok, error? }

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Net = require(ServerStorage.Common.Net)
local PlayerData = require(ServerStorage.Common.PlayerData)
local Telemetry = require(ServerStorage.Common.Telemetry)
local Config = require(ReplicatedStorage.Shared.Config)
local CraftRules = require(ReplicatedStorage.Shared.CraftRules)
local GardenService = require(script.Parent.GardenService)

local CraftService = {}

local function craft(player: Player, recipeId: string): { [string]: any }
	local data = PlayerData.get(player)
	local recipe = CraftRules.find(Config, recipeId)
	if not data or not recipe then
		return { ok = false, error = "Still loading" }
	end
	local ok, materials, fruits, err = CraftRules.craft(Config, recipe, data.materials, data.fruits)
	if not ok then
		return { ok = false, error = err }
	end
	data.materials = materials
	data.fruits = fruits
	local output = recipe.output
	local name
	if output.block then
		data.blocks[output.block] = (data.blocks[output.block] or 0) + output.amount
		name = Config.blocks[output.block].name
	else
		data.items[output.item] = (data.items[output.item] or 0) + output.amount
		name = Config.items[output.item].name
	end
	Telemetry.event(player, "craft_" .. recipeId)
	Net.fire(player, "Notify", `Crafted {output.amount} {name}!`, "success")
	GardenService.sendStats(player)
	return { ok = true }
end

function CraftService.start()
	local ids = {}
	for _, recipe in Config.recipes do
		table.insert(ids, recipe.id)
	end
	Net.handle("Craft", { Net.t.oneOf(ids) }, craft, { rate = 5, burst = 8 })
end

return CraftService
