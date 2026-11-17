--!strict
-- World coordinates shared by server (building) and client (effects, arrows).
-- Ground top is y = 0. The belt runs along X through the origin.

local Layout = {}

Layout.BELT_START = Vector3.new(-150, 1, 0)
Layout.BELT_END = Vector3.new(150, 1, 0)
Layout.BELT_WIDTH = 14

Layout.PLOT_SIZE = 60
Layout.PLOT_COUNT = 8

-- Plot centers; every plot faces the belt.
local PLOT_X = { -105, -35, 35, 105 }
local PLOT_Z = 50

function Layout.plotCFrame(index: number): CFrame
	local column = ((index - 1) % 4) + 1
	local side = if index <= 4 then 1 else -1
	local center = Vector3.new(PLOT_X[column], 0, side * PLOT_Z)
	return CFrame.lookAt(center, Vector3.new(center.X, 0, 0))
end

-- Pedestal grid: 7 columns x 5 rows, slot 1 is front-left (closest to the belt).
Layout.GRID_COLUMNS = 7
Layout.GRID_ROWS = 5
Layout.GRID_SPACING = 7

function Layout.pedestalOffset(slot: number): CFrame
	local column = (slot - 1) % Layout.GRID_COLUMNS
	local row = (slot - 1) // Layout.GRID_COLUMNS
	local x = (column - (Layout.GRID_COLUMNS - 1) / 2) * Layout.GRID_SPACING
	local z = -12 + row * Layout.GRID_SPACING -- negative z = towards the belt
	return CFrame.new(x, 0, z)
end

Layout.VAULT_OFFSET = CFrame.new(0, 0, -24)
Layout.SPAWN_OFFSET = CFrame.new(0, 3, 26)
Layout.SIGN_OFFSET = CFrame.new(-18, 0, -27)

Layout.PLAZA_CENTER = Vector3.new(205, 0, 0)
Layout.PLAZA_SIZE = Vector2.new(70, 110)

return Layout
