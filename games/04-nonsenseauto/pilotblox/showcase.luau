-- Nonsenseauto's showcase driver for PilotBlox's TikTok clips (scene format,
-- version 2). PilotBlox runs it as a LocalScript only inside the Studio play
-- test it records; Rojo does not map this folder, so it never ships.
--
-- Each scene asks the server stage (stage.server.luau) for its moment, plays
-- it with real keys (E buys on the belt, F fuses, walking collects the
-- vault) and directs the camera: close on the moment, then a reveal of the
-- result. Markers fire from the game's own remotes (Announce, Effect).

local PilotBlox = ...

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Found lazily: the driver must answer PilotBlox even while the game loads.
local Layout = nil
local Remotes: Instance? = nil

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local driver = {
	version = 2,
	scenes = {
		{ id = "secreto", title = "O Secreto na esteira", hook = "Peguei o SECRETO de 0,1%", weight = 3, seconds = 14 },
		{
			id = "colossal",
			title = "Dois Secretos gigantes viram Colossal",
			hook = "4 SECRETOS viraram 1 COLOSSAL",
			weight = 3,
			seconds = 14,
		},
		{
			id = "fusao",
			title = "Fusão em gigante",
			hook = "Fundi 2 iguais e virou GIGANTE",
			weight = 2,
			seconds = 13,
		},
		{
			id = "cosmica",
			title = "Tempestade Cósmica",
			hook = "Mutação CÓSMICA: só na tempestade",
			weight = 2,
			seconds = 15,
		},
		{ id = "cofre", title = "Cofre lotado", hook = "10 minutos de renda de uma vez", weight = 1, seconds = 12 },
	},
}

local FUSIONS = {
	fusao = { id = "anvil_king", slots = { 2, 3 }, grown = "Giant", hook = "Fundi 2 iguais e virou GIGANTE" },
	colossal = {
		id = "absolute_nonsense",
		slots = { 4, 6 },
		grown = "Colossal",
		hook = "4 SECRETOS viraram 1 COLOSSAL",
	},
}

local gotState = false
local skipped = false
local connections = {}

local function newTake(id: string)
	return {
		scene = id,
		started = os.clock(),
		cued = false,
		cuedAt = 0,
		spawnCued = false,
		targetId = nil :: string?,
		targetMutation = nil :: string?,
		lastTry = 0,
		tries = 0,
		done = false,
		ending = 0,
	}
end
local take = newTake("")

-- Camera rig ---------------------------------------------------------------------------

local rig: (() -> (Vector3?, Vector3?))? = nil
local rigSpeed = 4
local current: CFrame? = nil

local function shot(fn: () -> (Vector3?, Vector3?), speed: number, cut: boolean?)
	rig = fn
	rigSpeed = speed
	if cut then
		current = nil
	end
end

local function useRig()
	PilotBlox.camera(function(_cf: CFrame, dt: number)
		if not rig then
			return nil
		end
		local eye, at = rig()
		if not eye or not at then
			return current
		end
		local goal = CFrame.lookAt(eye, at)
		current = if current then current:Lerp(goal, 1 - math.exp(-rigSpeed * dt)) else goal
		return current, 70
	end)
end

-- Helpers ------------------------------------------------------------------------------

local function root(): BasePart?
	local character = player.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

local function plotFrame(): CFrame?
	local index = player:GetAttribute("PlotIndex")
	return if Layout and typeof(index) == "number" then Layout.plotCFrame(index) else nil
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.new(0, 0, -1)
end

local function box(model: Model): (Vector3, Vector3)
	local cf, size = model:GetBoundingBox()
	return cf.Position, size
end

local function beltModel(id: string?, mutation: string?): Model?
	local folder = workspace:FindFirstChild("BeltCharacters")
	if not folder or not id then
		return nil
	end
	for _, model in folder:GetChildren() do
		if
			model:IsA("Model")
			and model:GetAttribute("CharacterId") == id
			and model:GetAttribute("Mutation") == mutation
		then
			return model
		end
	end
	return nil
end

local function ownedModel(id: string?, size: string?, slot: number?): Model?
	local folder = workspace:FindFirstChild("Brainrots")
	if not folder then
		return nil
	end
	for _, model in folder:GetChildren() do
		if
			model:IsA("Model")
			and model:GetAttribute("OwnerUserId") == player.UserId
			and (id == nil or model:GetAttribute("CharacterId") == id)
			and (size == nil or model:GetAttribute("Size") == size)
			and (slot == nil or model:GetAttribute("Slot") == slot)
		then
			return model
		end
	end
	return nil
end

-- The movement key that walks along `dir` with the camera as it is now.
local function keyToward(dir: Vector3): string
	local look = flat(camera.CFrame.LookVector)
	local right = flat(camera.CFrame.RightVector)
	local f, r = dir:Dot(look), dir:Dot(right)
	if math.abs(f) >= math.abs(r) then
		return if f > 0 then "W" else "S"
	end
	return if r > 0 then "D" else "A"
