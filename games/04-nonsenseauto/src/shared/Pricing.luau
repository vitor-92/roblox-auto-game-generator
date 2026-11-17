--!strict
-- Shared math so the client shows exactly what the server charges.

local Characters = require(script.Parent.Config.Characters)
local Conveyor = require(script.Parent.Config.Conveyor)
local Economy = require(script.Parent.Config.Economy)
local Mutations = require(script.Parent.Config.Mutations)

export type OwnedCharacter = {
	uid: number,
	id: string,
	mutation: string,
	size: string,
	slot: number,
}

local Pricing = {}

local function mutationMult(key: string): number
	local mutation = Mutations.byKey[key]
	return if mutation then mutation.incomeMult else 1
end

local function sizeMult(key: string): number
	local size = Mutations.sizeByKey[key]
	return if size then size.incomeMult else 1
end

function Pricing.characterIncome(id: string, mutation: string, size: string): number
	local character = Characters.byId[id]
	if not character then
		return 0
	end
	return character.income * mutationMult(mutation) * sizeMult(size)
end

function Pricing.conveyorPrice(id: string, mutation: string): number
	local character = Characters.byId[id]
	if not character then
		return math.huge
	end
	local factor = 1 + (mutationMult(mutation) - 1) * Conveyor.MUTATION_PRICE_FACTOR
	return math.floor(character.price * factor)
end

function Pricing.sellValue(id: string, mutation: string, size: string): number
	return math.floor(Pricing.conveyorPrice(id, mutation) * sizeMult(size) * Economy.SELL_RATIO)
end

-- Base income per second of a list of owned characters, before multipliers.
function Pricing.baseIncome(characters: { OwnedCharacter }): number
	local total = 0
	for _, owned in characters do
		total += Pricing.characterIncome(owned.id, owned.mutation, owned.size)
	end
	return total
end

function Pricing.maxPedestals(rebirths: number, bought: number, hasPass: boolean): number
	return Economy.BASE_PEDESTALS
		+ math.min(bought, Economy.MAX_BOUGHT_PEDESTALS)
		+ (if hasPass then Economy.PASS_PEDESTALS else 0)
		+ math.min(rebirths, Economy.MAX_REBIRTH_PEDESTALS)
end

return Pricing
