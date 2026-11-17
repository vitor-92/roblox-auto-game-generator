--!nocheck
-- HortiGang client: loads the profile, shows the menu, and runs matches.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Lighting = game:GetService("Lighting")

local App = require(script.App)
local Match = require(script.Match)
local Kit = require(script.UI.Kit)
local Locale = require(script.Locale)
local L = Locale.t
local S = require(ReplicatedStorage.Shared.Sim)

-- The game draws its own HUD: hide Roblox's default backpack/health (keep chat and the menu).
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

-- Sky-ish backdrop and soft toon-like light.
Lighting.Ambient = Color3.fromRGB(150, 150, 140)
Lighting.OutdoorAmbient = Color3.fromRGB(170, 175, 150)
Lighting.Brightness = 2.6
Lighting.ClockTime = 14.5
Lighting.GeographicLatitude = 30
Lighting.EnvironmentDiffuseScale = 0.4
Lighting.EnvironmentSpecularScale = 0.1
Lighting.GlobalShadows = false

local menu
local function getMenu()
	if menu then
		return menu
	end
	local module = script.UI:FindFirstChild("Menu")
	if module then
		local ok, Menu = pcall(require, module)
		if ok then
			local ok2, m = pcall(Menu.new, App)
			if ok2 then
				menu = m
			else
				warn("[client] Menu.new failed: " .. tostring(m))
			end
		else
			warn("[client] Menu failed to load: " .. tostring(Menu))
		end
	end
	return menu
end

local toast
local function showToast(text)
	if toast then
		toast:Destroy()
	end
	local holder, body = Kit.card({
		Name = "Toast",
		Size = UDim2.fromOffset(420, 80),
		Position = UDim2.new(0.5, 0, 1, -40),
		AnchorPoint = Vector2.new(0.5, 1),
		Parent = App.screenGui,
	})
	Kit.label({ Text = text, TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = body })
	toast = holder
	task.delay(4, function()
		if toast == holder then
			holder:Destroy()
			toast = nil
		end
	end)
end

-- Fallback when the menu module is missing: one button that starts a quick match.
local fallback
local function showFallback()
	if fallback then
		fallback.Visible = true
		return
	end
	fallback = Kit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Kit.COLORS.leafDark, Parent = App.screenGui })
	Kit.label({ Text = "HortiGang", TextSize = 64, TextColor3 = Kit.COLORS.cream, stroke = 3, Size = UDim2.new(1, 0, 0, 90), Position = UDim2.fromScale(0, 0.18), Parent = fallback })
	Kit.button({ Text = L("Jogar online"), Size = UDim2.fromOffset(260, 64), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = fallback, onClick = function()
		App.play({})
	end })
	Kit.button({ Text = L("Treinar com bots"), color = Kit.COLORS.leaf, Size = UDim2.fromOffset(260, 64), Position = UDim2.fromScale(0.5, 0.64), AnchorPoint = Vector2.new(0.5, 0.5), Parent = fallback, onClick = function()
		App.play({ training = true })
	end })
end

local function showMenu()
	local m = getMenu()
	if m then
		m:show()
	else
		showFallback()
	end
end

local function hideMenu()
	if menu then
		menu:hide()
	end
	if fallback then
		fallback.Visible = false
	end
end

App.toMenu = function(message)
	Match.stop()
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	showMenu()
	if message then
		showToast(message)
	end
end

App.play = function(opts)
	opts = opts or {}
	local sel = App.selection
	local character = opts.character or sel.character
	if not S.isCharacterId(character) then
		character = "carrot-sniper"
	end
	hideMenu()
	Match.start({
		App = App,
		mode = opts.mode or sel.mode or S.QUICK_MATCH,
		character = character,
		training = opts.training,
		ranked = opts.ranked,
		create = opts.create,
		room = opts.room,
		botLevel = opts.botLevel or sel.botLevel,
		equalLevels = opts.equalLevels,
		tutorial = opts.tutorial,
		onMenu = function(message)
			App.toMenu(message)
		end,
	})
end

task.spawn(function()
	local before = Locale.lang
	App.loadProfile()
	-- The saved language differs from the Roblox one the menu was first drawn in.
	if Locale.lang ~= before and menu then
		menu:relocalize()
	end
end)
App.toMenu()
print("[HortiGang] client ready")
