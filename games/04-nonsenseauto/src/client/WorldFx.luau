-- Client-only world visuals: character labels, idle animation, rainbow mutation, localized
-- prompts (and hiding other players' prompts), signs, leaderboards, belt stripes, event looks.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Characters = require(Shared.Config.Characters)
local Format = require(Shared.Format)
local Layout = require(Shared.Layout)
local Rarities = require(Shared.Config.Rarities)

local Juice = require(script.Parent.Juice)
local Lang = require(script.Parent.Lang)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local WorldFx = {}

local player = Players.LocalPlayer

-- Character labels + animation ------------------------------------------------------

type Tracked = {
	model: Model,
	base: CFrame?,
	phase: number,
	priceLabel: TextLabel?,
	price: number?,
	body: BasePart?,
	rainbow: boolean,
	label: BillboardGui,
}
local tracked: { [Model]: Tracked } = {}

local function labelFor(model: Model): Tracked?
	local id = model:GetAttribute("CharacterId")
	local character = id and Characters.byId[id]
	if not character then
		return nil
	end
	local rarity = Rarities.byKey[character.rarity]
	local onBelt = model:GetAttribute("OnBelt") == true
	local mutation = model:GetAttribute("Mutation") or "None"
	local size = model:GetAttribute("Size") or "Normal"

	local _, extents = model:GetBoundingBox()
	local gui = Ui.create("BillboardGui", {
		Name = "Label",
		-- Sized in studs (scale) so labels shrink with distance and neighbours do not overlap.
		-- Belt labels are 2x bigger: they are read from the side of the belt, further away.
		Size = if onBelt then UDim2.fromScale(13, 6.4) else UDim2.fromScale(6.5, 2.4),
		StudsOffsetWorldSpace = Vector3.new(0, extents.Y + 1.4, 0),
		AlwaysOnTop = false,
		LightInfluence = 0,
		MaxDistance = if onBelt then 110 else 70,
		Adornee = model.PrimaryPart,
		Parent = model,
	}, { Ui.list(0, false, Enum.HorizontalAlignment.Center) })
	local rows = if onBelt then { 0.32, 0.18, 0.22, 0.28 } else { 0.42, 0.24, 0.34 }
	Ui.label({
		Text = Lang.fullName(id, mutation, size),
		Size = UDim2.fromScale(1, rows[1]),
		TextColor3 = rarity.color,
		LayoutOrder = 1,
		Parent = gui,
	})
	Ui.label({
		Text = Lang.t("Rarity_" .. character.rarity),
		Size = UDim2.fromScale(1, rows[2]),
		TextColor3 = rarity.color:Lerp(Color3.new(1, 1, 1), 0.4),
		LayoutOrder = 2,
		Parent = gui,
	})
	Ui.label({
		Text = "+" .. Format.short(model:GetAttribute("Income") or 0) .. "/s",
		Size = UDim2.fromScale(1, rows[3]),
		TextColor3 = Ui.colors.income,
		LayoutOrder = 3,
		Parent = gui,
	})
	local priceLabel
	if onBelt then
		priceLabel = Ui.label({
			Text = "💰" .. Format.short(model:GetAttribute("Price") or 0),
			Size = UDim2.fromScale(1, rows[4]),
			LayoutOrder = 4,
			Parent = gui,
		})
	end
	local body = model:FindFirstChild("Body")
	return {
		model = model,
		base = if onBelt then nil else model:GetPivot(),
		phase = math.random() * math.pi * 2,
		priceLabel = priceLabel,
		price = model:GetAttribute("Price"),
		body = if body and body:IsA("BasePart") then body else nil,
		rainbow = mutation == "Rainbow",
		label = gui,
	}
end

local function refreshPrices()
	local coins = Store.state and Store.state.coins or 0
	for _, t in tracked do
		if t.priceLabel and t.price then
			t.priceLabel.TextColor3 = if coins >= t.price then Ui.colors.green else Ui.colors.red
		end
	end
end

local function onBrainrotAdded(model: Instance)
	if not model:IsA("Model") then
		return
	end
	-- Wait for replication of the parts (give up if the model is removed first, e.g. a
	-- belt character bought or despawned, so the thread does not hang forever).
	local started = os.clock()
	while not model.PrimaryPart do
		if not model.Parent or os.clock() - started > 10 then
			return
		end
		task.wait(0.1)
	end
	local t = labelFor(model)
	if t then
		tracked[model] = t
		refreshPrices()
	end
end

local animClock = 0
RunService.Heartbeat:Connect(function(dt)
	animClock += dt
	local camera = workspace.CurrentCamera
	local camPos = camera and camera.CFrame.Position or Vector3.zero
	for model, t in tracked do
		if not model.Parent then
			tracked[model] = nil
			continue
		end
		if t.rainbow and t.body then
			t.body.Color = Color3.fromHSV((animClock * 0.25 + t.phase) % 1, 0.8, 1)
		end
		if t.base and not Juice.lowFx and (t.base.Position - camPos).Magnitude < 90 then
			local bob = math.abs(math.sin(animClock * 3 + t.phase)) * 0.35
			local sway = math.sin(animClock * 1.6 + t.phase) * 0.12
			model:PivotTo(t.base * CFrame.new(0, bob, 0) * CFrame.Angles(0, sway, 0))
		end
	end
end)

-- Prompts --------------------------------------------------------------------------------

local function setupPrompt(prompt: ProximityPrompt)
	local kind = prompt:GetAttribute("PromptKind")
	if not kind then
		return
	end
	local owner = prompt:GetAttribute("OwnerUserId")
	if owner and owner ~= player.UserId then
		prompt.Enabled = false
		return
	end
	if kind == "BuyBelt" then
		prompt.ActionText = Lang.t("Prompt_Buy")
		local model = prompt:FindFirstAncestorOfClass("Model")
		local price = model and model:GetAttribute("Price")
		prompt.ObjectText = if price then "💰" .. Format.short(price) else ""
		local state = Store.state
		if state and state.passes and state.passes.QuickBuy then
			prompt.HoldDuration = 0
		end
	elseif kind == "Sell" then
		prompt.ActionText = Lang.t("Prompt_Sell")
	elseif kind == "Fuse" then
		prompt.ActionText = Lang.t("Prompt_Fuse")
	elseif kind == "BuyPedestal" then
		prompt.ActionText = Lang.t("Prompt_BuyPedestal")
		local price = prompt:GetAttribute("Price")
		prompt.ObjectText = if price then "💰" .. Format.short(price) else ""
	elseif kind == "Rebirth" then
		prompt.ActionText = Lang.t("Prompt_Rebirth")
	end
end

-- Signs and boards ----------------------------------------------------------------------------

local function surfaceText(part: BasePart, face: Enum.NormalId, text: string, color: Color3?): TextLabel
	local gui = Ui.create("SurfaceGui", {
		Face = face,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 40,
		LightInfluence = 0,
		Parent = part,
	})
	return Ui.label({
		Text = text,
		Size = UDim2.fromScale(1, 1),
		TextColor3 = color or Color3.new(1, 1, 1),
		StrokeThickness = 4,
		Parent = gui,
	})
end

local function setupPlotSign(sign: BasePart)
	local plot = sign:FindFirstAncestorOfClass("Model")
	if not plot then
		return
	end
	local front = surfaceText(sign, Enum.NormalId.Front, "")
	local back = surfaceText(sign, Enum.NormalId.Back, "")
	local function update()
		local name = plot:GetAttribute("OwnerName")
		local text = if name then Lang.t("World_Base", { player = name }) else Lang.t("World_FreeBase")
		local mine = plot:GetAttribute("OwnerUserId") == player.UserId
		for _, label in { front, back } do
			label.Text = text
			label.TextColor3 = if mine then Ui.colors.gold else Color3.new(1, 1, 1)
		end
	end
	plot:GetAttributeChangedSignal("OwnerName"):Connect(update)
	update()
end

local function setupLeaderboard(board: BasePart)
	local kind = board:GetAttribute("Board")
	local folder = ReplicatedStorage:WaitForChild("Leaderboards")
	local gui = Ui.create("SurfaceGui", {
		Face = Enum.NormalId.Left,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 30,
		LightInfluence = 0,
		Parent = board,
	}, { Ui.padding(16), Ui.list(6, false, Enum.HorizontalAlignment.Center) })
	Ui.label({
		Text = "🏆 " .. Lang.t(if kind == "TopEarned" then "World_TopEarned" else "World_TopRebirths"),
		Size = UDim2.new(1, 0, 0, 70),
		TextColor3 = Ui.colors.gold,
		LayoutOrder = 0,
		Parent = gui,
	})
	local rows = {}
	for i = 1, 10 do
		rows[i] = Ui.label({
			Text = "",
			Size = UDim2.new(1, 0, 0, 50),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = i,
			Parent = gui,
		})
	end
	local function update()
		local raw = folder:GetAttribute(kind)
		local ok, entries = pcall(HttpService.JSONDecode, HttpService, raw or "[]")
		for i, row in rows do
			local entry = ok and entries[i]
			if entry then
				local value = if kind == "TopEarned" then "💰" .. Format.short(entry.value) else tostring(entry.value)
				row.Text = `{entry.rank}. {entry.name}  -  {value}`
			else
				row.Text = ""
			end
		end
	end
	folder:GetAttributeChangedSignal(kind):Connect(update)
	update()
end

local signsDone: { [Instance]: boolean } = {}

local function setupSign(part: Instance)
	local kind = part:IsA("BasePart") and part:GetAttribute("SignKind")
	if not kind or signsDone[part] then
		return
	end
	signsDone[part] = true
	do
		if kind == "Belt" then
			for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
				surfaceText(
					part :: BasePart,
					face,
					"🌀 " .. Lang.t("World_Belt") .. " 🌀",
					Color3.fromRGB(255, 220, 60)
				)
			end
		elseif kind == "Plot" then
			setupPlotSign(part :: BasePart)
		elseif kind == "Leaderboard" then
			task.spawn(setupLeaderboard, part :: BasePart)
		elseif kind == "Altar" then
			local gui = Ui.create("BillboardGui", {
				Size = UDim2.fromOffset(260, 50),
				StudsOffset = Vector3.new(0, 4, 0),
				LightInfluence = 0,
				Parent = part,
			})
			Ui.label({
				Text = "🔁 " .. Lang.t("World_RebirthAltar"),
				Size = UDim2.fromScale(1, 1),
				TextColor3 = Ui.colors.purple,
				Parent = gui,
			})
		end
	end
end

-- Works with streaming: parts that arrive later are set up when they appear.
local function setupSigns(map: Instance)
	for _, part in map:GetDescendants() do
		setupSign(part)
	end
	map.DescendantAdded:Connect(function(part)
		task.defer(setupSign, part)
	end)
end

-- Own vault label -------------------------------------------------------------------------------

local vaultAmountLabel: TextLabel? = nil
local vaultHintLabel: TextLabel? = nil

local function setupVault()
	local index = player:GetAttribute("PlotIndex")
	if not index then
		return
	end
	local map = workspace:WaitForChild("Map")
	local plot = map:WaitForChild("Plot" .. index)
	local vault = plot:WaitForChild("Vault") :: BasePart
	local existing = vault:FindFirstChild("VaultLabel")
	if existing then
		existing:Destroy()
	end
	local gui = Ui.create("BillboardGui", {
		Name = "VaultLabel",
		Size = UDim2.fromOffset(240, 90),
		StudsOffset = Vector3.new(0, 5, 0),
		LightInfluence = 0,
		AlwaysOnTop = true,
		MaxDistance = 120,
		Parent = vault,
	}, { Ui.list(0, false, Enum.HorizontalAlignment.Center) })
	Ui.label({ Text = "🏦 " .. Lang.t("Hud_Vault"), Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 1, Parent = gui })
	vaultAmountLabel = Ui.label({
		Text = "💰0",
		Size = UDim2.new(1, 0, 0, 40),
		TextColor3 = Ui.colors.cash,
		LayoutOrder = 2,
		Parent = gui,
	})
	vaultHintLabel = Ui.label({
		Text = Lang.t("Hud_VaultHint"),
		Size = UDim2.new(1, 0, 0, 20),
		Font = Ui.FONT_BODY,
		LayoutOrder = 3,
		Parent = gui,
	})
end

function WorldFx.vaultPosition(): Vector3?
	local index = player:GetAttribute("PlotIndex")
	if not index then
		return nil
	end
	local cf = Layout.plotCFrame(index) * Layout.VAULT_OFFSET
	return cf.Position + Vector3.new(0, 3, 0)
end

-- Belt stripes -----------------------------------------------------------------------------------

local function animateBelt(map: Instance)
	local belt = map:WaitForChild("Belt")
	local stripes = belt:WaitForChild("Stripes")
	local parts = {}
	for _, stripe in stripes:GetChildren() do
		if stripe:IsA("BasePart") then
			table.insert(parts, { part = stripe, x = stripe.Position.X })
		end
	end
	local speed = (Layout.BELT_END.X - Layout.BELT_START.X) / 26
	RunService.Heartbeat:Connect(function(dt)
		for _, s in parts do
			s.x += speed * dt
			if s.x > Layout.BELT_END.X then
				s.x -= 310
			end
			s.part.CFrame = CFrame.new(s.x, 1.03, 0)
		end
	end)
end

-- Events -------------------------------------------------------------------------------------------

local eventFx: { any } = {}
local originalClock = Lighting.ClockTime

local function clearEventFx()
	for _, fx in eventFx do
		if typeof(fx) == "RBXScriptConnection" then
			fx:Disconnect()
		else
			fx:Destroy()
		end
	end
	table.clear(eventFx)
	TweenService:Create(Lighting, TweenInfo.new(2), { ClockTime = originalClock }):Play()
end

function WorldFx.setEvent(event: { key: string }?)
	clearEventFx()
	if not event then
		return
	end
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "EventTint"
	tint.Parent = Lighting
	table.insert(eventFx, tint)

	if event.key == "GoldenRain" then
		tint.TintColor = Color3.fromRGB(255, 240, 200)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.Transparency = 1
		part.Size = Vector3.new(160, 1, 160)
		part.Parent = workspace
		table.insert(eventFx, part)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 210, 50))
		emitter.Rate = if Juice.lowFx then 15 else 60
		emitter.Lifetime = NumberRange.new(4, 6)
		emitter.Speed = NumberRange.new(10, 16)
		emitter.EmissionDirection = Enum.NormalId.Bottom
		emitter.Size = NumberSequence.new(0.6)
		emitter.LightEmission = 1
		emitter.Parent = part
		table.insert(
			eventFx,
			RunService.Heartbeat:Connect(function()
				local camera = workspace.CurrentCamera
				if camera then
					part.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 40, 0))
				end
			end) :: any
		)
	elseif event.key == "ChaosHour" then
		tint.TintColor = Color3.fromRGB(255, 210, 210)
		tint.Saturation = 0.3
	elseif event.key == "Blackout" then
		TweenService:Create(Lighting, TweenInfo.new(2), { ClockTime = 0.5 }):Play()
		tint.Contrast = 0.2
	elseif event.key == "CosmicStorm" then
		tint.TintColor = Color3.fromRGB(220, 190, 255)
		tint.Saturation = 0.2
		TweenService:Create(Lighting, TweenInfo.new(2), { ClockTime = 20 }):Play()
	end
