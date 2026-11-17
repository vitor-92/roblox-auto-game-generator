--!nocheck
-- Port of packages/client/src/game/arena/common.ts: colors, the seeded PRNG and the
-- "instancing" of small decorations (here: plain anchored Parts, one per copy).
-- Also holds the Painter used for the painted ground: the web version draws dirt paths,
-- clearings and chalk lines on a canvas texture; here each stroke/fill becomes thin flat
-- Parts stacked in layers just above the ground plane.
-- All coordinates are Three space (x, z = sim y) in model units; Parts are created in studs.
local Render = script.Parent.Parent
local Util = require(Render.Util)

local Common = {}
local SCALE = Util.SCALE

Common.GRASS = 0x8fc45a
Common.GRASS_FAR = 0x78ad4c
Common.FENCE = 0x8d6e63
Common.FENCE_DARK = 0x6d4c41
Common.HAY = 0xe6c15a
Common.HAY_DARK = 0xc9a23e
Common.CRATE = 0xa1774f
Common.CRATE_DARK = 0x7b5534
Common.LETTUCE = 0x8cc94f
Common.LETTUCE_DARK = 0x5f9b35
Common.LETTUCE_HEART = 0xb5e07a
Common.ROCK = 0x9e9e9e
Common.ROCK_DARK = 0x7d7d7d
Common.WATER = 0x4fb3e8
Common.TRUNK = 0x7a5232
Common.TREE = 0x6aa84f
Common.TREE_DARK = 0x4f8a3a
Common.HAZE = 0xcfe3b0

-- Roblox part budget: the web version instanced hundreds of tufts/flowers in one draw call
-- each; here every copy is a Part, so counts of tiny decorations are scaled by this.
Common.DECOR_DENSITY = 0.35

----------------------------------------------------------------------------
-- Seeded PRNG (mulberry32, same as the TS `random(seed)`)
----------------------------------------------------------------------------
local TWO32 = 4294967296

local function u32(x)
	return x % TWO32
end

local function imul(a, b)
	a, b = u32(a), u32(b)
	local ah, al = bit32.rshift(a, 16), bit32.band(a, 0xffff)
	local bh, bl = bit32.rshift(b, 16), bit32.band(b, 0xffff)
	local hi = bit32.band(ah * bl + al * bh, 0xffff)
	return u32(al * bl + hi * 65536)
end

function Common.random(seed)
	local s = u32(seed)
	return function()
		s = u32(s + 0x6d2b79f5)
		local t = imul(bit32.bxor(s, bit32.rshift(s, 15)), bit32.bor(1, s))
		t = bit32.bxor(u32(t + imul(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(61, t))), t)
		return bit32.bxor(t, bit32.rshift(t, 14)) / TWO32
	end
end

----------------------------------------------------------------------------
-- Instanced decorations
----------------------------------------------------------------------------
-- Placement = { x, y?, z, scale? (number or {sx, sy, sz}), rotY?, tilt? }
local function placementCF(p, oy)
	return CFrame.new(p.x * SCALE, ((p.y or 0) + (oy or 0)) * SCALE, p.z * SCALE) * CFrame.fromEulerAnglesXYZ(p.tilt or 0, p.rotY or 0, 0)
end

local function placementScale(p)
	local s = p.scale
	if type(s) == "table" then
		return s[1], s[2], s[3]
	end
	s = s or 1
	return s, s, s
end

-- One Part per placement. `shape`: "Ball" (ellipsoid), "Block", "Cylinder" (upright).
-- `size` is { sx, sy, sz } in units before the placement's scale; `oy` lifts the shape
-- (like geometry.translate(0, oy, 0)) in unscaled units.
function Common.instanced(parent, shape, size, color, placements, options)
	options = options or {}
	for _, p in placements do
		local sx, sy, sz = placementScale(p)
		local cf = placementCF(p) * CFrame.new(0, (options.oy or 0) * sy * SCALE, 0)
		local dims
		if shape == "Cylinder" then
			-- Roblox cylinders run along X: turn them upright.
			cf *= CFrame.Angles(0, 0, math.pi / 2)
			dims = Vector3.new(size[2] * sy * SCALE, size[1] * sx * SCALE, size[3] * sz * SCALE)
		else
			dims = Vector3.new(size[1] * sx * SCALE, size[2] * sy * SCALE, size[3] * sz * SCALE)
		end
		Util.newPart(parent, shape, dims, cf, color, options)
	end
