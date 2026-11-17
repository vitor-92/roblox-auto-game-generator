--!nocheck
-- Small helpers shared by the scenery and effect renderers (ArenaView, ObjectiveView,
-- ChaosView, ZoneRenderer, ProjectileRenderer, Fx):
--   * colors as hex numbers (lerp, alpha blend, HSL like THREE.Color.setHSL / offsetHSL)
--   * "flat" ground overlays (MeshBasicMaterial circles/rings of the web version) drawn with
--     CylinderHandleAdornments: one instance per disc or ring, unlit like MeshBasicMaterial,
--     cheap to resize every frame.
--   * plain anchored Parts in "Three space" (model units) converted to studs.
-- Positions handed around are in Three space (x, height, z = sim y); studs = units * Coords.SCALE.
local Coords = require(script.Parent.Coords)
local G = require(script.Parent.Scene3)

local Util = {}

local SCALE = Coords.SCALE
Util.SCALE = SCALE

-- Flat overlays (zones, objective pads, chaos marks, shockwaves) float this many studs above
-- the ground so they stay above the painted arena floor (which is layered up to ~0.2 studs).
Util.FLAT_LIFT = 0.24

----------------------------------------------------------------------------
-- Colors
----------------------------------------------------------------------------
function Util.rgb(hex)
	return bit32.band(bit32.rshift(hex, 16), 255), bit32.band(bit32.rshift(hex, 8), 255), bit32.band(hex, 255)
end

function Util.hex(r, g, b)
	r = math.clamp(math.floor(r + 0.5), 0, 255)
	g = math.clamp(math.floor(g + 0.5), 0, 255)
	b = math.clamp(math.floor(b + 0.5), 0, 255)
	return r * 65536 + g * 256 + b
end

-- Like THREE.Color.lerp on hex colors.
function Util.lerpHex(a, b, t)
	local ar, ag, ab = Util.rgb(a)
	local br, bg, bb = Util.rgb(b)
	return Util.hex(ar + (br - ar) * t, ag + (bg - ag) * t, ab + (bb - ab) * t)
end

-- Paints rgba(r, g, b, a) over the solid color `base` (canvas alpha blending).
function Util.blend(base, r, g, b, a)
	local br, bg, bb = Util.rgb(base)
	return Util.hex(br + (r - br) * a, bg + (g - bg) * a, bb + (b - bb) * a)
end

local function hue2rgb(p, q, t)
	if t < 0 then
		t += 1
	end
	if t > 1 then
		t -= 1
	end
	if t < 1 / 6 then
		return p + (q - p) * 6 * t
	end
	if t < 1 / 2 then
		return q
	end
	if t < 2 / 3 then
		return p + (q - p) * (2 / 3 - t) * 6
	end
	return p
end

-- THREE.Color.setHSL(h, s, l) with h, s, l in 0..1.
function Util.hsl(h, s, l)
	h = h % 1
	s = math.clamp(s, 0, 1)
	l = math.clamp(l, 0, 1)
	if s == 0 then
		return Util.hex(l * 255, l * 255, l * 255)
	end
	local q = if l <= 0.5 then l * (1 + s) else l + s - l * s
	local p = 2 * l - q
	return Util.hex(hue2rgb(p, q, h + 1 / 3) * 255, hue2rgb(p, q, h) * 255, hue2rgb(p, q, h - 1 / 3) * 255)
end

function Util.toHSL(hex)
	local r, g, b = Util.rgb(hex)
	r, g, b = r / 255, g / 255, b / 255
	local max, min = math.max(r, g, b), math.min(r, g, b)
	local h, s
	local l = (min + max) / 2
	if min == max then
		h, s = 0, 0
	else
		local d = max - min
		s = if l <= 0.5 then d / (max + min) else d / (2 - max - min)
		if max == r then
			h = (g - b) / d + (if g < b then 6 else 0)
		elseif max == g then
			h = (b - r) / d + 2
		else
			h = (r - g) / d + 4
		end
		h /= 6
	end
	return h, s, l
end

-- THREE.Color.offsetHSL.
function Util.offsetHSL(hex, dh, ds, dl)
	local h, s, l = Util.toHSL(hex)
	return Util.hsl(h + dh, s + ds, l + dl)
end

Util.color = G.color

----------------------------------------------------------------------------
-- Positions
----------------------------------------------------------------------------
-- x and z of a Three-space position given as a Vector3 or a Scene3 vector ({x, y, z}).
function Util.xz(p)
	if typeof(p) == "Vector3" then
		return p.X, p.Z
	end
	return p.x, p.z
