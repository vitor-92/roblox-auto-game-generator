--!strict
-- Workbench window: every recipe as a card. Recipes whose ingredients the
-- player never owned show as "???", so the book is something to complete.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CraftRules = require(ReplicatedStorage.Shared.CraftRules)
local UIKit = require(ReplicatedStorage.CommonClient.UIKit)
local ClientState = require(script.Parent.ClientState)

local CraftClient = {}

local window: UIKit.Window

local function outputName(recipe: any): string
	local output = recipe.output
	local name = if output.block
		then Config.blocks[output.block].name
		else Config.items[output.item].name
	return if output.amount > 1 then `{output.amount} {name}` else name
end

local function ingredients(recipe: any): string
	local ids = {}
	for id in recipe.inputs do
		table.insert(ids, id)
	end
	table.sort(ids)
	local lines = {}
	for _, id in ids do
		table.insert(lines, `{recipe.inputs[id]} {Config.materials[id].name}`)
	end
	if recipe.mutatedFruit then
		table.insert(lines, `1 {Config.mutations[recipe.mutatedFruit].name} fruit`)
	end
	return table.concat(lines, "\n")
end

local function render()
	for _, child in window.content:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local stats = ClientState.stats
	if not stats then
		return
	end
	local fruits = {} -- the client only knows fruit counts, not mutations
	local discovered = stats.discovered or {}
	local found, total = 0, #Config.recipes
	for order, recipe in Config.recipes do
		local known = CraftRules.known(recipe, discovered)
		if known then
			found += 1
		end
		local missing = CraftRules.missing(Config, recipe, stats.materials or {}, fruits)
		-- The mutated fruit is checked by the server; only materials here.
		local materialsMissing = 0
		for _ in missing do
			materialsMissing += 1
		end
		if recipe.mutatedFruit then
			materialsMissing -= 1
		end
		local ready = known and materialsMissing == 0
		UIKit.card(window.content, {
			title = if known then outputName(recipe) else "???",
			subtitle = if known
				then ingredients(recipe)
				else "Find new materials\nto reveal this recipe",
			action = if known then "Craft" else "Locked",
			actionColor = if ready then UIKit.theme.success else UIKit.theme.surface,
			order = order,
			onPress = function()
				if not known then
					return
				end
				local result = ClientState.invoke("Craft", recipe.id)
				if result and not result.ok and result.error then
					UIKit.notify(result.error, "warning", 2)
				end
			end,
		})
	end
	local title = window.frame:FindFirstChildOfClass("TextLabel")
	if title then
		title.Text = `Workbench  -  {found}/{total} recipes found`
	end
end

function CraftClient.open()
	render()
	window.open()
end

function CraftClient.start()
	local gui = UIKit.screen("Workbench", 10)
	window = UIKit.window(gui, { title = "Workbench", size = UDim2.fromOffset(780, 520) })
	ClientState.changed:Connect(function()
		if window.isOpen() then
			render()
		end
	end)
end

return CraftClient