end

-- Takes every `n`-th placement (keeps the spread, cuts the part count).
function Common.thin(placements, factor)
	local out = {}
	local keep = math.max(1, math.floor(#placements * factor + 0.5))
	local step = #placements / keep
	for i = 0, keep - 1 do
		table.insert(out, placements[math.floor(i * step) + 1])
	end
	return out
end

----------------------------------------------------------------------------
-- Painter: flat shapes on the ground, one layer per paint call (later = on top)
----------------------------------------------------------------------------
local LAYER = 0.012 -- studs between paint layers
local THICK = 0.2 -- studs: thickness of each painted part (its top is the layer height)

local Painter = {}
Painter.__index = Painter

function Common.painter(parent)
	return setmetatable({ parent = parent, layer = 0 }, Painter)
end

-- Starts a new layer (everything painted after this sits above what was painted before).
function Painter:next()
	self.layer += 1
	return self.layer
end

-- Height (studs) of the top of the current layer.
function Painter:top()
	return self.layer * LAYER
end

local function flatCF(self, x, z)
	return CFrame.new(x * SCALE, self.layer * LAYER - THICK / 2, z * SCALE)
end

-- Filled axis-aligned rectangle from (x0, z0) to (x1, z1).
function Painter:rect(x0, z0, x1, z1, color)
	local w, d = math.abs(x1 - x0), math.abs(z1 - z0)
	return Util.newPart(self.parent, "Block", Vector3.new(w * SCALE, THICK, d * SCALE), flatCF(self, (x0 + x1) / 2, (z0 + z1) / 2), color)
end

-- Filled circle.
function Painter:disc(x, z, r, color)
	local cf = flatCF(self, x, z) * CFrame.Angles(0, 0, math.pi / 2)
	return Util.newPart(self.parent, "Cylinder", Vector3.new(THICK, r * 2 * SCALE, r * 2 * SCALE), cf, color)
end

-- Filled ellipse (radii along its own x and z), rotated by the canvas angle `rot`
-- (canvas rotations turn +x toward +y = Three +z).
function Painter:ellipse(x, z, rx, rz, rot, color)
	-- A squashed sphere: from above it is an exact ellipse. It is only one layer thick, so its
	-- rim (the equator) stays above everything painted before.
	local cf = CFrame.new(x * SCALE, self.layer * LAYER - LAYER / 2, z * SCALE) * CFrame.Angles(0, -(rot or 0), 0)
	return Util.newPart(self.parent, "Ball", Vector3.new(rx * 2 * SCALE, LAYER, rz * 2 * SCALE), cf, color)
end

-- Straight band from a to b (no caps).
function Painter:band(ax, az, bx, bz, width, color)
	local dx, dz = bx - ax, bz - az
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-4 then
		return nil
	end
	local cf = flatCF(self, (ax + bx) / 2, (az + bz) / 2) * CFrame.Angles(0, math.atan2(-dz, dx), 0)
	return Util.newPart(self.parent, "Block", Vector3.new(len * SCALE, THICK, width * SCALE), cf, color)
end

-- Polyline stroke with round caps/joins (joins only where the line turns, to save parts).
function Painter:stroke(points, width, color, closed)
	local n = #points
	local last = if closed then n else n - 1
	for i = 1, last do
		local a = points[i]
		local b = points[i % n + 1]
		self:band(a[1], a[2], b[1], b[2], width, color)
	end
	if width < 0.3 then
		return
	end
	for i = 1, n do
		local p = points[i]
		local isEnd = not closed and (i == 1 or i == n)
		local turn = 0
		if not isEnd then
			local prev = points[(i - 2) % n + 1]
			local nxt = points[i % n + 1]
			local a1 = math.atan2(p[2] - prev[2], p[1] - prev[1])
			local a2 = math.atan2(nxt[2] - p[2], nxt[1] - p[1])
			turn = math.abs((a2 - a1 + math.pi) % (2 * math.pi) - math.pi)
		end
		if isEnd or turn > 0.12 then
			self:disc(p[1], p[2], width / 2, color)
		end
	end
end

-- Circle or arc outline of radius r (angles in the canvas/Three sense: (cos a, sin a) on x/z).
-- `rz` (optional) makes it an ellipse with radii r (x) and rz (z).
function Painter:arc(x, z, r, width, color, a0, a1, segments, rz)
	a0 = a0 or 0
	a1 = a1 or math.pi * 2
	rz = rz or r
	local n = segments or math.clamp(math.ceil(math.abs(a1 - a0) * math.max(r, rz) / 0.5), 8, 40)
	local pts = {}
	for i = 0, n do
		local a = a0 + (a1 - a0) * i / n
		table.insert(pts, { x + math.cos(a) * r, z + math.sin(a) * rz })
	end
	for i = 1, n do
		local p, q = pts[i], pts[i + 1]
		-- Slightly longer bands so the joints do not show gaps.
		local mx, mz = (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
		local dx, dz = q[1] - p[1], q[2] - p[2]
		local len = math.sqrt(dx * dx + dz * dz) + width * 0.5
		local cf = flatCF(self, mx, mz) * CFrame.Angles(0, math.atan2(-dz, dx), 0)
		Util.newPart(self.parent, "Block", Vector3.new(len * SCALE, THICK, width * SCALE), cf, color)
	end
end

-- Outline of an axis-aligned rectangle with its corner at (x, z).
function Painter:strokeRect(x, z, w, d, width, color)
	self:band(x - width / 2, z, x + w + width / 2, z, width, color)
	self:band(x - width / 2, z + d, x + w + width / 2, z + d, width, color)
	self:band(x, z, x, z + d, width, color)
	self:band(x + w, z, x + w, z + d, width, color)
end

-- Filled polygon (even-odd, any shape) as horizontal slabs along z.
function Painter:fillPoly(points, color, slabs)
	local minZ, maxZ = math.huge, -math.huge
	for _, p in points do
		minZ = math.min(minZ, p[2])
		maxZ = math.max(maxZ, p[2])
	end
	slabs = slabs or 14
	local h = (maxZ - minZ) / slabs
	local n = #points
	for s = 0, slabs - 1 do
		local z = minZ + (s + 0.5) * h
		local xs = {}
		for i = 1, n do
			local a, b = points[i], points[i % n + 1]
			if (a[2] <= z and b[2] > z) or (b[2] <= z and a[2] > z) then
				table.insert(xs, a[1] + (z - a[2]) / (b[2] - a[2]) * (b[1] - a[1]))
			end
		end
		table.sort(xs)
		for i = 1, #xs - 1, 2 do
			if xs[i + 1] - xs[i] > 0.02 then
				self:rect(xs[i], z - h / 2 - 0.01, xs[i + 1], z + h / 2 + 0.01, color)
			end
		end
	end
end

-- Samples quadratic and cubic Bezier curves into point lists.
function Common.quad(out, p0, c, p1, steps)
	steps = steps or 5
	for i = 1, steps do
		local t = i / steps
		local u = 1 - t
		table.insert(out, { u * u * p0[1] + 2 * u * t * c[1] + t * t * p1[1], u * u * p0[2] + 2 * u * t * c[2] + t * t * p1[2] })
	end
	return out
end

function Common.cubic(out, p0, c1, c2, p1, steps)
	steps = steps or 10
	for i = 1, steps do
		local t = i / steps
		local u = 1 - t
		local a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
		table.insert(out, { a * p0[1] + b * c1[1] + c * c2[1] + d * p1[1], a * p0[2] + b * c1[2] + c * c2[2] + d * p1[2] })
	end
	return out
end

return Common
