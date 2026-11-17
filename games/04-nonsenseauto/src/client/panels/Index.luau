-- Index: every character, with 3D previews. Undiscovered ones show as dark silhouettes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterBuilder = require(Shared.CharacterBuilder)
local Characters = require(Shared.Config.Characters)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)

local Lang = require(script.Parent.Parent.Lang)
local Panels = require(script.Parent.Parent.Panels)
local Ui = require(script.Parent.Parent.Ui)

local function preview(parent: Instance, id: string, silhouette: boolean)
	local viewport = Ui.create("ViewportFrame", {
		Size = UDim2.new(1, 0, 1, -34),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-1, -1, -1),
		Parent = parent,
	})
	local model = CharacterBuilder.build(id, "None", "Normal")
	for _, d in model:GetDescendants() do
		if silhouette and d:IsA("BasePart") then
			d.Color = Color3.fromRGB(10, 10, 15)
			d.Material = Enum.Material.SmoothPlastic
		elseif d:IsA("BillboardGui") or d:IsA("Sparkles") then
			d:Destroy()
		end
	end
	model:PivotTo(CFrame.new() * CFrame.Angles(0, math.rad(-25), 0))
	model.Parent = viewport
	local _, size = model:GetBoundingBox()
	local height = math.max(size.X, size.Y, size.Z)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(Vector3.new(0, height * 0.55, -height * 1.9), Vector3.new(0, height * 0.45, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return viewport
end

Panels.register("Index", {
	titleKey = "Index_Title",
	color = Ui.colors.blue,
	build = function(content)
		Ui.create(
			"UIListLayout",
			{ Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = content }
		)
		local progress = Ui.label({
			Size = UDim2.new(1, -8, 0, 30),
			LayoutOrder = 0,
			Parent = content,
		})
		Ui.label({
			Text = Lang.t("Index_Bonus"),
			Size = UDim2.new(1, -8, 0, 22),
			TextColor3 = Ui.colors.muted,
			Font = Ui.FONT_BODY,
			LayoutOrder = 1,
			Parent = content,
		})

		local grid = Ui.create("Frame", {
			Size = UDim2.new(1, -8, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			Parent = content,
		}, {
			Ui.create("UIGridLayout", {
				CellSize = UDim2.fromOffset(112, 150),
				CellPadding = UDim2.fromOffset(8, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
			}),
		})

		local cards: { [string]: { frame: Frame, discovered: boolean?, name: TextLabel, dots: Frame } } = {}
		for i, character in Characters.list do
			local rarity = Rarities.byKey[character.rarity]
			local frame = Ui.create("Frame", {
				BackgroundColor3 = Ui.colors.card,
				LayoutOrder = i,
				Parent = grid,
			}, { Ui.corner(10), Ui.stroke(2, rarity.color) })
			local name = Ui.label({
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 4, 1, -14),
				Size = UDim2.new(1, -8, 0, 18),
				TextColor3 = rarity.color,
				Parent = frame,
			})
			local dots = Ui.create("Frame", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -3),
				Size = UDim2.new(1, -10, 0, 9),
				BackgroundTransparency = 1,
				Parent = frame,
			}, { Ui.list(4, true, Enum.HorizontalAlignment.Center) })
			for order = 2, #Mutations.list do
				local mutation = Mutations.list[order]
				Ui.create("Frame", {
					Name = mutation.key,
					Size = UDim2.fromOffset(9, 9),
					BackgroundColor3 = mutation.color or Color3.new(1, 1, 1),
					BackgroundTransparency = 0.85,
					LayoutOrder = order,
					Parent = dots,
				}, { Ui.corner(5) })
			end
			cards[character.id] = { frame = frame, name = name, dots = dots }
		end

		return function(state)
			local found = 0
			for _, character in Characters.list do
				local card = cards[character.id]
				local discovered = state.index[character.id] == true
				if discovered then
					found += 1
				end
				if card.discovered ~= discovered then
					card.discovered = discovered
					local old = card.frame:FindFirstChildOfClass("ViewportFrame")
					if old then
						old:Destroy()
					end
					preview(card.frame, character.id, not discovered)
					card.name.Text = if discovered then Lang.characterName(character.id) else "???"
				end
				for _, dot in card.dots:GetChildren() do
					if dot:IsA("Frame") then
						dot.BackgroundTransparency = if state.index[character.id .. "|" .. dot.Name] then 0 else 0.85
					end
				end
			end
			progress.Text = Lang.t("Index_Progress", { found = found, total = #Characters.list })
		end
	end,
})

return nil
