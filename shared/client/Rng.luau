--!strict
-- Deterministic random numbers that give the same sequence in Roblox (server
-- and client) and in Lune tests. Use it whenever two machines must agree on
-- "random" content, like a tower generated from the day.
-- Park-Miller generator: every product stays below 2^53, so doubles are exact.

local MODULUS = 2147483647
local MULTIPLIER = 48271

export type Rng = {
	state: number,
	nextFloat: (self: Rng) -> number,
	nextInt: (self: Rng, min: number, max: number) -> number,
	pick: <T>(self: Rng, list: { T }) -> T,
	weighted: <T>(self: Rng, list: { T }, weightOf: (T) -> number) -> T,
	fork: (self: Rng) -> Rng,
}

local Rng = {}

function Rng.hash(text: string): number
	-- FNV-1a 32 bits; the multiply is split to stay exact in doubles.
	local hash = 2166136261
	for index = 1, #text do
		hash = bit32.bxor(hash, string.byte(text, index))
		hash = (bit32.lshift(hash, 24) + hash * 403) % 4294967296
	end
	return hash
end

local methods = {}

function methods.nextFloat(self: Rng): number
	self.state = (self.state * MULTIPLIER) % MODULUS
	return (self.state - 1) / (MODULUS - 1)
end

-- Integer in [min, max], both included.
function methods.nextInt(self: Rng, min: number, max: number): number
	assert(max >= min, "nextInt: max < min")
	return min + math.floor(self:nextFloat() * (max - min + 1))
end

function methods.pick<T>(self: Rng, list: { T }): T
	assert(#list > 0, "pick from empty list")
	return list[self:nextInt(1, #list)]
end

function methods.weighted<T>(self: Rng, list: { T }, weightOf: (T) -> number): T
	local total = 0
	for _, item in list do
		total += weightOf(item)
	end
	assert(total > 0, "weighted pick with no weight")
	local point = self:nextFloat() * total
	for _, item in list do
		point -= weightOf(item)
		if point < 0 then
			return item
		end
	end
	return list[#list]
end

-- An independent generator seeded from this one, so adding draws to one
-- part of the content does not shift every other part.
function methods.fork(self: Rng): Rng
	return Rng.new(self:nextInt(1, MODULUS - 1))
end

function Rng.new(seed: number): Rng
	local state = math.floor(math.abs(seed)) % (MODULUS - 1) + 1
	local rng = { state = state }
	return setmetatable(rng, { __index = methods }) :: any
end

function Rng.fromString(text: string): Rng
	return Rng.new(Rng.hash(text))
end

return Rng
