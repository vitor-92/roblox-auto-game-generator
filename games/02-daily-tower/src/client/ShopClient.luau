--!strict
-- Shop window: today's cosmetics, bought with coins, and equip toggles.
-- All decisions are made by ShopService on the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local UIKit = require(ReplicatedStorage.CommonClient.UIKit)

local ShopClient = {}

type State = {
	day: number,
	rotation: { string },
	owned: { [string]: boolean },
	equipped: { [string]: string },
	coins: number,
}

local function remote(name: string): RemoteFunction
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	return remotes:WaitForChild(name) :: RemoteFunction
end

function ShopClient.start(gui: ScreenGui)
	local window = UIKit.window(gui, { title = "Today's Shop" })
	local state: State? = nil
	local busy = false

	local function render()
		for _, child in window.content:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local current = state
		if not current then
			return
		end
		-- Show today's rotation plus anything already owned, so owned items
		-- can be equipped on any day.
		local ids = table.clone(current.rotation)
		for id in current.owned do
			if not table.find(ids, id) then
				table.insert(ids, id)
			end
		end
		for order, id in ids do
			local entry = Cosmetics.get(id)
			if not entry then
				continue
			end
			local owned = current.owned[id] == true
			local equipped = current.equipped[entry.kind] == id
			local action = if equipped
				then "Unequip"
				elseif owned then "Equip"
				else UIKit.Layout.formatNumber(entry.price) .. " coins"
			UIKit.card(window.content, {
				title = entry.name,
				subtitle = if entry.kind == "trail" then "Trail" else "Aura",
				action = action,
				actionColor = if owned then UIKit.theme.primary else UIKit.theme.warning,
				order = order,
				onPress = function()
					if busy then
						return
					end
					busy = true
					local name = if owned then "ShopEquip" else "ShopBuy"
					local ok, result = pcall(function()
						return remote(name):InvokeServer(id)
					end)
					busy = false
					if not ok or typeof(result) ~= "table" then
						UIKit.notify("Shop unavailable, try again", "error")
						return
					end
					if result.ok then
						if not owned then
							UIKit.notify(`Bought {entry.name}!`, "success")
						end
					elseif typeof(result.error) == "string" then
						UIKit.notify(result.error, "warning")
					end
					if typeof(result.state) == "table" then
						state = result.state
						render()
					end
				end,
			})
		end
	end

	local function refresh()
		local ok, result = pcall(function()
			return remote("ShopState"):InvokeServer()
		end)
		if ok and typeof(result) == "table" then
			state = result
			render()
		end
	end

	UIKit.button(gui, {
		text = "Shop",
		color = UIKit.theme.warning,
		position = UDim2.new(0, 16, 0.5, 0),
		onClick = function()
			window.toggle()
			if window.isOpen() then
				task.spawn(refresh)
			end
		end,
	})
end

return ShopClient