end

function Util.xyz(p)
	if typeof(p) == "Vector3" then
		return p.X, p.Y, p.Z
	end
	return p.x, p.y, p.z
end

-- Three-space point -> studs.
function Util.studs(x, y, z)
	return Vector3.new(x * SCALE, y * SCALE, z * SCALE)
end

----------------------------------------------------------------------------
-- Plain parts
----------------------------------------------------------------------------
-- An anchored, non-colliding, non-queryable Part. `size` is in studs, `cf` in studs.
function Util.newPart(parent, shape, size, cf, color, options)
	options = options or {}
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = options.material or (if options.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	p.Color = G.color(color)
	p.Transparency = options.transparency or 0
	if shape == "Ball" then
		-- Sphere mesh: stretches to the part size, so it also draws ellipsoids.
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	elseif shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Size = Vector3.new(math.max(size.X, 0.01), math.max(size.Y, 0.01), math.max(size.Z, 0.01))
	p.CFrame = cf
	if options.name then
		p.Name = options.name
	end
	p.Parent = parent
	return p
end

----------------------------------------------------------------------------
-- Flat overlays (CylinderHandleAdornment, axis = its CFrame's Z, turned to point up)
----------------------------------------------------------------------------
local UP = CFrame.Angles(math.pi / 2, 0, 0)
local FLAT_HEIGHT = 0.05 -- studs

-- Invisible anchor part at the world origin; adornments are placed relative to it.
function Util.anchor(parent, name)
	local p = Instance.new("Part")
	p.Name = name or "FlatAnchor"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(0.1, 0.1, 0.1)
	p.CFrame = CFrame.new()
	p.Parent = parent
	return p
end

-- A flat disc (inner = 0) or ring on the ground. Returns the adornment; place it with Util.placeFlat.
function Util.flat(anchor, color, transparency, zIndex)
	local a = Instance.new("CylinderHandleAdornment")
	a.Adornee = anchor
	a.AlwaysOnTop = false
	a.ZIndex = zIndex or 0
	a.Color3 = G.color(color)
	a.Transparency = transparency or 0
	a.Height = FLAT_HEIGHT
	a.Radius = 0.1
	a.CFrame = CFrame.new(0, -1000, 0) * UP
	a.Parent = anchor
	return a
end

-- Places a flat disc/ring centered on Three-space (x, y, z) with radii in model units.
-- `y` is the TS height (0.02...0.06); every overlay is lifted by FLAT_LIFT studs.
function Util.placeFlat(a, x, y, z, outer, inner)
	local r = math.max(outer * SCALE, 0.02)
	if a.Radius ~= r then
		a.Radius = r
	end
	local ir = math.clamp((inner or 0) * SCALE, 0, r - 0.01)
	if a.InnerRadius ~= ir then
		a.InnerRadius = ir
	end
	a.CFrame = CFrame.new(x * SCALE, y * SCALE + Util.FLAT_LIFT, z * SCALE) * UP
end

function Util.hideFlat(a)
	a.Visible = false
end

----------------------------------------------------------------------------
-- The Luau sim (ReplicatedStorage.Shared.Sim), for constants; nil if it cannot be loaded.
----------------------------------------------------------------------------
local simCache
function Util.sim()
	if simCache == nil then
		local ok, S = pcall(function()
			return require(game:GetService("ReplicatedStorage").Shared.Sim)
		end)
		simCache = if ok and type(S) == "table" then S else false
	end
	return simCache or nil
end

-- A sim constant (TICK_RATE, CHAOS_WARNING_SECONDS, LAYOUTS...) with a fallback.
function Util.simConst(name, fallback)
	local S = Util.sim()
	local v = S and S[name]
	if v == nil then
		return fallback
	end
	return v
end

----------------------------------------------------------------------------
-- Scene3 helpers
----------------------------------------------------------------------------
-- Mounts a Scene3 tree under `parent` and places it once (static scenery).
function Util.mountStatic(root, parent, cf)
	G.mount(root, parent)
	G.render(root, cf or CFrame.new(), SCALE)
	return root._model
end

-- Every Part created for a mounted Scene3 tree, grouped by the node's color.
function Util.partsByColor(root)
	local out = {}
	root:traverse(function(n)
		if n._parts then
			local list = out[n.color]
			if not list then
				list = {}
				out[n.color] = list
			end
			for _, p in n._parts do
				table.insert(list, p)
			end
		end
	end)
	return out
end

return Util
