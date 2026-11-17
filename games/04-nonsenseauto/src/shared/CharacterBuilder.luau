-- Builds a character Model from its "look" recipe (body + googly eyes + extras).
-- If ReplicatedStorage.Assets.Characters.<id> exists (e.g. an AI-generated mesh), that is cloned instead.
-- The model pivot is the bottom center; front faces -Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Characters = require(script.Parent.Config.Characters)
local Rarities = require(script.Parent.Config.Rarities)
local Mutations = require(script.Parent.Config.Mutations)

local CharacterBuilder = {}

local BLACK = Color3.fromRGB(20, 20, 25)
local WHITE = Color3.fromRGB(250, 250, 250)
local ORANGE = Color3.fromRGB(255, 170, 40)
local GOLD = Color3.fromRGB(255, 210, 40)

type Ctx = {
	model: Model,
	root: BasePart,
	body: BasePart,
	w: number,
	h: number,
	d: number,
	cy: number, -- body center height
	top: number,
	front: number, -- z of the front surface (negative)
	color: Color3,
	accent: Color3,
	eyeY: number,
	eyeX: number,
	noEyes: boolean,
	sleepy: boolean,
	legs: boolean,
}

local function part(ctx: Ctx, name: string, size: Vector3, color: Color3, cframe: CFrame, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.CFrame = cframe
	p.Shape = shape or Enum.PartType.Block
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = true
	p.Massless = true
	p.CastShadow = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = ctx.root
	weld.Part1 = p
	weld.Parent = p
	p.Parent = ctx.model
	return p
end

local function ball(ctx: Ctx, name: string, diameter: number, color: Color3, position: Vector3): Part
	return part(ctx, name, Vector3.one * diameter, color, CFrame.new(position), Enum.PartType.Ball)
end

local function ellipsoid(ctx: Ctx, name: string, size: Vector3, color: Color3, cframe: CFrame): Part
	local p = part(ctx, name, size, color, cframe)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function cylinderUp(
	ctx: Ctx,
	name: string,
	height: number,
	diameter: number,
	color: Color3,
	position: Vector3
): Part
	return part(
		ctx,
		name,
		Vector3.new(height, diameter, diameter),
		color,
		CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)),
		Enum.PartType.Cylinder
	)
end

local function billboardIcon(ctx: Ctx, text: string, offset: Vector3, size: number)
	local attachment = Instance.new("Attachment")
	attachment.Position = offset - ctx.body.Position
	attachment.Parent = ctx.body
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(size, size)
	gui.Adornee = attachment
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextColor3 = WHITE
	label.Parent = gui
	gui.Parent = attachment
end

local function sparkles(ctx: Ctx, color: Color3)
	local s = Instance.new("Sparkles")
	s.SparkleColor = color
	s.Parent = ctx.body
end

-- Extras ----------------------------------------------------------------------

local extras: { [string]: (Ctx) -> () } = {}

extras.legs = function(ctx)
	local legColor = ctx.color:Lerp(BLACK, 0.45)
	for _, side in { -1, 1 } do
		part(ctx, "Leg", Vector3.new(0.45, 1, 0.45), legColor, CFrame.new(side * ctx.w * 0.22, 0.5, 0))
		part(ctx, "Foot", Vector3.new(0.7, 0.25, 0.9), legColor, CFrame.new(side * ctx.w * 0.22, 0.12, -0.2))
	end
end

extras.arms = function(ctx)
	for _, side in { -1, 1 } do
		part(
			ctx,
			"Arm",
			Vector3.new(0.35, 1.6, 0.35),
			ctx.color:Lerp(BLACK, 0.3),
			CFrame.new(side * (ctx.w / 2 + 0.25), ctx.cy, 0) * CFrame.Angles(0, 0, side * math.rad(-35))
		)
	end
end

extras.wings = function(ctx)
	for _, side in { -1, 1 } do
		part(
			ctx,
			"Wing",
			Vector3.new(0.2, 1.3, 2),
			ctx.accent:Lerp(WHITE, 0.4),
			CFrame.new(side * (ctx.w / 2 + 0.3), ctx.cy + 0.3, 0.2) * CFrame.Angles(0, 0, side * math.rad(-40))
		)
	end
end