end

local function finishIn(seconds: number)
	take.done = true
	take.ending = os.clock() + seconds
end

-- Shots --------------------------------------------------------------------------------

local GATE = Vector3.new(-150, 4, 0)

-- Over the player's shoulder towards the belt's gate; follows the wanted
-- character as it rides in.
local function beltShot(): (Vector3?, Vector3?)
	local part = root()
	if not part then
		return nil, nil
	end
	local p = part.Position
	local dir = flat(p - GATE)
	local model = beltModel(take.targetId, take.targetMutation)
	if model then
		local center, size = box(model)
		local eye = p + dir * 9 + Vector3.new(0, 4 + size.Y * 0.3, 0)
		return eye, center + Vector3.new(0, size.Y * 0.15, 0)
	end
	return p + dir * 11 + Vector3.new(0, 6, 0), (p + GATE) / 2 + Vector3.new(0, 2, 0)
end

-- From the belt side, the character standing on its pedestal.
local function pedestalShot(getModel: () -> Model?, pull: number): () -> (Vector3?, Vector3?)
	return function()
		local model = getModel()
		local frame = plotFrame()
		if not model or not frame then
			return nil, nil
		end
		local center, size = box(model)
		local towardBelt = flat(frame.LookVector) -- a plot looks from its base towards the belt
		local dist = math.max(size.Y * 1.25, size.X * 1.6, 12) + pull
		local eye = center
			+ towardBelt * dist
			+ frame.RightVector * (dist * 0.25)
			+ Vector3.new(0, size.Y * 0.35 + 2, 0)
		return eye, center + Vector3.new(0, size.Y * 0.1, 0)
	end
end

-- Belt scenes (secreto, cosmica) -------------------------------------------------------

local function beltStep(): string?
	local now = os.clock()
	if not take.cued then
		take.cued = true
		take.cuedAt = now
		shot(beltShot, 3.5, true)
		return if take.scene == "cosmica" then "stage:storm" else "stage:secret"
	end
	if take.scene == "cosmica" and not take.spawnCued and now - take.cuedAt > 1.6 then
		take.spawnCued = true
		return "stage:cosmic"
	end
	local model = beltModel(take.targetId, take.targetMutation)
	local part = root()
	if model and part and now - take.lastTry > 1.2 then
		local center = box(model)
		local offset = center - part.Position
		if Vector3.new(offset.X, 0, offset.Z).Magnitude < 12 then
			take.lastTry = now
			return "hold:E:700"
		end
	end
	task.wait(0.05)
	return nil
end

-- Fusion scenes (fusao, colossal) ------------------------------------------------------

local function fusionStep(): string?
	local fusion = FUSIONS[take.scene]
	local now = os.clock()
	if not take.cued then
		take.cued = true
		take.cuedAt = now
		shot(function()
			local a = ownedModel(fusion.id, nil, fusion.slots[1])
			local b = ownedModel(fusion.id, nil, fusion.slots[2])
			local frame = plotFrame()
			if not a or not b or not frame then
				return nil, nil
			end
			local ca, sa = box(a)
			local cb = box(b)
			local mid = (ca + cb) / 2
			local spread = (ca - cb).Magnitude + sa.X
			local dist = math.max(spread * 1.2, sa.Y * 1.4, 12)
			local towardBelt = flat(frame.LookVector)
			local eye = mid + towardBelt * dist + Vector3.new(0, sa.Y * 0.3 + 2, 0)
			return eye, mid + Vector3.new(0, sa.Y * 0.05, 0)
		end, 3, true)
		return nil
	end
	if now - take.cuedAt > 0.9 and now - take.lastTry > 1.5 and take.tries < 3 then
		take.lastTry = now
		take.tries += 1
		return "hold:F:500"
	end
	task.wait(0.05)
	return nil
end

-- Vault scene (cofre) ------------------------------------------------------------------

local function vaultPoint(): Vector3?
	local frame = plotFrame()
	return if frame and Layout then (frame * Layout.VAULT_OFFSET * CFrame.new(0, 2.6, 0)).Position else nil
end

local function vaultStep(): string?
	local now = os.clock()
	if not take.cued then
		take.cued = true
		take.cuedAt = now
		shot(function()
			local part = root()
			local vault = vaultPoint()
			if not part or not vault then
				return nil, nil
			end
			local dir = flat(vault - part.Position)
			local right = dir:Cross(Vector3.yAxis)
			return part.Position - dir * 9 + right * 2.5 + Vector3.new(0, 5, 0), vault + Vector3.new(0, 1, 0)
		end, 4, true)
		return nil
	end
	local part = root()
	local vault = vaultPoint()
	if part and vault and now - take.cuedAt > 0.6 and now - take.lastTry > 1.6 and take.tries < 3 then
		take.lastTry = now
		take.tries += 1
		return "hold:" .. keyToward(flat(vault - part.Position)) .. ":1000"
	end
	task.wait(0.05)
	return nil
