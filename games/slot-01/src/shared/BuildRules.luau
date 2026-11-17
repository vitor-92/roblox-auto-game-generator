--!strict
-- House building on a grid of cells over the plot's build area. Pure.
--
-- Cell (x, y, z): x and z from 0 to side-1 across the build area, y from
-- 0 (ground) up to levels-1. Positions are in the plot's local space,
-- relative to the plot Base center (whose top face is at +0.5).

-- A block (b = blockId, s = shape) or a furniture item (i = itemId).
export type Placed = { b: string?, s: string?, i: string?, r: number }

local BuildRules = {}

local GROUND = 0.5 -- plot Base top, relative to its center

function BuildRules.side(config: any): number
	return math.floor(config.map.buildArea.size / config.build.cell)
end

function BuildRules.key(x: number, y: number, z: number): string
	return `{x},{y},{z}`
end

function BuildRules.parse(key: string): (number?, number?, number?)
	local x, y, z = string.match(key, "^(%-?%d+),(%-?%d+),(%-?%d+)$")
	if not x then
		return nil, nil, nil
	end
	return tonumber(x), tonumber(y), tonumber(z)
end

local function isInteger(value: number): boolean
	return value == math.floor(value)
end

function BuildRules.inBounds(config: any, x: number, y: number, z: number): boolean
	local side = BuildRules.side(config)
	return isInteger(x)
		and isInteger(y)
		and isInteger(z)
		and x >= 0
		and x < side
		and z >= 0
		and z < side
		and y >= 0
		and y < config.build.levels
end

-- Local center of a shape placed in a cell. Shorter shapes (slab, plate)
-- rest on the bottom of the cell.
function BuildRules.localCenter(
	config: any,
	x: number,
	y: number,
	z: number,
	shape: string
): (number, number, number)
	local cell = config.build.cell
	local area = config.map.buildArea
	local left = area.centerX - area.size / 2
	local height = config.shapes[shape].size[2]
	return left + (x + 0.5) * cell,
		GROUND + y * cell + height / 2,
		-area.size / 2 + (z + 0.5) * cell
end

-- Cell containing a local point, or nil outside the build area.
function BuildRules.cellAt(
	config: any,
	lx: number,
	ly: number,
	lz: number
): (number?, number?, number?)
	local cell = config.build.cell
	local area = config.map.buildArea
	local left = area.centerX - area.size / 2
	local x = math.floor((lx - left) / cell)
	local y = math.floor((ly - GROUND) / cell)
	local z = math.floor((lz + area.size / 2) / cell)
	if not BuildRules.inBounds(config, x, y, z) then
		return nil, nil, nil
	end
	return x, y, z
end

function BuildRules.count(build: { [string]: Placed }): number
	local total = 0
	for _ in build do
		total += 1
	end
	return total
end

-- Why a block cannot be placed, or nil when it can.
function BuildRules.placeError(
	config: any,
	build: { [string]: Placed },
	blocks: { [string]: number },
	x: number,
	y: number,
	z: number,
	blockId: string,
	shape: string,
	rotation: number
): string?
	if not config.blocks[blockId] or not config.shapes[shape] then
		return "Unknown block"
	end
	if not isInteger(rotation) or rotation < 0 or rotation > 3 then
		return "Bad rotation"
	end
	if not BuildRules.inBounds(config, x, y, z) then
		return "Build inside your house area"
	end
	if build[BuildRules.key(x, y, z)] then
		return "Something is already there"
	end
	if (blocks[blockId] or 0) < 1 then
		return `No {config.blocks[blockId].name} blocks left`
	end
	if BuildRules.count(build) >= config.build.maxBlocks then
		return "Block limit reached"
	end
	return nil
end

-- Why a furniture item cannot be placed, or nil when it can. Items share
-- the grid and the limit with blocks.
function BuildRules.itemError(
	config: any,
	build: { [string]: Placed },
	items: { [string]: number },
	x: number,
	y: number,
	z: number,
	itemId: string,
	rotation: number
): string?
	if not config.items[itemId] then
		return "Unknown item"
	end
	if not isInteger(rotation) or rotation < 0 or rotation > 3 then
		return "Bad rotation"
	end
	if not BuildRules.inBounds(config, x, y, z) then
		return "Build inside your house area"
	end
	if build[BuildRules.key(x, y, z)] then
		return "Something is already there"
	end
	if (items[itemId] or 0) < 1 then
		return `No {config.items[itemId].name} left`
	end
	if BuildRules.count(build) >= config.build.maxBlocks then
		return "Block limit reached"
	end
	return nil
end

-- Local position of the floor center of a cell (items stand on it).
function BuildRules.cellFloor(
	config: any,
	x: number,
	y: number,
	z: number
): (number, number, number)
	local cell = config.build.cell
	local area = config.map.buildArea
	local left = area.centerX - area.size / 2
	return left + (x + 0.5) * cell, GROUND + y * cell, -area.size / 2 + (z + 0.5) * cell
end

return BuildRules
