--!strict
-- Daily time ranking for Daily Tower: a global board that resets at 00:00
-- UTC, fed only by clean runs, and shown on a sign in the lobby.
--
--   RankService.start()
--   RankService.submit(player, ms) -- call only for runs not flagged suspicious

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Leaderboard = require(ServerStorage.Common.Leaderboard)
local RaceRules = require(game:GetService("ReplicatedStorage").Shared.RaceRules)

local RankService = {}

local SHOWN = 10
local BOARD_SIZE = Vector3.new(24, 15, 1)
local BOARD_CFRAME = CFrame.new(0, 8.5, -22)

local board: Leaderboard.Board? = nil
local rows: { TextLabel } = {}
local footer: TextLabel? = nil

local function label(
	parent: Instance,
	text: string,
	size: number,
	color: Color3,
	order: number
): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Size = UDim2.new(1, 0, 0, size + 10)
	item.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	item.TextSize = size
	item.TextColor3 = color
	item.Text = text
	item.LayoutOrder = order
	item.Parent = parent
	return item
end

local function buildSign()
	local part = Instance.new("Part")
	part.Name = "RankBoard"
	part.Anchored = true
	part.Size = BOARD_SIZE
	part.CFrame = BOARD_CFRAME
	part.Color = Color3.fromRGB(24, 26, 38)
	part.Material = Enum.Material.SmoothPlastic

	-- Back faces +Z, toward the spawn.
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = part

	local list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.Size = UDim2.fromScale(1, 1)
	list.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = list
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 16)
	padding.Parent = list

	label(list, "TODAY'S FASTEST CLIMBS", 44, Color3.fromRGB(255, 215, 80), 0)
	for index = 1, SHOWN do
		rows[index] = label(list, "", 32, Color3.fromRGB(240, 240, 250), index)
	end
	footer = label(list, "", 26, Color3.fromRGB(170, 176, 196), SHOWN + 1)

	local lobby = Workspace:WaitForChild("Lobby")
	part.Parent = lobby
end

local function render(entries: { Leaderboard.Entry })
	for index = 1, SHOWN do
		local entry = entries[index]
		rows[index].Text = if entry
			then string.format(
				"%d. %s  %s",
				entry.rank,
				entry.name,
				RaceRules.formatTime(entry.value)
			)
			else if index == 1 then "Be the first to reach the top!" else ""
	end
end

local function updateFooter()
	local seconds = board and board:secondsLeft()
	if footer and seconds then
		footer.Text =
			string.format("New tower in %dh %02dm", seconds // 3600, (seconds % 3600) // 60)
	end
end

function RankService.start()
	-- The lobby sign shows the board, so clients need no copy of it.
	board = Leaderboard.new({
		name = "dailytower_time_v1",
		period = "day",
		ascending = true,
		replicate = false,
	})
	buildSign()
	local active = board :: Leaderboard.Board
	active:onRefresh(render)
	render(active:top())
	task.spawn(function()
		while true do
			updateFooter()
			task.wait(30)
		end
	end)
end

-- `day` is the tower's UTC day, so a finish just after midnight on
-- yesterday's tower is ranked on yesterday's board.
function RankService.submit(player: Player, ms: number, day: number)
	if board then
		board:submit(player, ms, day * 86400)
	end
end

return RankService
