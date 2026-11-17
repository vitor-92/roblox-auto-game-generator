--!nocheck
-- Port of packages/client/src/render/fx.ts: cosmetic-only effects (bouncing debris, melee
-- slashes, shockwaves and floating text). No game logic here.
--
--   local fx = Fx.new(folder)
--   fx:burst(pos, {0x6ee26e, 0xc8f7c5}, { count = 4, speed = 3, size = 0.12, life = 0.6 })
--   fx:slash(pos, angle, range, arc, 0xeceff1)
--   fx:shockwave(pos, radius, color)
--   fx:floatingText(pos, "PLOFT!", "ko")    -- 'damage' | 'hurt' | 'heal' | 'ko' | 'super'
--   fx:update(dt)                           -- every frame (extra TS args are ignored)
--   fx:destroy()
--
-- `pos` is a Three-space position (Vector3 or {x, y, z}) in model units.
-- Debris cubes, slash pieces, shockwave rings and text labels are pooled and reused.
local Util = require(script.Parent.Util)

local Fx = {}
Fx.__index = Fx

local SCALE = Util.SCALE
local GRAVITY = -18
local FAR = CFrame.new(0, -10000, 0)
local MAX_PARTICLES = 220
local SLASH_PIECES = 9

-- .float-text styles from packages/client/src/style.css (CSS px * 1.3 for BillboardGui).
local TEXT_STYLES = {
	damage = { color = Color3.fromRGB(255, 255, 255), size = 23 },
	hurt = { color = Color3.fromRGB(255, 107, 107), size = 23 },
	heal = { color = Color3.fromRGB(110, 226, 110), size = 23 },
	ko = { color = Color3.fromRGB(255, 213, 79), size = 34 },
	super = { color = Color3.fromRGB(255, 157, 46), size = 31 },
}
local OUTLINE = Color3.fromRGB(26, 26, 26)

function Fx.new(parent)
	local folder = Instance.new("Folder")
	folder.Name = "Fx"
	folder.Parent = parent
	local self = setmetatable({
		folder = folder,
		anchor = Util.anchor(folder, "FxAnchor"),
		particles = {},
		cubePool = {},
		rings = {},
		ringPool = {},
		slashes = {},
		slashPool = {},
		texts = {},
		textPool = {},
	}, Fx)
	return self
end

---------------------------------------------------------------- debris

local function newCube(self)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = FAR
	p.Parent = self.folder
	return p
end