end

-- Game events -> markers ----------------------------------------------------------------

-- Connects to the game's remotes once they exist.
local function connect(): boolean
	if Remotes then
		return true
	end
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local layout = shared and shared:FindFirstChild("Layout")
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not layout or not remotes then
		return false
	end
	Layout = require(layout :: ModuleScript)
	Remotes = remotes
	table.insert(
		connections,
		remotes:WaitForChild("State").OnClientEvent:Connect(function()
			gotState = true
		end)
	)

	table.insert(
		connections,
		remotes:WaitForChild("EventState").OnClientEvent:Connect(function(event)
			if take.scene == "cosmica" and typeof(event) == "table" and event.key == "CosmicStorm" then
				PilotBlox.mark("tempestade", nil)
			end
		end)
	)

	table.insert(
		connections,
		remotes:WaitForChild("Announce").OnClientEvent:Connect(function(kind, info)
			if kind ~= "Spawn" or typeof(info) ~= "table" or take.targetId then
				return
			end
			if
				(take.scene == "secreto" and info.rarity == "Secret")
				or (take.scene == "cosmica" and info.mutation == "Cosmic")
			then
				take.targetId = info.id
				take.targetMutation = info.mutation
				PilotBlox.mark("na_esteira", nil)
			end
		end)
	)

	table.insert(
		connections,
		remotes:WaitForChild("Effect").OnClientEvent:Connect(function(kind, info)
			if take.scene == "" or take.done or typeof(info) ~= "table" then
				return
			end
			if kind == "Buy" and info.id == take.targetId then
				if take.scene == "secreto" then
					PilotBlox.mark("secreto", "Peguei o SECRETO de 0,1%")
				else
					PilotBlox.mark("cosmico", "Mutação CÓSMICA: renda x10")
				end
				local id, mutation = take.targetId, take.targetMutation
				task.delay(1.1, function()
					shot(
						pedestalShot(function()
							local model = ownedModel(id, "Normal")
							return if model and model:GetAttribute("Mutation") == mutation then model else nil
						end, 2),
						2.2
					)
				end)
				finishIn(4.2)
			elseif kind == "Fuse" and FUSIONS[take.scene] then
				local fusion = FUSIONS[take.scene]
				PilotBlox.mark(string.lower(fusion.grown), fusion.hook)
				shot(
					pedestalShot(function()
						return ownedModel(fusion.id, fusion.grown, fusion.slots[1])
					end, 4),
					2.5
				)
				finishIn(3.8)
			elseif kind == "Collect" and take.scene == "cofre" then
				PilotBlox.mark("cofre", "10 minutos de renda de uma vez")
				task.delay(1.2, function()
					shot(function()
						local vault = vaultPoint()
						local frame = plotFrame()
						if not vault or not frame then
							return nil, nil
						end
						local towardBelt = flat(frame.LookVector)
						return vault + towardBelt * 12 + frame.RightVector * 4 + Vector3.new(0, 9, 0),
							vault - towardBelt * 12 + Vector3.new(0, 2, 0)
					end, 2)
				end)
				finishIn(4)
			end
		end)
	)
	return true
end

-- Driver ------------------------------------------------------------------------------------

function driver.ready(): boolean
	return root() ~= nil and plotFrame() ~= nil and gotState and skipped
end

function driver.begin(id: string)
	take = newTake(id)
	useRig()
end

function driver.step(): string?
	if take.scene == "" then
		-- Warm up: wait for the base, then skip the tutorial the way its button does.
		if not connect() then
			task.wait(0.5)
			return nil
		end
		if plotFrame() and not skipped then
			local ok = pcall(function()
				(Remotes :: any).Request:InvokeServer("skipTutorial")
			end)
			skipped = ok
			gotState = gotState or ok
			return nil
		end
		task.wait(0.5)
		return nil
	end
	local now = os.clock()
	if take.done then
		if now >= take.ending then
			return "done"
		end
		task.wait(0.05)
		return nil
	end
	if now - take.started > 16 then
		return "done"
	end
	if take.scene == "secreto" or take.scene == "cosmica" then
		return beltStep()
	elseif FUSIONS[take.scene] then
		return fusionStep()
	elseif take.scene == "cofre" then
		return vaultStep()
	end
	return "done"
end

function driver.finish(_id: string)
	take = newTake("")
	rig = nil
	current = nil
	PilotBlox.camera(nil)
	camera.FieldOfView = 70
end

function driver.stop()
	for _, connection in connections do
		connection:Disconnect()
	end
end

return driver