extras.beak = function(ctx)
	part(ctx, "Beak", Vector3.new(0.6, 0.35, 0.8), ORANGE, CFrame.new(0, ctx.eyeY - 0.55, ctx.front - 0.3))
end

extras.glasses = function(ctx)
	part(
		ctx,
		"GlassesBar",
		Vector3.new(ctx.eyeX * 2 + 0.9, 0.12, 0.1),
		BLACK,
		CFrame.new(0, ctx.eyeY, ctx.front - 0.45)
	)
	for _, side in { -1, 1 } do
		local lens = part(
			ctx,
			"Lens",
			Vector3.new(0.85, 0.65, 0.08),
			BLACK,
			CFrame.new(side * ctx.eyeX, ctx.eyeY, ctx.front - 0.5)
		)
		lens.Transparency = 0.15
	end
end

extras.visor = function(ctx)
	local v = part(
		ctx,
		"Visor",
		Vector3.new(ctx.eyeX * 2 + 1.1, 0.5, 0.15),
		Color3.fromRGB(80, 230, 255),
		CFrame.new(0, ctx.eyeY, ctx.front - 0.45)
	)
	v.Material = Enum.Material.Neon
end

extras.tie = function(ctx)
	part(ctx, "Tie", Vector3.new(0.45, 1.1, 0.1), ctx.accent, CFrame.new(0, ctx.cy - ctx.h * 0.2, ctx.front - 0.05))
end