end

-- Init -----------------------------------------------------------------------------------------------

-- The character a prompt belongs to (belt model, or the model standing on a pedestal).
local function promptOwnerModel(prompt: ProximityPrompt): Tracked?
	local kind = prompt:GetAttribute("PromptKind")
	if kind == "BuyBelt" then
		local model = prompt:FindFirstAncestorOfClass("Model")
		return model and tracked[model]
	elseif kind == "Sell" or kind == "Fuse" then
		local slot = prompt.Parent and prompt.Parent:GetAttribute("Slot")
		for model, t in tracked do
			if model:GetAttribute("OwnerUserId") == player.UserId and model:GetAttribute("Slot") == slot then
				return t
			end
		end
	end
	return nil
end

-- Hide a character's label while its prompt is on screen, so they never overlap.
local function setupPromptLabelHiding()
	ProximityPromptService.PromptShown:Connect(function(prompt)
		local t = promptOwnerModel(prompt)
		if t then
			t.label.Enabled = false
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		local t = promptOwnerModel(prompt)
		if t then
			t.label.Enabled = true
		end
	end)
end

function WorldFx.init()
	setupPromptLabelHiding()
	for _, model in CollectionService:GetTagged("Brainrot") do
		task.spawn(onBrainrotAdded, model)
	end
	CollectionService:GetInstanceAddedSignal("Brainrot"):Connect(function(model)
		task.spawn(onBrainrotAdded, model)
	end)
	CollectionService:GetInstanceRemovedSignal("Brainrot"):Connect(function(model)
		tracked[model :: Model] = nil
	end)

	for _, prompt in workspace:GetDescendants() do
		if prompt:IsA("ProximityPrompt") then
			setupPrompt(prompt)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then
			task.defer(setupPrompt, d)
		end
	end)

	task.spawn(function()
		local map = workspace:WaitForChild("Map")
		setupSigns(map)
		animateBelt(map)
	end)

	player:GetAttributeChangedSignal("PlotIndex"):Connect(setupVault)
	task.spawn(setupVault)

	Store.onUpdated(function(state)
		refreshPrices()
		-- Auto-Collect owners never fill the vault: say so instead of showing 0.
		local auto = state.passes and state.passes.AutoCollect
		local label = vaultAmountLabel
		if label then
			label.Text = if auto then "✅ AUTO" else "💰" .. Format.short(state.vault or 0)
		end
		local hint = vaultHintLabel
		if hint then
			hint.Text = if auto then Lang.t("Hud_VaultAuto") else Lang.t("Hud_VaultHint")
		end
	end)
end

-- Exported for Effects (prompt hold times after buying Quick Buy).
WorldFx.refreshPrompts = function()
	for _, prompt in workspace:GetDescendants() do
		if prompt:IsA("ProximityPrompt") then
			setupPrompt(prompt)
		end
	end
end

return WorldFx
