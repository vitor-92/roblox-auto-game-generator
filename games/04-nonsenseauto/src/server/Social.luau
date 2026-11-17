-- Friends-in-server, Premium and group bonuses.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)

local Social = {}

-- friendships[a][b] = true when a and b are friends (both in this server).
local friendships: { [Player]: { [Player]: boolean } } = {}
local inGroup: { [Player]: boolean } = {}
local changedCallbacks: { (Player) -> () } = {}

local function changed(player: Player)
	for _, callback in changedCallbacks do
		task.spawn(callback, player)
	end
end

function Social.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

function Social.friendCount(player: Player): number
	local count = 0
	for other in friendships[player] or {} do
		if other.Parent then
			count += 1
		end
	end
	return count
end

function Social.friendBonus(player: Player): number
	return math.min(Social.friendCount(player) * EconomyConfig.FRIEND_BONUS, EconomyConfig.FRIEND_BONUS_MAX)
end

function Social.isPremium(player: Player): boolean
	return player.MembershipType == Enum.MembershipType.Premium
end

function Social.inGroup(player: Player): boolean
	return inGroup[player] == true
end

local function onPlayerAdded(player: Player)
	friendships[player] = friendships[player] or {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local ok, isFriend = pcall(player.IsFriendsWith, player, other.UserId)
			if ok and isFriend then
				friendships[player][other] = true
				friendships[other] = friendships[other] or {}
				friendships[other][player] = true
				changed(other)
			end
		end
	end
	if EconomyConfig.GROUP_ID > 0 then
		local ok, member = pcall(player.IsInGroup, player, EconomyConfig.GROUP_ID)
		inGroup[player] = ok and member
	end
	changed(player)
end

function Social.init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		for other in friendships[player] or {} do
			if friendships[other] then
				friendships[other][player] = nil
				changed(other)
			end
		end
		friendships[player] = nil
		inGroup[player] = nil
	end)
	Players.PlayerMembershipChanged:Connect(changed)
end

return Social