extras.hat = function(ctx)
	part(
		ctx,
		"HatBrim",
		Vector3.new(0.15, 2.4, 2.4),
		ctx.accent,
		CFrame.new(0, ctx.top + 0.07, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Enum.PartType.Cylinder
	)
	cylinderUp(ctx, "HatTop", 1.3, 1.6, ctx.accent, Vector3.new(0, ctx.top + 0.75, 0))
end

extras.piratehat = function(ctx)
	part(ctx, "PirateHat", Vector3.new(ctx.w * 1.1, 0.9, 1.2), BLACK, CFrame.new(0, ctx.top + 0.45, 0))
	part(ctx, "Skull", Vector3.new(0.5, 0.5, 0.1), WHITE, CFrame.new(0, ctx.top + 0.5, -0.65))
end

extras.chefhat = function(ctx)
	cylinderUp(ctx, "ChefBase", 0.8, 1.6, WHITE, Vector3.new(0, ctx.top + 0.4, 0))
	ball(ctx, "ChefPuff", 2, WHITE, Vector3.new(0, ctx.top + 1.2, 0))
end

extras.nightcap = function(ctx)
	part(
		ctx,
		"Nightcap",
		Vector3.new(1.4, 1.8, 1.4),
		ctx.accent,
		CFrame.new(0.3, ctx.top + 0.7, 0) * CFrame.Angles(0, 0, math.rad(-25))
	)
	ball(ctx, "Pompom", 0.5, WHITE, Vector3.new(0.75, ctx.top + 1.6, 0))
end

extras.crown = function(ctx)
	part(ctx, "Crown", Vector3.new(1.8, 0.4, 1.8), GOLD, CFrame.new(0, ctx.top + 0.2, 0)).Material = Enum.Material.Foil
	for i = 0, 3 do
		local angle = i * math.pi / 2
		part(
			ctx,
			"CrownSpike",
			Vector3.new(0.35, 0.6, 0.35),
			GOLD,
			CFrame.new(math.cos(angle) * 0.7, ctx.top + 0.6, math.sin(angle) * 0.7)
		).Material =
			Enum.Material.Foil
	end
end

extras.helmet = function(ctx)
	local helmet = ball(
		ctx,
		"Helmet",
		math.max(ctx.w, ctx.d) * 1.15,
		Color3.fromRGB(200, 230, 255),
		Vector3.new(0, ctx.top - 0.4, 0)
	)
	helmet.Transparency = 0.65
	helmet.Material = Enum.Material.Glass
end

extras.antenna = function(ctx)
	for _, side in { -1, 1 } do
		part(
			ctx,
			"Antenna",
			Vector3.new(0.12, 1.2, 0.12),
			BLACK,
			CFrame.new(side * 0.4, ctx.top + 0.5, 0) * CFrame.Angles(0, 0, side * math.rad(-20))
		)
		ball(ctx, "AntennaTip", 0.35, ctx.accent, Vector3.new(side * 0.62, ctx.top + 1.1, 0))
	end
end

extras.horns = function(ctx)
	for _, side in { -1, 1 } do
		part(
			ctx,
			"Horn",
			Vector3.new(0.3, 1, 0.3),
			Color3.fromRGB(240, 230, 200),
			CFrame.new(side * ctx.w * 0.3, ctx.top + 0.4, 0) * CFrame.Angles(0, 0, side * math.rad(-30))
		)
	end
end

extras.ears = function(ctx)
	for _, side in { -1, 1 } do
		ball(ctx, "Ear", 0.8, ctx.color:Lerp(BLACK, 0.15), Vector3.new(side * ctx.w * 0.33, ctx.top - 0.1, 0))
	end
end

extras.tail = function(ctx)
	part(
		ctx,
		"Tail",
		Vector3.new(0.5, 0.5, 1.4),
		ctx.color,
		CFrame.new(0, ctx.cy - 0.3, ctx.d / 2 + 0.5) * CFrame.Angles(math.rad(25), 0, 0)
	)
end

extras.halo = function(ctx)
	local halo = part(
		ctx,
		"Halo",
		Vector3.new(0.15, 2.2, 2.2),
		Color3.fromRGB(255, 240, 120),
		CFrame.new(0, ctx.top + 0.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Enum.PartType.Cylinder
	)
	halo.Material = Enum.Material.Neon
	halo.Transparency = 0.2
end

extras.spikes = function(ctx)
	for i = 1, 6 do
		local side = if i % 2 == 0 then 1 else -1
		local y = ctx.cy - ctx.h * 0.3 + (i // 2) * ctx.h * 0.25
		part(
			ctx,
			"Spike",
			Vector3.new(0.5, 0.12, 0.12),
			Color3.fromRGB(250, 250, 200),
			CFrame.new(side * (ctx.w / 2 + 0.2), y, 0)
		)
	end
end

extras.stripes = function(ctx)
	for _, f in { 0.25, 0.6 } do
		part(
			ctx,
			"Stripe",
			Vector3.new(ctx.w + 0.06, ctx.h * 0.12, ctx.d + 0.06),
			ctx.accent,
			CFrame.new(0, ctx.cy - ctx.h / 2 + ctx.h * f, 0)
		)
	end
end

extras.spots = function(ctx)
	local spots = {
		Vector3.new(ctx.w / 2, ctx.cy + 0.3, 0.3),
		Vector3.new(-ctx.w / 2, ctx.cy - 0.2, -0.2),
		Vector3.new(0.4, ctx.top, 0.4),
	}
	for _, pos in spots do
		part(
			ctx,
			"Spot",
			Vector3.new(0.12, 0.9, 1.1),
			BLACK,
			CFrame.new(pos) * CFrame.Angles(0, 0, if pos.Y == ctx.top then math.rad(90) else 0)
		)
	end
end

extras.tear = function(ctx)
	ball(
		ctx,
		"Tear",
		0.35,
		Color3.fromRGB(100, 180, 255),
		Vector3.new(ctx.eyeX + 0.1, ctx.eyeY - 0.6, ctx.front - 0.15)
	)
end

extras.sweat = function(ctx)
	ball(ctx, "Sweat", 0.4, Color3.fromRGB(100, 180, 255), Vector3.new(ctx.w * 0.4, ctx.top - 0.2, ctx.front * 0.5))
end

extras.blush = function(ctx)
	for _, side in { -1, 1 } do
		part(
			ctx,
			"Blush",
			Vector3.new(0.5, 0.25, 0.06),
			Color3.fromRGB(255, 130, 160),
			CFrame.new(side * (ctx.eyeX + 0.3), ctx.eyeY - 0.5, ctx.front - 0.03)
		)
	end
end

extras.angry = function(ctx)
	for _, side in { -1, 1 } do
		part(
			ctx,
			"Brow",
			Vector3.new(0.7, 0.15, 0.1),
			BLACK,
			CFrame.new(side * ctx.eyeX, ctx.eyeY + 0.55, ctx.front - 0.3) * CFrame.Angles(0, 0, side * math.rad(25))
		)
	end
end

extras.sleepy = function(ctx)
	ctx.sleepy = true
end

extras.bigmouth = function(ctx)
	part(
		ctx,
		"BigMouth",
		Vector3.new(ctx.w * 0.45, 0.6, 0.1),
		Color3.fromRGB(120, 20, 30),
		CFrame.new(0, ctx.eyeY - 0.9, ctx.front - 0.02)
	)
end

extras.mustache = function(ctx)
	part(ctx, "Mustache", Vector3.new(1.3, 0.25, 0.12), BLACK, CFrame.new(0, ctx.eyeY - 0.6, ctx.front - 0.08))
end

extras.beard = function(ctx)
	part(ctx, "Beard", Vector3.new(ctx.w * 0.5, 1, 0.3), ctx.accent, CFrame.new(0, ctx.eyeY - 1.1, ctx.front - 0.1))
end

extras.eyepatch = function(ctx)
	part(ctx, "Eyepatch", Vector3.new(0.8, 0.7, 0.1), BLACK, CFrame.new(ctx.eyeX, ctx.eyeY, ctx.front - 0.5))
	part(
		ctx,
		"Strap",
		Vector3.new(ctx.w + 0.1, 0.1, 0.1),
		BLACK,
		CFrame.new(0, ctx.eyeY + 0.3, ctx.front - 0.45) * CFrame.Angles(0, 0, math.rad(15))
	)
end

extras.toast = function(ctx)
	for _, side in { -1, 1 } do
		part(
			ctx,
			"Toast",
			Vector3.new(0.3, 1.2, 1.4),
			Color3.fromRGB(210, 150, 70),
			CFrame.new(side * 0.5, ctx.top + 0.3, 0)
		)
	end
end

extras.bristles = function(ctx)
	part(ctx, "Bristles", Vector3.new(ctx.w * 1.4, 1, ctx.d * 0.8), ctx.accent, CFrame.new(0, 0.5, 0))
end

extras.shell = function(ctx)
	ball(ctx, "Shell", ctx.h * 0.95, ctx.accent, Vector3.new(0, ctx.cy + 0.4, ctx.d * 0.35))
end

extras.handle = function(ctx)
	part(
		ctx,
		"Handle",
		Vector3.new(0.2, ctx.h * 0.5, 0.25),
		Color3.fromRGB(180, 180, 190),
		CFrame.new(ctx.w / 2 + 0.15, ctx.cy, ctx.front + 0.4)
	)
end

extras.laces = function(ctx)
	for i = 0, 2 do
		part(ctx, "Lace", Vector3.new(ctx.w * 0.5, 0.1, 0.15), WHITE, CFrame.new(0, ctx.top + 0.05, -0.3 + i * 0.4))
	end
end

extras.leaves = function(ctx)
	for i = -1, 1 do
		part(
			ctx,
			"Leaf",
			Vector3.new(0.3, 1.4, 0.8),
			ctx.accent,
			CFrame.new(i * 0.35, ctx.top + 0.5, 0) * CFrame.Angles(0, 0, math.rad(i * -25))
		)
	end
end

extras.question = function(ctx)
	billboardIcon(ctx, "?", Vector3.new(0, ctx.top + 1.2, 0), 2)
end

extras.heart = function(ctx)
	billboardIcon(ctx, "❤", Vector3.new(0, ctx.top + 1, 0), 1.6)
end

extras.bolt = function(ctx)
	billboardIcon(ctx, "⚡", Vector3.new(0, ctx.top + 1.1, 0), 2)
end

extras.jetpack = function(ctx)
	part(
		ctx,
		"Jetpack",
		Vector3.new(ctx.w * 0.6, ctx.h * 0.6, 0.6),
		Color3.fromRGB(120, 120, 135),
		CFrame.new(0, ctx.cy, ctx.d / 2 + 0.3)
	)
	for _, side in { -1, 1 } do
		local flame = cylinderUp(
			ctx,
			"Flame",
			0.8,
			0.4,
			Color3.fromRGB(255, 140, 30),
			Vector3.new(side * 0.35, ctx.cy - ctx.h * 0.3 - 0.4, ctx.d / 2 + 0.3)
		)
		flame.Material = Enum.Material.Neon
	end
end

extras.sign = function(ctx)
	part(
		ctx,
		"SignStick",
		Vector3.new(0.15, 2.2, 0.15),
		Color3.fromRGB(150, 100, 50),
		CFrame.new(ctx.w / 2 + 0.5, ctx.cy + 0.8, 0)
	)
	part(ctx, "SignBoard", Vector3.new(1.6, 1, 0.1), WHITE, CFrame.new(ctx.w / 2 + 0.5, ctx.cy + 2, -0.1))
end

extras.mic = function(ctx)
	part(ctx, "MicStick", Vector3.new(0.15, 0.8, 0.15), BLACK, CFrame.new(0.5, ctx.eyeY - 1, ctx.front - 0.4))
	ball(ctx, "MicHead", 0.45, Color3.fromRGB(80, 80, 90), Vector3.new(0.5, ctx.eyeY - 0.5, ctx.front - 0.4))
end

extras.headband = function(ctx)
	part(ctx, "Headband", Vector3.new(ctx.w + 0.08, 0.35, ctx.d + 0.08), ctx.accent, CFrame.new(0, ctx.eyeY + 0.55, 0))
	part(
		ctx,
		"BandTail",
		Vector3.new(0.2, 0.25, 1.2),
		ctx.accent,
		CFrame.new(0.2, ctx.eyeY + 0.4, ctx.d / 2 + 0.5) * CFrame.Angles(math.rad(-20), 0, 0)
	)
end

extras.phone = function(ctx)
	part(
		ctx,
		"Phone",
		Vector3.new(0.6, 1, 0.1),
		BLACK,
		CFrame.new(ctx.w / 2 + 0.3, ctx.cy + 0.3, ctx.front + 0.2) * CFrame.Angles(0, math.rad(-30), 0)
	)
end

extras.magnifier = function(ctx)
	part(
		ctx,
		"MagStick",
		Vector3.new(0.15, 0.9, 0.15),
		Color3.fromRGB(120, 80, 40),
		CFrame.new(ctx.w / 2 + 0.4, ctx.cy - 0.3, ctx.front)
	)
	local glass =
		ball(ctx, "MagGlass", 0.8, Color3.fromRGB(200, 240, 255), Vector3.new(ctx.w / 2 + 0.4, ctx.cy + 0.4, ctx.front))
	glass.Transparency = 0.4
end

extras.comb = function(ctx)
	for i = -1, 1 do
		ball(ctx, "Comb", 0.55, Color3.fromRGB(230, 40, 40), Vector3.new(0, ctx.top + 0.1, i * 0.35))
	end
end

extras.headphones = function(ctx)
	part(ctx, "HeadphoneBand", Vector3.new(ctx.w + 0.4, 0.2, 0.3), BLACK, CFrame.new(0, ctx.top + 0.1, 0))
	for _, side in { -1, 1 } do
		part(
			ctx,
			"HeadphoneCup",
			Vector3.new(0.35, 0.9, 0.9),
			ctx.accent,
			CFrame.new(side * (ctx.w / 2 + 0.15), ctx.eyeY, 0)
		)
	end
end

extras.whistle = function(ctx)
	part(
		ctx,
		"Whistle",
		Vector3.new(0.3, 0.3, 0.5),
		Color3.fromRGB(200, 200, 210),
		CFrame.new(0, ctx.cy - 0.4, ctx.front - 0.2)
	)
end

extras.skate = function(ctx)
	part(ctx, "Board", Vector3.new(ctx.w * 0.9, 0.18, ctx.d + 1.2), ctx.accent, CFrame.new(0, 0.45, 0))
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			ball(ctx, "Wheel", 0.35, BLACK, Vector3.new(x * ctx.w * 0.3, 0.2, z * (ctx.d / 2 + 0.3)))
		end
	end
end

extras.claws = function(ctx)
	for _, side in { -1, 1 } do
		ball(
			ctx,
			"Claw",
			1,
			ctx.color:Lerp(Color3.new(1, 0, 0), 0.2),
			Vector3.new(side * (ctx.w / 2 + 0.5), ctx.cy + 0.3, ctx.front + 0.2)
		)
	end
end

extras.sparkles = function(ctx)
	sparkles(ctx, ctx.accent)
end

extras.porthole = function(ctx)
	part(
		ctx,
		"Porthole",
		Vector3.new(0.15, ctx.w * 0.7, ctx.w * 0.7),
		Color3.fromRGB(150, 150, 160),
		CFrame.new(0, ctx.cy - 0.2, ctx.front - 0.05) * CFrame.Angles(0, math.rad(90), 0),
		Enum.PartType.Cylinder
	)
	local glass = part(
		ctx,
		"PortholeGlass",
		Vector3.new(0.18, ctx.w * 0.5, ctx.w * 0.5),
		Color3.fromRGB(110, 190, 255),
		CFrame.new(0, ctx.cy - 0.2, ctx.front - 0.08) * CFrame.Angles(0, math.rad(90), 0),
		Enum.PartType.Cylinder
	)
	glass.Transparency = 0.2
end

extras.belly = function(ctx)
	ellipsoid(
		ctx,
		"Belly",
		Vector3.new(ctx.w * 0.7, ctx.h * 0.6, 0.6),
		ctx.accent,
		CFrame.new(0, ctx.cy - ctx.h * 0.12, ctx.front + 0.2)
	)
end

extras.cape = function(ctx)
	part(
		ctx,
		"Cape",
		Vector3.new(ctx.w * 1.05, ctx.h * 0.95, 0.12),
		Color3.fromRGB(200, 30, 40),
		CFrame.new(0, ctx.cy - 0.1, ctx.d / 2 + 0.12)
	)
end

extras.layers = function(ctx)
	local colors = { Color3.fromRGB(90, 200, 70), Color3.fromRGB(230, 60, 50), Color3.fromRGB(255, 220, 80) }
	for i, color in colors do
		part(
			ctx,
			"Layer",
			Vector3.new(ctx.w * 1.05, 0.25, ctx.d * 1.05),
			color,
			CFrame.new(0, ctx.top + 0.12 + (i - 1) * 0.25, 0)
		)
	end
	part(ctx, "TopBread", Vector3.new(ctx.w, 0.5, ctx.d), ctx.color, CFrame.new(0, ctx.top + 0.95, 0))
end

extras.orbit = function(ctx)
	for i = 0, 2 do
		local angle = i * math.pi * 2 / 3
		local orb = ball(
			ctx,
			"Orb",
			0.5,
			ctx.accent,
			Vector3.new(math.cos(angle) * (ctx.w * 0.85), ctx.cy + 0.4, math.sin(angle) * (ctx.w * 0.85))
		)
		orb.Material = Enum.Material.Neon
	end
end

-- Body + face -------------------------------------------------------------------

local BODY_SIZES: { [string]: Vector3 } = {
	ball = Vector3.new(3.2, 3.2, 3.2),
	egg = Vector3.new(3, 3.8, 3),
	block = Vector3.new(3.4, 3, 2.6),
	cylinder = Vector3.new(2.6, 3.8, 2.6),
	tall = Vector3.new(2.2, 4.4, 1.8),
	flat = Vector3.new(3.6, 1.6, 3),
}

local function hasExtra(list: { string }, name: string): boolean
	return table.find(list, name) ~= nil
end

local function buildBody(ctx: Ctx, shape: string): BasePart
	local size = BODY_SIZES[shape] or BODY_SIZES.ball
	local center = CFrame.new(0, ctx.cy, 0)
	if shape == "ball" then
		return part(ctx, "Body", size, ctx.color, center, Enum.PartType.Ball)
	elseif shape == "egg" then
		return ellipsoid(ctx, "Body", size, ctx.color, center)
	elseif shape == "cylinder" then
		return part(
			ctx,
			"Body",
			Vector3.new(size.Y, size.X, size.Z),
			ctx.color,
			center * CFrame.Angles(0, 0, math.rad(90)),
			Enum.PartType.Cylinder
		)
	end
	return part(ctx, "Body", size, ctx.color, center)
end

local function buildEyes(ctx: Ctx)
	for _, side in { -1, 1 } do
		local x = side * ctx.eyeX
		if ctx.sleepy then
			part(ctx, "SleepyEye", Vector3.new(0.7, 0.12, 0.08), BLACK, CFrame.new(x, ctx.eyeY, ctx.front - 0.02))
		else
			ball(ctx, "Eye", 0.85, WHITE, Vector3.new(x, ctx.eyeY, ctx.front - 0.05))
			ball(ctx, "Pupil", 0.4, BLACK, Vector3.new(x + side * 0.06, ctx.eyeY - 0.05, ctx.front - 0.42))
		end
	end
end

local function applyMutation(model: Model, body: BasePart, mutationKey: string)
	local mutation = Mutations.byKey[mutationKey]
	if not mutation or mutationKey == "None" then
		return
	end
	body.Color = mutation.color or body.Color
	body.Material = mutation.material or body.Material
	if mutationKey == "Diamond" then
		body.Transparency = 0.15
		body.Reflectance = 0.2
	end
	if mutationKey == "Cosmic" then
		local light = Instance.new("PointLight")
		light.Color = mutation.color :: Color3
		light.Range = 12
		light.Brightness = 2
		light.Parent = body
	end
	if mutationKey ~= "Rainbow" then
		local s = Instance.new("Sparkles")
		s.SparkleColor = mutation.color :: Color3
		s.Parent = body
	end
	-- Rainbow color cycling is done by the client (CharacterFx), driven by this attribute.
	model:SetAttribute("Mutation", mutationKey)
end

local function buildFromRecipe(character: Characters.Character): (Model, BasePart)
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root

	local recipe = character.look
	local size = BODY_SIZES[recipe.shape] or BODY_SIZES.ball
	local hasLegs = hasExtra(recipe.extras, "legs") or hasExtra(recipe.extras, "skate")
	local lift = if hasExtra(recipe.extras, "skate") then 0.6 elseif hasLegs then 0.9 else 0
	if hasExtra(recipe.extras, "bristles") then
		lift = 0.9
	end
	local cy = lift + size.Y / 2

	local ctx: Ctx = {
		model = model,
		root = root,
		body = root,
		w = size.X,
		h = size.Y,
		d = size.Z,
		cy = cy,
		top = cy + size.Y / 2,
		front = -size.Z / 2,
		color = recipe.color,
		accent = recipe.accent,
		eyeY = cy + size.Y * 0.15,
		eyeX = math.min(size.X * 0.22, 0.75),
		noEyes = false,
		sleepy = false,
		legs = hasLegs,
	}
	if recipe.shape == "flat" then
		ctx.eyeY = cy + 0.1
	end
	ctx.body = buildBody(ctx, recipe.shape)

	-- Round bodies curve away from the front; nudge the face inwards.
	if recipe.shape == "ball" or recipe.shape == "egg" or recipe.shape == "cylinder" then
		ctx.front = -size.Z / 2 * 0.86
	end

	for _, extra in recipe.extras do
		if extra ~= "legs" and extras[extra] then
			extras[extra](ctx)
		end
	end
	if hasExtra(recipe.extras, "legs") then
		extras.legs(ctx)
	end
	buildEyes(ctx)
	if
		not hasExtra(recipe.extras, "bigmouth")
		and not hasExtra(recipe.extras, "beak")
		and not hasExtra(recipe.extras, "mustache")
	then
		part(ctx, "Mouth", Vector3.new(0.6, 0.15, 0.08), BLACK, CFrame.new(0, ctx.eyeY - 0.75, ctx.front - 0.02))
	end

	return model, ctx.body
end

local function cloneAsset(id: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Characters")
	local template = folder and folder:FindFirstChild(id)
	if template and template:IsA("Model") then
		return template:Clone()
	end
	return nil
end

-- Returns a model at the origin (pivot = bottom center), already scaled and mutated.
function CharacterBuilder.build(id: string, mutationKey: string?, sizeKey: string?): Model
	local character = Characters.byId[id]
	assert(character, `unknown character {id}`)

	local model = cloneAsset(id)
	local body: BasePart
	if model then
		body = (model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)) :: BasePart
	else
		local built, builtBody = buildFromRecipe(character)
		model = built
		body = builtBody
	end
	assert(model, "character model missing")

	model.Name = id
	model:SetAttribute("CharacterId", id)
	model:SetAttribute("Size", sizeKey or "Normal")
	applyMutation(model, body, mutationKey or "None")

	local rarity = Rarities.byKey[character.rarity]
	local size = Mutations.sizeByKey[sizeKey or "Normal"]
	local scale = rarity.scale * (if size then size.scale else 1)
	if scale ~= 1 then
		model:ScaleTo(scale)
	end
	return model
end

return CharacterBuilder