-- Chunks flying out from `pos`.
function Fx:burst(pos, colors, options)
	local px, py, pz = Util.xyz(pos)
	for i = 0, options.count - 1 do
		if #self.particles >= MAX_PARTICLES then
			return
		end
		local color = colors[i % #colors + 1] or 0xffffff
		local part = table.remove(self.cubePool) or newCube(self)
		part.Color = Util.color(color)
		local size = options.size * (0.6 + math.random() * 0.8)
		part.Size = Vector3.new(size, size, size) * SCALE
		local angle = math.random() * math.pi * 2
		local up = 0.5 + math.random()
		local speed = options.speed * (0.5 + math.random() * 0.7)
		table.insert(self.particles, {
			part = part,
			x = px,
			y = py,
			z = pz,
			vx = math.cos(angle) * speed,
			vy = up * speed,
			vz = math.sin(angle) * speed,
			rx = 0,
			ry = 0,
			rz = 0,
			sx = (math.random() - 0.5) * 14,
			sy = (math.random() - 0.5) * 14,
			sz = (math.random() - 0.5) * 14,
			life = options.life * (0.7 + math.random() * 0.6),
			maxLife = options.life,
			size = size,
			shown = size,
		})
	end
end

---------------------------------------------------------------- slash and shockwave

-- Flat arc on the ground showing a melee swing. `angle` is the sim angle (atan2(y, x)).
function Fx:slash(pos, angle, range, arc, color)
	local x, _, z = Util.xyz(pos)
	local pieces = table.remove(self.slashPool)
	if not pieces then
		pieces = {}
		for i = 1, SLASH_PIECES do
			local a = Instance.new("BoxHandleAdornment")
			a.Adornee = self.anchor
			a.AlwaysOnTop = false
			a.ZIndex = 1
			a.Visible = false
			a.Parent = self.anchor
			pieces[i] = a
		end
	end
	local r0, r1 = range * 0.35, range
	local rm = (r0 + r1) / 2
	local step = arc / SLASH_PIECES
	local chord = 2 * rm * math.sin(step / 2) * 1.04
	local c = Util.color(color)
	local y = 0.08 * SCALE + Util.FLAT_LIFT
	for i, a in pieces do
		local phi = angle - arc / 2 + (i - 0.5) * step
		a.Size = Vector3.new((r1 - r0) * SCALE, 0.03, chord * SCALE)
		a.CFrame = CFrame.new((x + math.cos(phi) * rm) * SCALE, y, (z + math.sin(phi) * rm) * SCALE) * CFrame.Angles(0, -phi, 0)
		a.Color3 = c
		a.Transparency = 0.25
		a.Visible = true
	end
	table.insert(self.slashes, { pieces = pieces, life = 0.2, maxLife = 0.2 })
end

-- Flat ring on the ground that expands to `radius` and fades.
function Fx:shockwave(pos, radius, color)
	local x, _, z = Util.xyz(pos)
	local ring = table.remove(self.ringPool) or Util.flat(self.anchor, color, 0.2, 1)
	ring.Color3 = Util.color(color)
	ring.Transparency = 0.2
	ring.Visible = true
	Util.placeFlat(ring, x, 0.05, z, 0.1, 0.08)
	table.insert(self.rings, { ring = ring, x = x, z = z, radius = radius, life = 0.35, maxLife = 0.35 })
end

---------------------------------------------------------------- floating text

local function newText(self)
	local att = Instance.new("Attachment")
	att.Parent = self.anchor
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(320, 60)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 1e5
	gui.Enabled = false
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextStrokeTransparency = 1
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = OUTLINE
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
	gui.Parent = att
	return { attachment = att, gui = gui, label = label, stroke = stroke }
end

function Fx:floatingText(pos, text, className)
	local x, y, z = Util.xyz(pos)
	local t = table.remove(self.textPool) or newText(self)
	local style = TEXT_STYLES[className] or TEXT_STYLES.damage
	t.label.Text = text
	t.label.TextColor3 = style.color
	t.label.TextSize = style.size
	t.label.TextTransparency = 0
	t.stroke.Transparency = 0
	t.x, t.y, t.z = x, y, z
	t.life, t.maxLife = 0.9, 0.9
	t.attachment.Position = Vector3.new(x, y, z) * SCALE
	t.gui.Enabled = true
	table.insert(self.texts, t)
end

---------------------------------------------------------------- per frame

local partsBuf, cfBuf = {}, {}

function Fx:update(dt)
	-- Debris: gravity, bounce on the floor, spin, shrink at the end.
	local n = 0
	local particles = self.particles
	local i = 1
	while i <= #particles do
		local p = particles[i]
		p.life -= dt
		if p.life <= 0 then
			n += 1
			partsBuf[n] = p.part
			cfBuf[n] = FAR
			table.insert(self.cubePool, p.part)
			particles[i] = particles[#particles]
			particles[#particles] = nil
		else
			p.vy += GRAVITY * dt
			p.x += p.vx * dt
			p.y += p.vy * dt
			p.z += p.vz * dt
			local floor = p.size / 2
			if p.y < floor then
				p.y = floor
				p.vy *= -0.45
				p.vx *= 0.7
				p.vz *= 0.7
				p.sx *= 0.6
				p.sy *= 0.6
				p.sz *= 0.6
			end
			p.rx += p.sx * dt
			p.ry += p.sy * dt
			p.rz += p.sz * dt
			local shrink = math.min(1, p.life / (p.maxLife * 0.3))
			local s = p.size * shrink
			if math.abs(s - p.shown) > 0.003 then
				p.shown = s
				p.part.Size = Vector3.new(s, s, s) * SCALE
			end
			n += 1
			partsBuf[n] = p.part
			cfBuf[n] = CFrame.new(p.x * SCALE, p.y * SCALE, p.z * SCALE) * CFrame.fromEulerAnglesXYZ(p.rx, p.ry, p.rz)
			i += 1
		end
	end
	if n > 0 then
		workspace:BulkMoveTo(table.move(partsBuf, 1, n, 1, {}), table.move(cfBuf, 1, n, 1, {}), Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(partsBuf)
		table.clear(cfBuf)
	end

	-- Shockwaves grow and fade.
	local rings = self.rings
	i = 1
	while i <= #rings do
		local r = rings[i]
		r.life -= dt
		if r.life <= 0 then
			r.ring.Visible = false
			table.insert(self.ringPool, r.ring)
			rings[i] = rings[#rings]
			rings[#rings] = nil
		else
			local k = 1 - r.life / r.maxLife
			local s = math.max(0.1, r.radius * (1 - (1 - k) * (1 - k)))
			Util.placeFlat(r.ring, r.x, 0.05, r.z, s, s * 0.8)
			r.ring.Transparency = 1 - 0.8 * (1 - k)
			i += 1
		end
	end

	-- Slashes fade.
	local slashes = self.slashes
	i = 1
	while i <= #slashes do
		local s = slashes[i]
		s.life -= dt
		if s.life <= 0 then
			for _, a in s.pieces do
				a.Visible = false
			end
			table.insert(self.slashPool, s.pieces)
			slashes[i] = slashes[#slashes]
			slashes[#slashes] = nil
		else
			local k = 1 - s.life / s.maxLife
			local t = 1 - 0.8 * (1 - k)
			for _, a in s.pieces do
				a.Transparency = t
			end
			i += 1
		end
	end

	-- Floating text rises and fades.
	local texts = self.texts
	i = 1
	while i <= #texts do
		local t = texts[i]
		t.life -= dt
		if t.life <= 0 then
			t.gui.Enabled = false
			table.insert(self.textPool, t)
			texts[i] = texts[#texts]
			texts[#texts] = nil
		else
			t.y += dt * 1.6
			t.attachment.Position = Vector3.new(t.x * SCALE, t.y * SCALE, t.z * SCALE)
			local o = 1 - math.min(1, t.life / t.maxLife * 2)
			t.label.TextTransparency = o
			t.stroke.Transparency = o
			i += 1
		end
	end
end

function Fx:destroy()
	self.folder:Destroy()
	table.clear(self.particles)
	table.clear(self.rings)
	table.clear(self.slashes)
	table.clear(self.texts)
end

return Fx
